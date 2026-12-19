"""SQLite persistence for TYRVEL Discord Hub v1.1. No Discord dependency."""
from __future__ import annotations

from contextlib import contextmanager
from datetime import datetime, timedelta, timezone
import ipaddress
from pathlib import Path
import sqlite3
from typing import Iterator
from urllib.parse import urlsplit

KST = timezone(timedelta(hours=9))
STATES = ('requested', 'accepted', 'awaiting_payment', 'paid', 'fulfilled', 'cancelled', 'refunded')
NEXT_STATES = {
    'requested': {'accepted', 'cancelled'},
    'accepted': {'awaiting_payment', 'cancelled'},
    'awaiting_payment': {'paid', 'cancelled'},
    'paid': {'fulfilled', 'refunded'},
    'fulfilled': {'refunded'},
    'cancelled': set(),
    'refunded': set(),
}


class DomainError(ValueError):
    """Expected user-input or workflow error."""


def valid_external_url(value: str) -> str:
    value = value.strip()
    try:
        parsed = urlsplit(value)
        host = parsed.hostname
        if parsed.scheme != 'https' or not host or parsed.username or parsed.password:
            raise DomainError('https://로 시작하는 공개 URL만 등록할 수 있습니다.')
        if len(value) > 500 or any(c.isspace() for c in value):
            raise DomainError('URL 형식 또는 길이가 올바르지 않습니다.')
        if host.lower() in ('localhost',) or host.lower().endswith('.localhost'):
            raise DomainError('로컬 주소는 사용할 수 없습니다.')
        try:
            addr = ipaddress.ip_address(host.strip('[]'))
        except ValueError:
            pass
        else:
            if not addr.is_global:
                raise DomainError('사설 IP 주소를 사용할 수 없습니다.')
        if parsed.port not in (None, 443):
            raise DomainError('기본 HTTPS 포트만 허용됩니다.')
    except ValueError as exc:
        if isinstance(exc, DomainError):
            raise
        raise DomainError('URL 형식이 올바르지 않습니다.') from exc
    return value


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


def iso_now() -> str:
    return utcnow().isoformat(timespec='seconds')


class Store:
    def __init__(self, db_path: str | Path):
        self.db_path = str(db_path)
        Path(self.db_path).parent.mkdir(parents=True, exist_ok=True)
        self._initialize()

    @contextmanager
    def _connect(self) -> Iterator[sqlite3.Connection]:
        connection = sqlite3.connect(self.db_path, timeout=10)
        connection.row_factory = sqlite3.Row
        connection.execute('PRAGMA foreign_keys=ON')
        connection.execute('PRAGMA busy_timeout=10000')
        try:
            with connection:
                yield connection
        finally:
            connection.close()

    def _initialize(self) -> None:
        with self._connect() as db:
            db.execute('PRAGMA journal_mode=WAL')
            db.executescript('''
                CREATE TABLE IF NOT EXISTS products (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    guild_id INTEGER NOT NULL,
                    name TEXT NOT NULL,
                    description TEXT NOT NULL,
                    price_krw INTEGER NOT NULL CHECK (price_krw >= 0),
                    active INTEGER NOT NULL DEFAULT 1,
                    created_at TEXT NOT NULL
                );
                CREATE INDEX IF NOT EXISTS idx_products_guild ON products(guild_id, active);
                CREATE TABLE IF NOT EXISTS orders (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    guild_id INTEGER NOT NULL,
                    user_id INTEGER NOT NULL,
                    product_id INTEGER NOT NULL REFERENCES products(id),
                    quantity INTEGER NOT NULL CHECK(quantity BETWEEN 1 AND 10),
                    unit_price_krw INTEGER NOT NULL,
                    status TEXT NOT NULL,
                    created_at TEXT NOT NULL,
                    updated_at TEXT NOT NULL
                );
                CREATE INDEX IF NOT EXISTS idx_orders_guild_status ON orders(guild_id, status);
                CREATE INDEX IF NOT EXISTS idx_orders_guild_user ON orders(guild_id, user_id);
                CREATE TABLE IF NOT EXISTS checkins (
                    guild_id INTEGER NOT NULL,
                    user_id INTEGER NOT NULL,
                    day_kst TEXT NOT NULL,
                    created_at TEXT NOT NULL,
                    PRIMARY KEY (guild_id, user_id, day_kst)
                );
                CREATE TABLE IF NOT EXISTS community_events (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    guild_id INTEGER NOT NULL,
                    host_id INTEGER NOT NULL,
                    title TEXT NOT NULL,
                    starts_at_utc TEXT NOT NULL,
                    capacity INTEGER NOT NULL,
                    cancelled INTEGER NOT NULL DEFAULT 0,
                    created_at TEXT NOT NULL
                );
                CREATE TABLE IF NOT EXISTS event_rsvps (
                    event_id INTEGER NOT NULL REFERENCES community_events(id) ON DELETE CASCADE,
                    user_id INTEGER NOT NULL,
                    created_at TEXT NOT NULL,
                    PRIMARY KEY(event_id, user_id)
                );
                CREATE TABLE IF NOT EXISTS guild_settings (
                    guild_id INTEGER PRIMARY KEY,
                    donation_url TEXT NOT NULL DEFAULT '',
                    order_channel_id INTEGER
                );
            ''')
            # Migrate early development databases without erasing user data.
            columns = {r['name'] for r in db.execute('PRAGMA table_info(guild_settings)')}
            if 'order_channel_id' not in columns:
                db.execute('ALTER TABLE guild_settings ADD COLUMN order_channel_id INTEGER')

    def add_product(self, guild_id: int, name: str, description: str, price_krw: int) -> int:
        name = name.strip()
        description = description.strip()
        if not (1 <= len(name) <= 70 and len(description) <= 450):
            raise DomainError('상품명은 1~70자, 설명은 450자 이하여야 합니다.')
        if not 0 <= price_krw <= 9_999_999:
            raise DomainError('상품 가격은 0~9,999,999원이어야 합니다.')
        with self._connect() as db:
            cur = db.execute('INSERT INTO products(guild_id,name,description,price_krw,created_at) VALUES(?,?,?,?,?)',
                             (guild_id, name, description, price_krw, iso_now()))
            return int(cur.lastrowid)

    def products(self, guild_id: int, active_only: bool = True, limit: int = 15) -> list[sqlite3.Row]:
        sql = 'SELECT * FROM products WHERE guild_id=?'
        if active_only:
            sql += ' AND active=1'
        sql += ' ORDER BY id DESC LIMIT ?'
        with self._connect() as db:
            return db.execute(sql, (guild_id, limit)).fetchall()

    def toggle_product(self, guild_id: int, product_id: int, active: bool) -> None:
        with self._connect() as db:
            cur = db.execute('UPDATE products SET active=? WHERE guild_id=? AND id=?',
                             (int(active), guild_id, product_id))
            if cur.rowcount != 1:
                raise DomainError('해당 상품을 찾지 못했습니다.')

    def create_order(self, guild_id: int, user_id: int, product_id: int, quantity: int = 1) -> sqlite3.Row:
        if not 1 <= quantity <= 10:
            raise DomainError('수량은 1~10개 사이여야 합니다.')
        with self._connect() as db:
            db.execute('BEGIN IMMEDIATE')
            product = db.execute('SELECT * FROM products WHERE guild_id=? AND id=? AND active=1',
                                 (guild_id, product_id)).fetchone()
            if product is None:
                raise DomainError('판매 중인 상품을 찾지 못했습니다.')
            outstanding = db.execute(
                """SELECT COUNT(*) FROM orders WHERE guild_id=? AND user_id=?
                   AND status IN ('requested','accepted','awaiting_payment')""",
                (guild_id, user_id)).fetchone()[0]
            if outstanding >= 3:
                raise DomainError('처리 중인 주문이 이미 3건 있습니다. 운영자 확인 후 다시 신청하세요.')
            now = iso_now()
            cur = db.execute('''INSERT INTO orders
                    (guild_id,user_id,product_id,quantity,unit_price_krw,status,created_at,updated_at)
                    VALUES(?,?,?,?,?,?,?,?)''',
                    (guild_id, user_id, product_id, quantity, product['price_krw'], 'requested', now, now))
            return db.execute('SELECT * FROM orders WHERE id=?', (cur.lastrowid,)).fetchone()

    def get_order(self, guild_id: int, order_id: int) -> sqlite3.Row | None:
        with self._connect() as db:
            return db.execute('''SELECT o.*,p.name AS product_name
                    FROM orders o JOIN products p ON p.id=o.product_id
                    WHERE o.guild_id=? AND o.id=?''', (guild_id, order_id)).fetchone()

    def list_orders(self, guild_id: int, user_id: int | None = None, limit: int = 10) -> list[sqlite3.Row]:
        query = '''SELECT o.*,p.name AS product_name FROM orders o JOIN products p ON o.product_id=p.id
                   WHERE o.guild_id=?'''
        params: list[int] = [guild_id]
        if user_id is not None:
            query += ' AND o.user_id=?'
            params.append(user_id)
        query += ' ORDER BY o.id DESC LIMIT ?'
        params.append(limit)
        with self._connect() as db:
            return db.execute(query, params).fetchall()

    def update_order(self, guild_id: int, order_id: int, new_status: str) -> sqlite3.Row:
        if new_status not in STATES:
            raise DomainError('허용되지 않은 주문 상태입니다.')
        with self._connect() as db:
            db.execute('BEGIN IMMEDIATE')
            row = db.execute('SELECT * FROM orders WHERE guild_id=? AND id=?', (guild_id, order_id)).fetchone()
            if row is None:
                raise DomainError('해당 주문을 찾지 못했습니다.')
            if new_status not in NEXT_STATES[row['status']]:
                raise DomainError(f"{row['status']} → {new_status} 상태 변경은 허용되지 않습니다.")
            db.execute('UPDATE orders SET status=?,updated_at=? WHERE id=?', (new_status, iso_now(), order_id))
            return db.execute('SELECT * FROM orders WHERE id=?', (order_id,)).fetchone()

    def cancel_my_order(self, guild_id: int, user_id: int, order_id: int) -> None:
        with self._connect() as db:
            db.execute('BEGIN IMMEDIATE')
            row = db.execute('SELECT status FROM orders WHERE guild_id=? AND user_id=? AND id=?',
                             (guild_id, user_id, order_id)).fetchone()
            if row is None:
                raise DomainError('본인의 주문을 찾지 못했습니다.')
            if row['status'] not in ('requested', 'accepted', 'awaiting_payment'):
                raise DomainError('이미 결제 처리된 주문은 직접 취소할 수 없습니다. 운영자에게 문의하세요.')
            db.execute('UPDATE orders SET status=?,updated_at=? WHERE id=?', ('cancelled', iso_now(), order_id))

    def checkin(self, guild_id: int, user_id: int, now: datetime | None = None) -> tuple[bool, int]:
        when = now or utcnow()
        if when.tzinfo is None:
            raise DomainError('시간대 정보가 필요합니다.')
        day = when.astimezone(KST).strftime('%Y-%m-%d')
        with self._connect() as db:
            cur = db.execute('INSERT OR IGNORE INTO checkins VALUES(?,?,?,?)',
                             (guild_id, user_id, day, iso_now()))
            count = db.execute('SELECT COUNT(*) FROM checkins WHERE guild_id=? AND user_id=?',
                               (guild_id, user_id)).fetchone()[0]
            return cur.rowcount == 1, int(count)

    def leaderboard(self, guild_id: int, limit: int = 10) -> list[sqlite3.Row]:
        with self._connect() as db:
            return db.execute('''SELECT user_id,COUNT(*) AS checkin_count FROM checkins
                                 WHERE guild_id=? GROUP BY user_id
                                 ORDER BY checkin_count DESC,user_id ASC LIMIT ?''', (guild_id, limit)).fetchall()

    def user_profile(self, guild_id: int, user_id: int, now: datetime | None = None) -> dict:
        """Derived community progress: no new personal-data table or migrations."""
        when = now or utcnow()
        if when.tzinfo is None:
            raise DomainError('시간대 정보가 필요합니다.')
        today = when.astimezone(KST).date()
        with self._connect() as db:
            days = [r['day_kst'] for r in db.execute(
                'SELECT day_kst FROM checkins WHERE guild_id=? AND user_id=? ORDER BY day_kst DESC',
                (guild_id, user_id))]
            rank_row = db.execute("""
                WITH counts AS (
                    SELECT user_id, COUNT(*) AS c FROM checkins
                    WHERE guild_id=? GROUP BY user_id
                ), mine AS (
                    SELECT c FROM counts WHERE user_id=?
                )
                SELECT (SELECT 1 + COUNT(*) FROM counts, mine
                        WHERE counts.c > mine.c OR
                        (counts.c = mine.c AND counts.user_id < ?)) AS rank
            """, (guild_id, user_id, user_id)).fetchone()
        streak = 0
        if days:
            most_recent = datetime.fromisoformat(days[0]).date()
            # A streak stays visible during the day after the last check-in.
            if most_recent in (today, today - timedelta(days=1)):
                cursor = most_recent
                for day in days:
                    if datetime.fromisoformat(day).date() != cursor:
                        break
                    streak += 1
                    cursor -= timedelta(days=1)
        total = len(days)
        level = total // 7 + 1
        return {
            'days': total, 'streak': streak, 'rank': rank_row['rank'] if total else None,
            'xp': 10 * total, 'level': level, 'next_level_days': level * 7,
            'days_to_next_level': 7 - total % 7,
        }

    def delete_checkins(self, guild_id: int, user_id: int) -> int:
        with self._connect() as db:
            return db.execute('DELETE FROM checkins WHERE guild_id=? AND user_id=?', (guild_id, user_id)).rowcount

    def create_event(self, guild_id: int, host_id: int, title: str, starts_at: datetime, capacity: int) -> int:
        title = title.strip()
        if not 1 <= len(title) <= 90 or not 2 <= capacity <= 200:
            raise DomainError('일정 제목은 1~90자, 최대 참여자는 2~200명이어야 합니다.')
        if starts_at.tzinfo is None:
            raise DomainError('시간대 정보가 필요합니다.')
        starts_at = starts_at.astimezone(timezone.utc)
        if not utcnow() < starts_at <= utcnow() + timedelta(days=180):
            raise DomainError('일정은 현재부터 180일 이내의 미래 시간이어야 합니다.')
        with self._connect() as db:
            cur = db.execute('''INSERT INTO community_events(guild_id,host_id,title,starts_at_utc,capacity,created_at)
                                VALUES(?,?,?,?,?,?)''', (guild_id, host_id, title,
                                starts_at.isoformat(timespec='seconds'), capacity, iso_now()))
            return int(cur.lastrowid)

    def upcoming_events(self, guild_id: int, limit: int = 10) -> list[sqlite3.Row]:
        with self._connect() as db:
            return db.execute('''SELECT e.*,COUNT(r.user_id) AS attendees FROM community_events e
                        LEFT JOIN event_rsvps r ON r.event_id=e.id
                        WHERE e.guild_id=? AND e.cancelled=0 AND e.starts_at_utc>?
                        GROUP BY e.id ORDER BY e.starts_at_utc LIMIT ?''',
                        (guild_id, iso_now(), limit)).fetchall()

    def join_event(self, guild_id: int, event_id: int, user_id: int) -> tuple[int, int]:
        with self._connect() as db:
            db.execute('BEGIN IMMEDIATE')
            event = db.execute('SELECT * FROM community_events WHERE guild_id=? AND id=?',
                               (guild_id, event_id)).fetchone()
            if event is None or event['cancelled'] or event['starts_at_utc'] <= iso_now():
                raise DomainError('신청할 수 없는 일정입니다.')
            existing = db.execute('SELECT 1 FROM event_rsvps WHERE event_id=? AND user_id=?',
                                  (event_id, user_id)).fetchone()
            if existing:
                raise DomainError('이미 참여 신청을 했습니다.')
            count = db.execute('SELECT COUNT(*) FROM event_rsvps WHERE event_id=?', (event_id,)).fetchone()[0]
            if count >= event['capacity']:
                raise DomainError('참여 인원이 가득 찼습니다.')
            db.execute('INSERT INTO event_rsvps(event_id,user_id,created_at) VALUES(?,?,?)',
                       (event_id, user_id, iso_now()))
            return int(count) + 1, int(event['capacity'])

    def leave_event(self, guild_id: int, event_id: int, user_id: int) -> None:
        with self._connect() as db:
            event = db.execute('SELECT id FROM community_events WHERE guild_id=? AND id=? AND cancelled=0',
                               (guild_id, event_id)).fetchone()
            if event is None:
                raise DomainError('일정을 찾지 못했습니다.')
            cur = db.execute('DELETE FROM event_rsvps WHERE event_id=? AND user_id=?', (event_id, user_id))
            if cur.rowcount == 0:
                raise DomainError('참여 신청 기록이 없습니다.')

    def cancel_event(self, guild_id: int, event_id: int) -> None:
        with self._connect() as db:
            cur = db.execute('UPDATE community_events SET cancelled=1 WHERE guild_id=? AND id=? AND cancelled=0',
                             (guild_id, event_id))
            if cur.rowcount != 1:
                raise DomainError('일정을 찾지 못했습니다.')

    def set_donation_url(self, guild_id: int, url: str) -> None:
        url = valid_external_url(url)
        with self._connect() as db:
            db.execute('''INSERT INTO guild_settings(guild_id,donation_url) VALUES(?,?)
                          ON CONFLICT(guild_id) DO UPDATE SET donation_url=excluded.donation_url''',
                       (guild_id, url))

    def donation_url(self, guild_id: int) -> str | None:
        with self._connect() as db:
            row = db.execute('SELECT donation_url FROM guild_settings WHERE guild_id=?', (guild_id,)).fetchone()
            return row['donation_url'] if row and row['donation_url'] else None

    def set_order_channel(self, guild_id: int, channel_id: int) -> None:
        if channel_id <= 0:
            raise DomainError('채널 ID가 올바르지 않습니다.')
        with self._connect() as db:
            db.execute('''INSERT INTO guild_settings(guild_id,order_channel_id) VALUES(?,?)
                          ON CONFLICT(guild_id) DO UPDATE SET order_channel_id=excluded.order_channel_id''',
                       (guild_id, channel_id))

    def order_channel_id(self, guild_id: int) -> int | None:
        with self._connect() as db:
            row = db.execute('SELECT order_channel_id FROM guild_settings WHERE guild_id=?', (guild_id,)).fetchone()
            return int(row['order_channel_id']) if row and row['order_channel_id'] else None

    def metrics(self, guild_id: int) -> dict:
        with self._connect() as db:
            products = db.execute('SELECT COUNT(*) FROM products WHERE guild_id=? AND active=1', (guild_id,)).fetchone()[0]
            status = db.execute('''SELECT status,COUNT(*) AS c FROM orders WHERE guild_id=?
                                  GROUP BY status''', (guild_id,)).fetchall()
            total_paid = db.execute('''SELECT COALESCE(SUM(quantity * unit_price_krw),0)
                            FROM orders WHERE guild_id=? AND status IN ('paid','fulfilled')''', (guild_id,)).fetchone()[0]
            members = db.execute('SELECT COUNT(DISTINCT user_id) FROM checkins WHERE guild_id=?',
                                 (guild_id,)).fetchone()[0]
            return dict(active_products=products, order_statuses={r['status']:r['c'] for r in status},
                        tracked_paid_value=total_paid, unique_checkins=members)

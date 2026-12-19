"""End-to-end data demonstration without Discord token or network."""
from datetime import datetime, timedelta, timezone
from tempfile import TemporaryDirectory
from pathlib import Path
from .store import Store


def main():
    with TemporaryDirectory() as directory:
        store = Store(Path(directory) / 'demo.sqlite3')
        guild, member = 100, 200
        product = store.add_product(guild, 'TYRVEL 웹 제작 상담', '견적 접수용 상품', 0)
        order = store.create_order(guild, member, product)
        print('상품 등록:', product, '| 주문:', order['id'], '| 상태:', order['status'])
        for status in ('accepted', 'awaiting_payment'):
            store.update_order(guild, order['id'], status)
        print('관리 상태:', store.get_order(guild, order['id'])['status'])
        store.checkin(guild, member)
        event = store.create_event(guild, member, '커뮤니티 정모', datetime.now(timezone.utc) + timedelta(days=2), 10)
        store.join_event(guild, event, member)
        store.set_donation_url(guild, 'https://example.com/donate')
        print('일정 등록:', event, '| 후원 링크:', store.donation_url(guild))
        print('운영 지표:', store.metrics(guild))
        print('OK: local demo completed (no real payment or Discord connection)')


if __name__ == '__main__':
    main()

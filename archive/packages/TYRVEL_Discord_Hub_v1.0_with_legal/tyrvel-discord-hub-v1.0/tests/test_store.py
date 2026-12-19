import tempfile
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path

from tyrvelhub.store import DomainError, KST, Store, valid_external_url


class StoreTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.store = Store(Path(self.temp.name) / 'db.sqlite3')
        self.guild = 101
        self.other_guild = 202

    def product(self, price=4900):
        return self.store.add_product(self.guild, '웹 사이트 제작', '견적 접수', price)

    def test_product_create_and_toggle(self):
        ident = self.product()
        self.assertEqual(self.store.products(self.guild)[0]['id'], ident)
        self.store.toggle_product(self.guild, ident, False)
        self.assertEqual(self.store.products(self.guild), [])
        self.assertEqual(len(self.store.products(self.guild, active_only=False)), 1)

    def test_product_invalid(self):
        with self.assertRaises(DomainError):
            self.store.add_product(self.guild, '', 'x', 300)
        with self.assertRaises(DomainError):
            self.store.add_product(self.guild, 'x', 'x', -1)
        with self.assertRaises(DomainError):
            self.store.add_product(self.guild, 'x', 'x', 10_000_000)

    def test_order_snapshot_price(self):
        pid = self.product(4000)
        order = self.store.create_order(self.guild, 99, pid, 3)
        self.assertEqual(order['unit_price_krw'], 4000)
        self.assertEqual(order['status'], 'requested')
        self.assertEqual(self.store.get_order(self.guild, order['id'])['product_name'], '웹 사이트 제작')

    def test_order_isolation(self):
        pid = self.product()
        with self.assertRaises(DomainError):
            self.store.create_order(self.other_guild, 99, pid)
        order = self.store.create_order(self.guild, 99, pid)
        self.assertIsNone(self.store.get_order(self.other_guild, order['id']))
        self.assertEqual(self.store.list_orders(self.other_guild), [])
        with self.assertRaises(DomainError):
            self.store.update_order(self.other_guild, order['id'], 'accepted')

    def test_order_cannot_buy_disabled(self):
        pid = self.product()
        self.store.toggle_product(self.guild, pid, False)
        with self.assertRaises(DomainError):
            self.store.create_order(self.guild, 99, pid)

    def test_order_limits(self):
        pid = self.product()
        for quantity in (0, -3, 11):
            with self.assertRaises(DomainError):
                self.store.create_order(self.guild, 99, pid, quantity)

    def test_prevent_order_spam_but_allow_after_fulfillment(self):
        pid = self.product()
        ids = [self.store.create_order(self.guild, 19, pid)['id'] for _ in range(3)]
        with self.assertRaises(DomainError):
            self.store.create_order(self.guild, 19, pid)
        self.store.update_order(self.guild, ids[0], 'cancelled')
        self.assertEqual(self.store.create_order(self.guild, 19, pid)['status'], 'requested')
        self.assertEqual(self.store.create_order(self.guild, 20, pid)['status'], 'requested')

    def test_state_machine(self):
        order_id = self.store.create_order(self.guild, 77, self.product())['id']
        with self.assertRaises(DomainError):
            self.store.update_order(self.guild, order_id, 'paid')
        for status in ('accepted', 'awaiting_payment', 'paid', 'fulfilled', 'refunded'):
            self.store.update_order(self.guild, order_id, status)
        with self.assertRaises(DomainError):
            self.store.update_order(self.guild, order_id, 'cancelled')
        self.assertEqual(self.store.get_order(self.guild, order_id)['status'], 'refunded')

    def test_user_can_cancel_only_own_unpaid_order(self):
        oid = self.store.create_order(self.guild, 42, self.product())['id']
        with self.assertRaises(DomainError):
            self.store.cancel_my_order(self.guild, 43, oid)
        with self.assertRaises(DomainError):
            self.store.cancel_my_order(self.other_guild, 42, oid)
        self.store.cancel_my_order(self.guild, 42, oid)
        self.assertEqual(self.store.get_order(self.guild, oid)['status'], 'cancelled')
        with self.assertRaises(DomainError):
            self.store.cancel_my_order(self.guild, 42, oid)

    def test_user_cannot_cancel_paid_order(self):
        oid = self.store.create_order(self.guild, 42, self.product())['id']
        for status in ('accepted', 'awaiting_payment', 'paid'):
            self.store.update_order(self.guild, oid, status)
        with self.assertRaises(DomainError):
            self.store.cancel_my_order(self.guild, 42, oid)

    def test_cancel_terminal(self):
        order_id = self.store.create_order(self.guild, 77, self.product())['id']
        self.store.update_order(self.guild, order_id, 'cancelled')
        with self.assertRaises(DomainError):
            self.store.update_order(self.guild, order_id, 'accepted')

    def test_paid_value_is_not_claimed_as_revenue(self):
        pid = self.product(2500)
        o = self.store.create_order(self.guild, 77, pid, 2)
        self.assertEqual(self.store.metrics(self.guild)['tracked_paid_value'], 0)
        self.store.update_order(self.guild, o['id'], 'accepted')
        self.store.update_order(self.guild, o['id'], 'awaiting_payment')
        self.store.update_order(self.guild, o['id'], 'paid')
        self.assertEqual(self.store.metrics(self.guild)['tracked_paid_value'], 5000)
        self.store.update_order(self.guild, o['id'], 'refunded')
        self.assertEqual(self.store.metrics(self.guild)['tracked_paid_value'], 0)

    def test_checkin_only_once_per_kst_day(self):
        time_one = datetime(2026, 11, 3, 14, 59, tzinfo=timezone.utc)  # 23:59 KST
        time_two = datetime(2026, 11, 3, 15, 1, tzinfo=timezone.utc)  # next day KST
        self.assertEqual(self.store.checkin(self.guild, 50, time_one), (True, 1))
        self.assertEqual(self.store.checkin(self.guild, 50, time_one), (False, 1))
        self.assertEqual(self.store.checkin(self.guild, 50, time_two), (True, 2))
        self.assertEqual(self.store.leaderboard(self.guild)[0]['checkin_count'], 2)

    def test_checkin_isolation(self):
        self.store.checkin(self.guild, 10)
        self.assertEqual(self.store.leaderboard(self.other_guild), [])
        self.assertEqual(self.store.delete_checkins(self.other_guild, 10), 0)
        self.assertEqual(self.store.delete_checkins(self.guild, 10), 1)
        self.assertEqual(self.store.leaderboard(self.guild), [])

    def test_naive_datetime_refused(self):
        with self.assertRaises(DomainError):
            self.store.checkin(self.guild, 3, datetime(2026, 1, 1))

    def test_event_registration_and_capacity(self):
        start = datetime.now(timezone.utc) + timedelta(days=1)
        event_id = self.store.create_event(self.guild, 1, '작업 모임', start, 2)
        self.assertEqual(self.store.join_event(self.guild, event_id, 12), (1, 2))
        with self.assertRaises(DomainError):
            self.store.join_event(self.guild, event_id, 12)
        self.assertEqual(self.store.join_event(self.guild, event_id, 13), (2, 2))
        with self.assertRaises(DomainError):
            self.store.join_event(self.guild, event_id, 14)
        self.assertEqual(self.store.upcoming_events(self.guild)[0]['attendees'], 2)
        self.store.leave_event(self.guild, event_id, 12)
        self.assertEqual(self.store.join_event(self.guild, event_id, 14), (2, 2))

    def test_event_isolation_and_cancel(self):
        start = datetime.now(KST) + timedelta(days=5)
        event_id = self.store.create_event(self.guild, 1, '영화 감상', start, 5)
        with self.assertRaises(DomainError):
            self.store.join_event(self.other_guild, event_id, 33)
        with self.assertRaises(DomainError):
            self.store.cancel_event(self.other_guild, event_id)
        self.store.cancel_event(self.guild, event_id)
        self.assertEqual(self.store.upcoming_events(self.guild), [])
        with self.assertRaises(DomainError):
            self.store.join_event(self.guild, event_id, 33)

    def test_event_invalid(self):
        now = datetime.now(timezone.utc)
        for start in (now - timedelta(days=1), now + timedelta(days=200)):
            with self.assertRaises(DomainError):
                self.store.create_event(self.guild, 1, '모임', start, 10)
        with self.assertRaises(DomainError):
            self.store.create_event(self.guild, 1, '모임', now + timedelta(days=2), 1)

    def test_donation_url(self):
        self.assertIsNone(self.store.donation_url(self.guild))
        self.store.set_donation_url(self.guild, 'https://example.com/tyrvel')
        self.assertEqual(self.store.donation_url(self.guild), 'https://example.com/tyrvel')
        self.assertIsNone(self.store.donation_url(self.other_guild))

    def test_order_notifications_per_guild(self):
        self.assertIsNone(self.store.order_channel_id(self.guild))
        self.store.set_order_channel(self.guild, 1234567890)
        self.assertEqual(self.store.order_channel_id(self.guild), 1234567890)
        self.assertIsNone(self.store.order_channel_id(self.other_guild))
        with self.assertRaises(DomainError):
            self.store.set_order_channel(self.guild, -1)

    def test_database_reopen_preserves_data(self):
        product_id = self.product()
        again = Store(self.store.db_path)
        self.assertEqual(again.products(self.guild)[0]['id'], product_id)

    def test_url_rejects_unsafe_values(self):
        values = ['http://example.com', 'https://localhost/x', 'https://127.0.0.1/x',
                  'https://10.0.0.1', 'https://user:pass@example.com', 'file:///etc/passwd',
                  'javascript:alert(1)', 'https://example.com:8080/x', 'https://example.com/space here']
        for item in values:
            with self.subTest(item=item), self.assertRaises(DomainError):
                valid_external_url(item)


if __name__ == '__main__':
    unittest.main()

"""v1.1 engagement stats and v1.0 DB compatibility."""
import tempfile
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path
from tyrvelhub.store import Store, KST, DomainError

class ProfileTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.store = Store(Path(self.tmp.name) / 'legacy.sqlite3')
        self.anchor = datetime(2026, 11, 3, 20, tzinfo=KST)

    def tearDown(self):
        self.tmp.cleanup()

    def test_empty_profile(self):
        data = self.store.user_profile(1, 2, self.anchor)
        self.assertEqual((data['days'], data['streak'], data['level'], data['rank']), (0, 0, 1, None))

    def test_rank_streak_and_level(self):
        for delta in range(7):
            self.store.checkin(1, 2, self.anchor - timedelta(days=delta))
        self.store.checkin(1, 4, self.anchor)
        data = self.store.user_profile(1, 2, self.anchor)
        self.assertEqual((data['days'], data['streak'], data['xp'], data['level'], data['rank']), (7,7,70,2,1))
        self.assertEqual(data['days_to_next_level'], 7)
        self.assertEqual(self.store.user_profile(1,4,self.anchor)['rank'],2)
        self.assertIsNone(self.store.user_profile(2,2,self.anchor)['rank'])

    def test_yesterday_continuity_and_streak_expiry(self):
        self.store.checkin(1, 2, self.anchor - timedelta(days=2))
        self.store.checkin(1, 2, self.anchor - timedelta(days=1))
        self.assertEqual(self.store.user_profile(1, 2, self.anchor)['streak'], 2)
        self.assertEqual(self.store.user_profile(1, 2, self.anchor + timedelta(days=1))['streak'], 0)

    def test_checkin_deletion_clears_profile(self):
        self.store.checkin(1,2,self.anchor)
        self.store.delete_checkins(1,2)
        self.assertEqual(self.store.user_profile(1,2,self.anchor)['xp'],0)

    def test_reopen_legacy_database(self):
        self.store.checkin(1,2,self.anchor)
        upgraded = Store(self.store.db_path)
        self.assertEqual(upgraded.user_profile(1,2,self.anchor)['days'],1)

    def test_naive_time_rejected(self):
        with self.assertRaises(DomainError):
            self.store.user_profile(1,2,datetime(2026,11,3))

if __name__ == '__main__':
    unittest.main()

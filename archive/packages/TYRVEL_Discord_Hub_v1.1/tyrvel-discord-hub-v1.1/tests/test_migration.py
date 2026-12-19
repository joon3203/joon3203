"""No-overwrite snapshot migration smoke test. No actual bot token is used."""
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile
import shutil
import unittest
from tyrvelhub.store import Store

SCRIPT = Path(__file__).resolve().parents[1] / 'tools' / 'migrate_v1.py'

class MigrationTests(unittest.TestCase):
    def test_preserve_legacy_db_and_env(self):
        with tempfile.TemporaryDirectory() as t:
            root = Path(t)
            old, new = root/'old', root/'new'
            old.mkdir(); new.mkdir()
            (new/'tools').mkdir()
            shutil.copy2(SCRIPT, new/'tools'/'migrate_v1.py')
            (old/'.env').write_text('DISCORD_BOT_TOKEN=NEVER_PRINT_ME\nDISCORD_GUILD_ID=123\nDATABASE_PATH=data/my-custom.sqlite3\n')
            legacy = Store(old/'data'/'my-custom.sqlite3')
            legacy.add_product(123, 'Website', 'Demo', 10000)
            legacy.checkin(123, 789)
            cmd = [sys.executable, str(new/'tools'/'migrate_v1.py'), str(old)]
            run = subprocess.run(cmd, capture_output=True, text=True)
            self.assertEqual(run.returncode, 0, run.stderr)
            self.assertNotIn('NEVER_PRINT_ME', run.stdout)
            self.assertEqual(Store(new/'data'/'tyrvel.sqlite3').products(123)[0]['name'], 'Website')
            self.assertEqual(Store(new/'data'/'tyrvel.sqlite3').user_profile(123,789)['days'], 1)
            self.assertTrue((old/'data'/'my-custom.sqlite3').is_file())
            self.assertIn('DATABASE_PATH=data/tyrvel.sqlite3', (new/'.env').read_text())
            retry = subprocess.run(cmd, capture_output=True, text=True)
            self.assertNotEqual(retry.returncode, 0, 'Must reject overwrite on retry')

if __name__ == '__main__':
    unittest.main()

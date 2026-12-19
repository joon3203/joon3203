import tempfile,unittest
from pathlib import Path
from h04_third_control import ROMAN,extract

class Third(unittest.TestCase):
    def test_chapter_split_and_boilerplate(self):
        prose=' '.join(['man']*165)
        s=['<html><body><p>ignore front matter here</p>']
        for i,k in enumerate(ROMAN):
            t='east' if i<7 else 'west'
            s.extend([f'<h2><span class="pagenum">p. 2</span>CHAPTER {k}</h2>',
            f'<p class="gutsumm">skip summary now</p><p>{t} {prose} <sup>note</sup></p>'])
        s.extend(['<h2>FOOTNOTES</h2><p>skip final matter</p></body></html>'])
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'sample.html'
            p.write_text(''.join(s))
            (tr,te),digest=extract(p)
            self.assertEqual(te.count('east'),7)
            self.assertEqual(tr.count('west'),27)
            self.assertNotIn('east',tr)
            self.assertNotIn('west',te)
            self.assertNotIn('note',tr)
            self.assertNotIn('skip',te)
            self.assertEqual(len(digest),64)

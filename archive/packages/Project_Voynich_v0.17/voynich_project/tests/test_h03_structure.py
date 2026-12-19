import unittest
from h03_structure import read_paragraphs,get_design,run
class StructureTests(unittest.TestCase):
    def test_tags_titles_and_paragraph_boundaries(self):
        raw='<f1r> $Q=A $H=@ $I=H\n<f1r.1,@P0> <%><@H=2>abc.def\n<f1r.2,=Pt>title\n<f1r.3,+P0> def<~>abc<\x24>\n<f1r.4,+P0> d.abc\n'
        rows,audit=read_paragraphs(raw)
        self.assertEqual([r[-2] for r in rows],['first','last'])
        self.assertEqual([r[2:5] for r in rows],[('A','2','H')]*2)
        self.assertEqual(rows[1][-1],['def',None,'abc'])
        self.assertEqual(audit['outside_paragraph_lines'],1)
        self.assertEqual(audit['excluded_titles'],1)
    def test_halves_preserve_missing_and_endpoints(self):
        i,g,e,n=get_design(['a','ab','bb',None,'f','ff','fff'])
        self.assertEqual(g,[[1,2],[4,5]])
        self.assertEqual(e,[0,1,4,5])
        self.assertEqual(n,4)
    def test_no_movable_edges(self):
        self.assertEqual(run([('f1r','1','A','1','H','A','single',['a','b','c'])])['tested_edges'],0)

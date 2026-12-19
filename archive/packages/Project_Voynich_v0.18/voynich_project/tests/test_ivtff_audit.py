import unittest
from ivtff_audit import inventory, structural_reference

class IVTTReferenceTests(unittest.TestCase):
    def test_titles_close_paragraph_without_adding_rows(self):
        rows = inventory("""<f1r> <! $H=1>
<f1r.1,+P0> outsider
<f1r.2,@P0> <%>a<~>b
<f1r.3,+P0> c.d
<f1r.4,=Pt> title<$>
<f1r.5,+P0> <%>d.c<$>
<f1v.1,+P0> newpage<$>""")
        roles, outside, n = structural_reference(rows)
        self.assertEqual(roles, {("f1r","2"):"first",("f1r","3"):"last",("f1r","5"):"single"})
        self.assertEqual((outside,n),(2,2))
    def test_empty_or_unclosed_blocks_do_not_contribute(self):
        roles, outside, n = structural_reference(inventory(
            "<f1r.1,@P0> <%>a\n<f1r.2,+P0> <%>b\n<f1v.1,=Pt> <%>title<$>"))
        self.assertEqual((roles,outside,n),({},2,0))
    def test_duplicate_locus_rejected(self):
        with self.assertRaises(ValueError):
            inventory("<f1r.1,+P0> a\n<f1r.1,+P0> b")

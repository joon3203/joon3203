import unittest
from voynich import parse, tokenize, metrics, split_name, near, adjacency

SYNTHETIC = '''#=IVTFF Eva- 2.0 M 5
<f1r> <! $L=A $H=1 $I=H>
<f1r.1,@P0> <%>qokey.okey.[a:o]l.daiin<->dain<$>
<f1r.2,@L0> excluded
<f1v> <! $L=B $H=2>
<f1v.1,+P0> qokey.qokey
'''
class Tests(unittest.TestCase):
    def test_tokenize(self):
        self.assertEqual(tokenize('qo<!note>.ol,or.[a:o]l<->dar'), ['qo',None,None,None,'dar'])
        self.assertEqual(tokenize('ol,or','split'), ['ol','or'])
        self.assertEqual(tokenize('ol,or','join'), ['olor'])
    def test_parse(self):
        lines=parse(SYNTHETIC); self.assertEqual(len(lines),2)
        self.assertEqual(lines[1].language,'B')
        self.assertEqual(metrics(lines)['q_initial'],3)
        self.assertEqual(metrics(lines)['q_removed_form_rate'],1)
    def test_split(self): self.assertEqual(split_name('f89r2'),split_name('f89v1'))
    def test_near(self):
        self.assertTrue(near('dain','daiin')); self.assertTrue(near('qokey','okey')); self.assertFalse(near('abc','xyz'))
    def test_random(self):
        lines=parse(SYNTHETIC); result=adjacency(lines,20,408)
        self.assertEqual(result,adjacency(lines,20,408)); self.assertEqual(result['eligible_edges'],2)
if __name__=='__main__': unittest.main()

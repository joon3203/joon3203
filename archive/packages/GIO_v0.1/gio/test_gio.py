import math
from pathlib import Path
import unittest
import torch
from core import GeometricProposal, points, propose, procrustes, rotation, solve_analogy, verify
from cli import Assistant, parse


class GeometryTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        torch.set_num_threads(1)
        cls.model = GeometricProposal()
        cls.model.load_state_dict(torch.load(Path(__file__).with_name('checkpoint.pt'),weights_only=True)['state_dict'])
        cls.model.eval()
        cls.a = torch.tensor([[0.,0.],[1.,0.],[0.,2.],[2.,3.]],dtype=torch.float64)

    def test_rotation_reflection_transfer(self):
        for reflected in (False,True):
            r = rotation(torch.tensor(.783,dtype=torch.float64))*2.7
            if reflected:
                r[:,0] *= -1
            b = self.a @ r.T + torch.tensor([12.,-7.])
            c = torch.tensor([[4.,5.],[-2.,8.]],dtype=torch.float64)
            result = solve_analogy(self.model,self.a.tolist(),b.tolist(),c.tolist())
            self.assertEqual(result['status'],'verified_under_assumptions')
            self.assertTrue(torch.allclose(torch.tensor(result['points'],dtype=torch.float64), c@r.T+torch.tensor([12.,-7.]),atol=1e-5))
            self.assertEqual(result['reflection'],reflected)

    def test_joint_permutation(self):
        b = self.a @ rotation(torch.tensor(1.2,dtype=torch.float64)).T + 3
        order = [2,0,3,1]
        first = propose(self.model,self.a[None],b[None])
        second = propose(self.model,self.a[order][None],b[order][None])
        self.assertTrue(torch.allclose(first[0],second[0],atol=1e-9))

    def test_incompatible_shape_abstains(self):
        b = self.a.clone()
        b[-1] += torch.tensor([4.,-3.])
        self.assertEqual(solve_analogy(self.model,self.a.tolist(),b.tolist(),[[0,0]])['status'],'abstained')

    def test_shear_abstains(self):
        b = self.a @ torch.tensor([[1.,.8],[0.,1.]],dtype=torch.float64)
        self.assertEqual(solve_analogy(self.model,self.a.tolist(),b.tolist(),[[0,0]])['status'],'abstained')

    def test_degenerate_abstains(self):
        for a in ([[0,0]], [[0,0],[1,1]], [[0,0],[1,1],[2,2]], [[1,1]]*4):
            self.assertEqual(solve_analogy(self.model,a,a,[[3,4]])['status'],'abstained')

    def test_verifier_rejects_wrong_prediction(self):
        check = verify(self.a,self.a,torch.eye(2,dtype=torch.float64),torch.tensor([1.,0.]))
        self.assertFalse(check['passed'])

    def test_analytic_baseline(self):
        b = self.a @ rotation(torch.tensor(-2.1,dtype=torch.float64)).T*1.4-9
        m,t,e = procrustes(self.a[None],b[None])
        self.assertLess(float(e[0]),1e-10)
        self.assertTrue(verify(self.a,b,m[0],t[0])['passed'])

    def test_commands(self):
        assistant = Assistant()
        result = assistant.answer('회전 90도 [[1,0],[0,1]] 해줘')
        self.assertTrue(torch.allclose(torch.tensor(result['points']),torch.tensor([[0.,1.],[-1.,0.]]),atol=1e-6))
        self.assertEqual(assistant.answer('거리 [[0,0],[3,4]]')['distance'],5.)
        self.assertEqual(assistant.answer('반사 x축 [[1,2]]')['points'],[[1.,-2.]])
        self.assertEqual(assistant.answer('이동 2 -1 [[0,0]]')['points'],[[2.,-1.]])
        self.assertEqual(assistant.answer('확대 2배 [[1,2]]')['points'],[[2.,4.]])

    def test_unknown_and_invalid_commands(self):
        assistant = Assistant()
        for text in ['리만 가설을 증명해줘','회전 90도 [[1,0]] 그리고 반사해',
                     '거리 [[0,0]]','확대 -2배 [[1,2]]','회전 90도 [[NaN,0]]',
                     '회전 90도 [1,2]','이동 1e999 2 [[0,0]]','유추 {}']:
            self.assertEqual(assistant.answer(text)['status'],'abstained',text)

    def test_mismatched_pairs(self):
        with self.assertRaises(ValueError):
            solve_analogy(self.model,self.a.tolist(),[[1,2]],[[0,0]])


if __name__ == '__main__':
    unittest.main(verbosity=2)

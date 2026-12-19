import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import torch
from model import Config,Reasoner,load_checkpoint,save_checkpoint
from tokenizer import encode,decode,batch,input_tensor
from data import build,read_jsonl,write_jsonl
from chat import predict,append_feedback
from adapt import adapt


class Tests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        torch.set_num_threads(1)

    def small(self,kind='loop'):
        torch.manual_seed(5)
        return Reasoner(Config(kind=kind,width=32,slots=8,steps=2,layers=2,max_input=128,max_output=12))

    def test_utf8_lossless(self):
        for text in ('한국어 명령','A -> 3','영어 English 日本語 🧠'):
            self.assertEqual(decode(encode(text,128)),text)

    def test_no_silent_truncation(self):
        with self.assertRaises(ValueError):
            encode('가'*100,128)

    def test_gradient_reaches_input_and_recurrence(self):
        model=self.small()
        x,y=batch([{'input':'순서를 뒤집어: 1 2 3','target':'3 2 1'}],max_output=12)
        torch.nn.functional.cross_entropy(model(x).flatten(0,1),y.flatten(),ignore_index=0).backward()
        for name in ('embedding.weight','local.0.weight','read.attn.q.weight','think.attn.q.weight','output.1.weight'):
            gradient=dict(model.named_parameters())[name].grad
            self.assertIsNotNone(gradient)
            self.assertGreater(float(gradient.abs().sum()),0.)

    def test_padding_invariance(self):
        for kind in ('loop','transformer'):
            model=self.small(kind).eval()
            x=input_tensor('A')
            padded=torch.nn.functional.pad(x,(0,17))
            self.assertTrue(torch.allclose(model(x),model(padded),atol=2e-5),kind)

    def test_checkpoint_roundtrip(self):
        with tempfile.TemporaryDirectory() as folder:
            path=Path(folder)/'checkpoint.pt'
            model=self.small().eval()
            save_checkpoint(path,model,{'test':True})
            restored,meta=load_checkpoint(path)
            restored.eval()
            x=input_tensor('한글도 처리')
            self.assertTrue(torch.equal(model(x),restored(x)))
            self.assertTrue(meta['metadata']['test'])

    def test_weight_training_learns_examples(self):
        model=self.small()
        rows=[{'input':'하나','target':'1'},{'input':'둘','target':'2'},{'input':'셋','target':'3'}]
        x,y=batch(rows,max_output=12)
        optimizer=torch.optim.Adam(model.parameters(),lr=.003)
        def objective():
            return torch.nn.functional.cross_entropy(model(x).flatten(0,1),y.flatten(),ignore_index=0)
        start=float(objective().detach())
        for _ in range(160):
            optimizer.zero_grad(); loss=objective(); loss.backward(); optimizer.step()
        self.assertLess(float(objective().detach()),start*.1)
        answers=[decode(ids) for ids in model(x).argmax(-1).tolist()]
        self.assertEqual(answers,['1','2','3'])

    def test_dataset_splits_are_disjoint(self):
        with tempfile.TemporaryDirectory() as folder:
            manifest=build(folder,80,16)
            seen=set()
            for split in manifest['splits']:
                rows=read_jsonl(Path(folder)/(split+'.jsonl'))
                prompts={r['input'] for r in rows}
                self.assertEqual(len(prompts),len(rows))
                self.assertFalse(seen & prompts)
                seen |= prompts

    def test_feedback_persistence_and_conflict(self):
        with tempfile.TemporaryDirectory() as folder:
            path=Path(folder)/'feedback.jsonl'
            config=self.small().config
            self.assertTrue(append_feedback(path,'질문','1',config))
            self.assertFalse(append_feedback(path,'질문','1',config))
            with self.assertRaises(ValueError):
                append_feedback(path,'질문','2',config)
            self.assertEqual(read_jsonl(path)[0]['target'],'1')

    def test_adaptation_rejection_keeps_active_weights(self):
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder)
            rows=[{'input':'A','target':'1'}]
            for name in ('feedback','train','validation'):
                write_jsonl(root/(name+'.jsonl'),rows)
            model=self.small()
            before={k:v.clone() for k,v in model.state_dict().items()}
            # Force the independent guard to reject; candidate still trains.
            def reject(*args,**kwargs):
                return {'exact_match':{'all':{'accuracy':0.}},'loss_per_target_token':2.}
            with patch('adapt.evaluate',side_effect=reject):
                report=adapt(model,root/'feedback.jsonl',root/'train.jsonl',root/'validation.jsonl',root/'user.pt',torch.device('cpu'),steps=2)
            self.assertFalse(report['promoted'])
            self.assertGreater(report['weight_change_l2'],0.)
            self.assertFalse((root/'user.pt').exists())
            self.assertTrue(all(torch.equal(v,model.state_dict()[k]) for k,v in before.items()))

    def test_recurrence_is_executed(self):
        model=self.small().eval()
        x=input_tensor('abc')
        one,trace1=model(x,steps=1,return_trace=True)
        three,trace3=model(x,steps=3,return_trace=True)
        self.assertEqual(len(trace1),1); self.assertEqual(len(trace3),3)
        self.assertFalse(torch.allclose(one,three))

    def test_generic_input_needs_no_task_parser(self):
        model=self.small().eval()
        result=predict(model,'이 문장은 등록된 명령이 아니다',torch.device('cpu'))
        self.assertIn('answer',result)
        self.assertEqual(len(result['state_changes']),2)


if __name__=='__main__':
    unittest.main(verbosity=2)

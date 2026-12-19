"""Reproducible held-out evaluation, strong analytic and random-init baselines."""
import json
from pathlib import Path
import platform
import statistics
import time
import torch
from core import GeometricProposal, propose, procrustes, synthetic, verify


def measure(fn, x, y, target_matrix=None, target_shift=None):
    fn(x[:8], y[:8])
    durations = []
    for _ in range(3):
        start = time.perf_counter()
        matrix, shift, error = fn(x, y)
        durations.append(time.perf_counter()-start)
    row = {'fit_success_at_1e-5':float((error < 1e-5).double().mean()),
           'median_relative_rms':float(error.median()),
           'p95_relative_rms':float(torch.quantile(error, .95)),
           'batch_seconds_median':statistics.median(durations),
           'amortized_ms_per_problem':1000*statistics.median(durations)/len(x)}
    if target_matrix is not None:
        # Independent C points: evaluates actual transfer, not only training fit.
        gen = torch.Generator().manual_seed(711)
        c = torch.randn(len(x), 9, 2, generator=gen, dtype=x.dtype)*3
        d = c @ target_matrix.transpose(-1, -2) + target_shift
        predicted = c @ matrix.transpose(-1, -2) + shift
        error_c = (predicted-d).square().sum(-1).mean(-1).sqrt()
        norm = (d-d.mean(-2,keepdim=True)).square().sum(-1).mean(-1).sqrt()
        row['transfer_success_at_1e-5'] = float((error_c/norm < 1e-5).double().mean())
    return row


def main():
    torch.set_num_threads(1)
    root = Path(__file__).parent
    model = GeometricProposal()
    model.load_state_dict(torch.load(root/'checkpoint.pt', weights_only=True)['state_dict'])
    model.eval()
    gen = torch.Generator().manual_seed(9901)
    result = {'environment':{'torch':str(torch.__version__), 'device':'CPU', 'threads':1,
                             'platform':platform.platform()},
              'note':'Synthetic ordered point tasks only. Batch amortized timings, not interactive latency. No LLM comparison. One training seed.',
              'test_seed':9901, 'cases_per_split':512, 'splits':{}}
    for name, n, scales, offset in [('in_distribution',5,(-.7,.7),3.),
                                    ('ood_point_count_scale_translation',17,(-2.3,2.3),30.)]:
        x,y,exact_matrix,exact_shift = synthetic(512,n,gen,scales,offset,dtype=torch.float64,return_truth=True)
        methods = {
            'learned_proposal_only': lambda a,b: propose(model,a,b,steps=0),
            'learned_plus_8_steps': lambda a,b: propose(model,a,b,steps=8),
            'learned_plus_64_steps': lambda a,b: propose(model,a,b,steps=64),
            'random_plus_8_steps': lambda a,b: propose(model,a,b,steps=8,random_init=True,generator=torch.Generator().manual_seed(88)),
            'random_plus_64_steps': lambda a,b: propose(model,a,b,steps=64,random_init=True,generator=torch.Generator().manual_seed(88)),
            'analytic_procrustes': procrustes}
        result['splits'][name] = {key:measure(fn,x,y,exact_matrix,exact_shift) for key,fn in methods.items()}
    x,y,_,_ = synthetic(256,7,gen,dtype=torch.float64)
    y[:,0] += torch.tensor([1.7,-2.3])
    m,t,_ = propose(model,x,y)
    accepted = sum(verify(x[i],y[i],m[i],t[i])['passed'] for i in range(len(x)))
    result['corrupted_correspondences'] = {'cases':len(x),'false_accepts':accepted,
        'note':'Single perturbed corresponding point. Not an exhaustive safety guarantee.'}
    (root/'results.json').write_text(json.dumps(result,indent=2),encoding='utf-8')
    print(json.dumps(result,indent=2))


if __name__ == '__main__':
    main()

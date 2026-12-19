import json,sys,os,hashlib,math,platform,statistics
from pathlib import Path
from importlib.metadata import version
from score import read,score
os.chdir(Path(__file__).resolve().parent)
seeds=(17,41,83)
arms=('paired','separate')
base='Qwen/Qwen3-1.7B-Base'
splits=('dev','test','transfer')
out=Path('results')
def save(file,obj):
    temp=file.with_suffix('.tmp')
    temp.write_text(json.dumps(obj,ensure_ascii=False,indent=2,allow_nan=False))
    temp.replace(file)
def batches(name):
    return [x['ids'] for x in read(name+'.jsonl')]
def check():
    seen=set()
    for part,n in zip(('train',)+splits,(512,64,128,128)):
        rows=read(part+'.jsonl')
        assert len(rows)==n
        for r in rows:
            assert r['id'] not in seen
            seen.add(r['id'])
            y=(all if r['rule']=='AND' else any)(r['bits'])
            assert r['completion']==(' A' if y else ' B')
        if part=='train': train={r['id']:r for r in rows}
    for s in seeds:
        a,b=[batches(f'{arm}_{s}') for arm in arms]
        for plan,k in ((a,4),(b,8)):
            assert len(plan)==64 and sorted(sum(plan,[]))==sorted(train)
            for ids in plan:
                assert len(ids)==8 and len({train[i]['pair'] for i in ids})==k
        def sig(ids):
            return [(train[i]['prompt'].split(' 심사')[0],train[i]['rule'],train[i]['completion']) for i in ids]
        assert list(map(sig,a))==list(map(sig,b))
    print('832문항 · 6개 학습 순서표 검증 완료')
def report(results):
    lines=['# PROMETHEUS 01','', '단위는 %이며 마지막 두 열은 전이 문항 중 결론이 바뀌는 쌍과 유지되는 쌍의 정답률이다.','',
           '|실험|개발 쌍|새 주제 쌍|전이 단일|전이 쌍|변경|유지|','|---|---:|---:|---:|---:|---:|---:|']
    for name,r in results.items():
        t=r['transfer']
        vals=[r['dev']['pair'],r['test']['pair'],t['single'],t['pair'],t['switch'],t['same']]
        lines.append('|'+name+'|'+'|'.join(f'{x*100:.2f}' for x in vals)+'|')
    p=lambda name:results[name]['transfer']['pair']
    d=[100*(p(f'paired_{s}')-p(f'separate_{s}')) for s in seeds]
    lines+=['','전이 쌍 정답률 차이 (paired − separate)','']+[f'- 시드 {s}  {x:+.2f}%p' for s,x in zip(seeds,d)]
    lines+=['',f'평균 {statistics.mean(d):+.2f}%p · 범위 {min(d):+.2f} ~ {max(d):+.2f}%p','',
            '세 시드 모두 paired가 separate와 원본을 넘었다. 독립 문형에서 재검증한다.' if min(d)>0 and all(p(f'paired_{s}')>p('base') for s in seeds) else '세 시드 모두에서 두 기준을 넘지는 못했다.','',
            '문형이 반복되는 소규모 실험이다. 일반 지능과 인간 학습에 관한 결론은 유보한다.']
    return '\n'.join(lines)

def setup():
    global mx,nn,optim,tree_map,tree_flatten,LoRALinear
    import mlx.core as mx, mlx.nn as nn, mlx.optimizers as optim
    from mlx.utils import tree_map,tree_flatten
    from mlx_lm.tuner.lora import LoRALinear

def encode(tokenizer):
    data={}
    labels=None
    for split in ('train',)+splits:
        rows={}
        for r in read(split+'.jsonl'):
            p=tokenizer.encode(r['prompt'],add_special_tokens=False)
            full=[tokenizer.encode(r['prompt']+x,add_special_tokens=False) for x in (' A',' B')]
            if not all(seq[:-1]==p for seq in full):
                raise ValueError('정답 토큰 경계 오류')
            ids=[seq[-1] for seq in full]
            if labels is None: labels=ids
            assert labels==ids and ids[0]!=ids[1]
            rows[r['id']]=(p,ids[int(r['completion']==' B')])
        data[split]=rows
    return data,labels

def evaluate(model,rows,labels,split,folder):
    model.eval()
    pred=[]
    for i,(key,(tokens,_)) in enumerate(rows.items(),1):
        logits=model.model.embed_tokens.as_linear(model.model(mx.array([tokens]))[:,-1,:])[0]
        margin=(logits[labels[0]].astype(mx.float32)-logits[labels[1]].astype(mx.float32)).item()
        if not math.isfinite(margin): raise ValueError('logit 오류')
        pred.append(dict(id=key,label='A' if margin>=0 else 'B',margin=margin))
        if i%32==0: print(split,i,'/',len(rows),flush=True)
    (folder/(split+'.jsonl')).write_text(''.join(json.dumps(x)+'\n' for x in pred))
    return score(split,pred)

def weights(model):
    w=dict(tree_flatten(model.trainable_parameters()))
    assert len(w)==32 and all(k.endswith(('lora_a','lora_b')) for k in w)
    return w

def attach(model,seed):
    model.freeze()
    mx.random.seed(seed)
    for layer in model.layers[-8:]:
        for key in ('q_proj','v_proj'):
            a=layer.self_attn
            setattr(a,key,LoRALinear.from_base(getattr(a,key),r=8,scale=2.,dropout=0.))
    mx.eval(weights(model))
def loss(model,x,y):
    logits=model.model.embed_tokens.as_linear(model.model(x)[:,-1,:]).astype(mx.float32)
    return nn.losses.cross_entropy(logits,y).mean()

def fit(model,rows,plan,folder):
    model.train()
    opt=optim.AdamW(learning_rate=1e-4,weight_decay=0.)
    grad=nn.value_and_grad(model,loss)
    with (folder/'steps.jsonl').open('w') as log:
        for step,ids in enumerate(plan,1):
            total=None
            losses=[]
            for key in ids:
                tokens,target=rows[key]
                value,g=grad(model,mx.array([tokens]),mx.array([target]))
                total=g if total is None else tree_map(lambda a,b:a+b,total,g)
                mx.eval(value,total)
                losses.append(value.item())
            avg=statistics.mean(losses)
            if not math.isfinite(avg): raise ValueError('loss 오류')
            opt.update(model,tree_map(lambda a:a/len(ids),total))
            mx.eval(model.trainable_parameters(),opt.state)
            print(json.dumps(dict(step=step,ids=ids,loss=avg)),file=log,flush=True)
            if step<=2 or step%4==0:print(folder.name,step,'/',len(plan),'loss',round(avg,4),flush=True)
    assert [row['ids'] for row in read(folder/'steps.jsonl')]==plan
    assert any(mx.any(v!=0).item() for k,v in weights(model).items() if k.endswith('lora_b'))
    mx.save_safetensors(str(folder/'adapter.safetensors'),weights(model))

def tiny():
    from mlx_lm.models.qwen3 import Model,ModelArgs
    mx.random.seed(9)
    return Model(ModelArgs(model_type='qwen3',hidden_size=16,num_hidden_layers=8,
        intermediate_size=32,num_attention_heads=2,rms_norm_eps=1e-6,vocab_size=64,
        num_key_value_heads=1,max_position_embeddings=256,head_dim=8,
        tie_word_embeddings=True,rope_theta=10000.))
def smoke():
    import tempfile
    class Fake:
        def encode(self,s,**kw):
            suffix=s[-2:] in (' A',' B')
            text=s[:-2] if suffix else s
            return [ord(x)%60 for x in text[:8]]+([60+int(s[-1]=='B')] if suffix else [])
    data,labels=encode(Fake())
    with tempfile.TemporaryDirectory() as t:
        path=Path(t)
        for arm in arms:
            m=tiny()
            attach(m,17)
            initial=weights(m)
            if arm==arms[0]: reference=initial
            else: assert all(mx.array_equal(v,reference[k]).item() for k,v in initial.items())
            fit(m,data['train'],batches(arm+'_17')[:2],path)
            assert len(mx.load(str(path/'adapter.safetensors')))==32
            r=evaluate(m,data['dev'],labels,'dev',path)
            assert 0<=r['pair']<=1
        print('임시 모델 MLX 테스트 통과')
if __name__=='__main__' and '--smoke' in sys.argv:
    check()
    setup()
    smoke()
    sys.exit()

revision='ea980cb0a6c2ae4b936e82123acc929f1cec04c1'
def execute(loader,tokenizer,config):
    data,labels=encode(tokenizer)
    out.mkdir(exist_ok=True)
    meta=out/'config.json'
    if meta.exists() and json.loads(meta.read_text())!=config:
        raise RuntimeError('환경이나 데이터가 변경됨. 기존 results 폴더의 이름을 바꾼 뒤 다시 실행하세요.')
    save(meta,config)
    results={}
    for name in ['base']+[f'{a}_{s}' for s in seeds for a in arms]:
        folder=out/name
        folder.mkdir(exist_ok=True)
        done=folder/'metrics.json'
        if done.exists():
            print(name,'완료 기록 사용')
            results[name]=json.loads(done.read_text())
            continue
        print(name,'시작',flush=True)
        m=loader()
        if name!='base':
            seed=int(name.split('_')[1])
            attach(m,seed)
            fit(m,data['train'],batches(name),folder)
        r={}
        for part in splits:
            r[part]=evaluate(m,data[part],labels,part,folder)
            print(name,part,r[part],flush=True)
            if name=='base' and part=='dev' and r[part]['pair']>=.95:
                raise SystemExit('원본 개발 쌍 정답률이 95% 이상입니다. 난이도를 높인 후 재설계하세요.')
        r['peak_GB']=mx.get_peak_memory()/1e9
        save(done,r)
        results[name]=r
        del m
        mx.clear_cache()
    summary=report(results)
    print(summary)
    (out/'REPORT.md').write_text(summary,encoding='utf8')

if __name__=='__main__':
    check()
    setup()
    from huggingface_hub import snapshot_download
    from mlx_lm import load
    from mlx_lm.utils import load_tokenizer
    print('모델 준비 중 · 첫 실행 시 약 3.5GB 다운로드',flush=True)
    path=snapshot_download(base,revision=revision,allow_patterns=['*.json','*.safetensors','*.txt','*.jinja'])
    tok=load_tokenizer(path)
    def loader():
        m,_=load(path)
        assert m.layers[0].self_attn.q_proj.weight.dtype==mx.bfloat16
        return m
    files=sorted(Path('.').glob('*.jsonl'))+[Path('run.py'),Path('score.py')]
    config=dict(model=base,revision=revision,platform=platform.machine(),python=platform.python_version(),
        libraries={k:version(k) for k in ('mlx','mlx-lm','transformers','huggingface-hub')},
        digest=hashlib.sha256(b''.join(p.read_bytes() for p in files)).hexdigest())
    if not (out/'config.json').exists():
        print('실제 모델 2단계 예비 학습 · 결과는 폐기',flush=True)
        import tempfile
        m=loader()
        attach(m,17)
        with tempfile.TemporaryDirectory() as t:
            fit(m,encode(tok)[0]['train'],batches('paired_17')[:2],Path(t))
        print('최대 메모리 GB',mx.get_peak_memory()/1e9)
        del m
        mx.clear_cache()
    execute(loader,tok,config)

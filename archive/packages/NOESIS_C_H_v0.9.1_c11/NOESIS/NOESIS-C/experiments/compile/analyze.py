"""구조 꺼내기 결과 요약. 사용: python3 analyze.py 결과.json"""
import sys,json,collections,statistics as st
for f in sys.argv[1:]:
    R=json.load(open(f,encoding='utf-8')); D=[x for x in R['data'] if not x.get('hidden')]; print('#',R['id'],len(D),'문항'); G=collections.OrderedDict()
    for x in D: G.setdefault(('번역만' if x['task']=='번역' else '문장→답' if x['task']=='문장' else '그림→답',x['form']),[]).append(x)
    M={}
    for k,v in G.items(): M[k]=st.median(x['rt'] for x in v)/1000; print(f"{k[0]} {k[1]}: {sum(x['correct'] for x in v)}/{len(v)}, 중앙값 {M[k]:.1f}초, 바로 보임 {sum(x['feel']=='바로' for x in v)}, 따짐 {sum(x['feel']=='따짐' for x in v)}, 찍음 {sum(x['feel']=='찍음' for x in v)}")
    for a in('바로','따짐'):
        v=[x for x in D if x['feel']==a and x['task']!='번역']; v and print(f"{a}: {sum(x['correct'] for x in v)}/{len(v)} 정답, {st.median(x['rt'] for x in v)/1000:.1f}초")
    if ('그림→답','그림') in M:
        for form in('직접','변환'):
            if ('문장→답',form) in M: print(f"{form}형 문장에서 그림보다 더 든 시간 {M[('문장→답',form)]-M[('그림→답','그림')]:+.1f}초")
    for k in('앞으로','거꾸로','결과만','원인부정'): v=[x for x in D if x['kind']==k]; v and print(k,f"{sum(x['correct'] for x in v)}/{len(v)}")
    print('적은 말:',R.get('note'))

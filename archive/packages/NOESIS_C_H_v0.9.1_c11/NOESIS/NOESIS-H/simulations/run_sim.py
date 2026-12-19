"""시뮬레이션 표를 다시 만든다. 먼저 kernels.c와 bulk.c를 실행해 results/에 CSV를 둔다. 사용: python3 run_sim.py"""
import csv, random, pathlib, sim
H=pathlib.Path(__file__).resolve().parents[1]/'results'; K={r['kernel']:float(r['ns']) for r in csv.DictReader(open(H/'kernels_n8.csv'))}
def save(n,rows):
    with open(H/n,'w',newline='') as f: w=csv.DictWriter(f,rows[0].keys()); w.writeheader(); w.writerows(rows)
W=['식 평가','미래 묶기']; R=[]
for w in W:
    for n in range(8,33,2):
        for a in sim.ARCH: t,o,m=sim.run(a,w,n); R.append(dict(작업=w,변수=n,구조=a,시간_ns=t,논리연산_바이트=o,주메모리_바이트=m))
save('sim_scaling.csv',R); rg=random.Random(3); R=[]
for w in W:
    for base in list(sim.ARCH)[:2]:
        for a in list(sim.ARCH)[2:]:
            z=sorted(sim.crossover(a,w,base,sim.shaken(a,rg)) or 99 for _ in range(1000)); R.append(dict(작업=w,기준=base,구조=a,기본값=sim.crossover(a,w,base),p5=z[50],중앙=z[500],p95=z[949],끝까지_느림=z.count(99)/1000))
save('crossover.csv',R); R=[]
for e in range(9):
    for a in sim.ARCH:
        one=10**e*K['K1_식평가_B']; R.append(dict(문서수=10**e,구조=a,시간_ns=one if a=='CPU 1코어(측정)' else 3e3+one/12.8 if a=='CPU 16코어' else sim.run(a,'식 평가',8,10**e)[0]))
save('batch_n8.csv',R); save('bdd_size.csv',[dict(변수=n,진리표_비트=2**n,줄=sim.bdd(sim.chain_expr,n),짝_이웃순서=sim.bdd(sim.match_near,n),짝_떨어진순서=sim.bdd(sim.match_far,n)) for n in [8,12,16,20,24]]); print('완료')

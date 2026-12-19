import csv,collections
rows=[(int(f),t,*map(int,(c,a,k,j)),o) for f,t,c,a,k,j,o in list(csv.reader(open('audit.csv')))[1:]]
for s in ('all','positive','other_unate','mixed'):
    R=[r for r in rows if s=='all' or r[1]==s]
    print(s,len(R),sum(c<64 for _,_,c,*z in R),collections.Counter((c>a,(k>j)-(k<j)) for _,_,c,a,k,j,o in R))
    C,A=[sum(r[i] for r in R)/len(R)/16 for i in (2,3)]
    print('fixed adaptive fraction',C,A,(C-A)/(4-A))
    print('counts',collections.Counter(c-a for _,_,c,a,k,j,o in R))
print('examples', [r for r in rows if r[1]=='positive' and r[2]>r[3]][:8])

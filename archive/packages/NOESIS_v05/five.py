from audit import *
def mono(n):
    if n==0:return [0,1]
    L=mono(n-1)
    return [x|(y<<(1<<(n-1))) for x in L for y in L if x&y==x]
def five(f,o):
    i=o[0];rem=tuple(j-(j>i) for j in o[1:])
    l,r=split(5,f,i)
    return merge(5,fixed(4,l,rem),fixed(4,r,rem))
if __name__=='__main__':
    L=mono(5);print('positive',len(L))
    orders=list(permutations(range(5)))
    count=Counter()
    with open('five.csv','w',newline='') as f:
        w=csv.writer(f);w.writerow('f fixed32 adaptive32 fixed_nodes adaptive_nodes order'.split())
        for t in L:
            if any(l==r for i in range(5) for l,r in [split(5,t,i)]):continue
            (c,k),o=min((five(t,o),o) for o in orders)
            a,j=adaptive(5,t)
            count[c-a]+=1
            w.writerow([t,c,a,k,j,''.join('abcde'[i] for i in o)])
    print(count)

// Independent verification: original world indices, subsets of assignments, pivot masks.
#include <bits/stdc++.h>
using namespace std;
using U=uint32_t;
int n,N; U f,yes[5],pivot[5];int loss[32][5],seen[32][32],ticket;
pair<int,int> memo[32][32];
pair<int,int> opt(int s,int z,U w){
 if(!(w&f)||!(w&~f))return {0,0};
 if(seen[s][z]==ticket)return memo[s][z];
 seen[s][z]=ticket;
 pair<int,int> best={9999,9999};
 for(int i=0;i<n;i++)if(!(s>>i&1)&&(pivot[i]&w)){
   int b=1<<i;auto l=opt(s|b,z,w&~yes[i]),r=opt(s|b,z|b,w&yes[i]);
   best=min(best,{__builtin_popcount(w)+l.first+r.first,1+l.second+r.second});
 }
 return memo[s][z]=best;
}
int main(int argc,char**argv){
 n=atoi(argv[1]);N=1<<n;U full= n==5?~0u:65535u;
 for(int i=0;i<n;i++)for(int x=0;x<N;x++)if(x>>i&1)yes[i]|=1u<<x;
 string row;getline(cin,row);int count=0;set<U> unique;
 while(getline(cin,row)){
  replace(row.begin(),row.end(),',',' ');stringstream st(row);st>>f;string type,ord;int fixedcost,adaptcost,k,j;
  if(n==4)st>>type;
  st>>fixedcost>>adaptcost>>k>>j>>ord;
  assert(unique.insert(f).second);ticket++; count++;
  for(int i=0;i<n;i++){
    int b=1<<i;
    U lo=f&~yes[i],hi=(f&yes[i])>>b;
    if(n==5)assert(!(lo&~hi));
    U u=lo^hi;assert(u);pivot[i]=u|(u<<b);
    for(int s=0;s<N;s++)if(!(s&b)){
      U masks=0;
      for(U h=u;h;h&=h-1)masks|=1u<<(__builtin_ctz(h)&s);
      loss[s][i]=__builtin_popcount(masks)*(N>>__builtin_popcount(s));
    }
  }
  int best=10000;string p=string("abcde").substr(0,n);
  do{
   int sum=0,S=0;
   for(char c:p){int i=c-'a';sum+=loss[S][i];S|=1<<i;}
   if(p==ord)assert(sum==fixedcost);
   best=min(best,sum);
  }while(next_permutation(p.begin(),p.end()));
  auto q=opt(0,0,full);
  assert(best==fixedcost&&q.first==adaptcost&&q.second==j);
 }
 cout<<n<<" verified "<<count<<endl;assert(count==(n==4?64594:6894));
}

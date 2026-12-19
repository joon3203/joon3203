/* NOESIS 핵심 연산의 두 구현. 같은 입력에서 같은 답을 내는지 검사한 뒤 시간을 잰다.
 * A. 직역판: 엔진(language.js)과 같은 절차를 스칼라로 옮김
 * B. 비트판: 상태 집합 2^8개를 256비트 하나로 보고 다섯 연산만 사용
 *    BOOL(and/or/xor/not)  FLIP(k): 상태 번호의 k번 비트 반전  SWAP(k): k,k+1번 비트 교환
 *    ANY: 공집합 검사      STEP: 다음 상태 값 모으기
 * gcc -O3 -march=native kernels.c -o kernels && ./kernels            */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <time.h>
#include <immintrin.h>
typedef uint64_t u64; typedef uint8_t u8;
typedef u64 S __attribute__((vector_size(32)));
#define N 8
#define W 256
static const u64 MK[6]={0xAAAAAAAAAAAAAAAAull,0xCCCCCCCCCCCCCCCCull,0xF0F0F0F0F0F0F0F0ull,0xFF00FF00FF00FF00ull,0xFFFF0000FFFF0000ull,0xFFFFFFFF00000000ull};
static S VAR[N]; static u64 rs=88172645463325252ull;
static u64 rnd(){rs^=rs<<13;rs^=rs>>7;rs^=rs<<17;return rs;}
static double now(){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec*1e9+t.tv_nsec;}
static inline int any(S x){return !_mm256_testz_si256((__m256i)x,(__m256i)x);}
static inline S flip(S x,int k){
  if(k<6){S m=(S){MK[k],MK[k],MK[k],MK[k]};int s=1<<k;return ((x&m)>>s)|((x&~m)<<s);}
  return k==6?(S)_mm256_permute4x64_epi64((__m256i)x,0xB1):(S)_mm256_permute4x64_epi64((__m256i)x,0x4E);
}
static inline S swapadj(S x,int k){ /* 변수 k와 k+1 교환 */
  S hi=x&VAR[k]&~VAR[k+1],lo=x&~VAR[k]&VAR[k+1],keep=x&~(VAR[k]^VAR[k+1]);
  return keep|flip(flip(hi,k),k+1)|flip(flip(lo,k),k+1);
}
static inline int get(S*x,int i){return ((u64*)x)[i>>6]>>(i&63)&1;}
static S rndset(){return (S){rnd(),rnd(),rnd(),rnd()};}
/* ---------- K1 식 평가: 후위 표기 프로그램 ---------- */
typedef struct{u8 op,a;}I;  /* op 0 변수, 1 and, 2 or, 3 xor, 4 not */
static int prog(I*p,int leaves){int n=0,d=0;for(int i=0;i<leaves;i++){p[n++]=(I){0,rnd()%N};d++;if(rnd()&1)p[n++]=(I){4,0};while(d>1&&(i==leaves-1||rnd()&1)){p[n++]=(I){1+rnd()%3,0};d--;}}return n;}
static void evalA(const I*p,int n,u8*out){for(int w=0;w<W;w++){int st[40],t=0;for(int i=0;i<n;i++)switch(p[i].op){case 0:st[t++]=w>>p[i].a&1;break;case 1:t--;st[t-1]&=st[t];break;case 2:t--;st[t-1]|=st[t];break;case 3:t--;st[t-1]^=st[t];break;default:st[t-1]^=1;}out[w]=st[0];}}
static S evalB(const I*p,int n){S st[40];int t=0;for(int i=0;i<n;i++)switch(p[i].op){case 0:st[t++]=VAR[p[i].a];break;case 1:t--;st[t-1]&=st[t];break;case 2:t--;st[t-1]|=st[t];break;case 3:t--;st[t-1]^=st[t];break;default:st[t-1]=~st[t-1];}return st[0];}
/* ---------- K2 대응: 8! 이름 바꾸기 ---------- */
static int alignA(const u8*X,const u8*Y){int p[N]={0},c[N]={0},cnt=0;for(int i=0;i<N;i++)p[i]=i;
  for(int first=1,i=1;;){ if(first||1){int ok=1;for(int w=0;w<W&&ok;w++){int u=0;for(int k=0;k<N;k++)u|=((w>>k)&1)<<p[k];ok=X[w]==Y[u];}cnt+=ok;first=0;}
    i=1;while(i<N&&c[i]>=i){c[i]=0;i++;}if(i==N)break;int j=i&1?c[i]:0,t=p[j];p[j]=p[i];p[i]=t;c[i]++;}
  return cnt;}
static int SEQ[40320],NS; /* Steinhaus-Johnson-Trotter: 이웃 교환만으로 모든 순열 */
static void sjt(){int p[N],d[N];for(int i=0;i<N;i++)p[i]=i,d[i]=-1;for(;;){int b=-1;for(int i=0;i<N;i++){int j=i+d[i];if(j>=0&&j<N&&p[j]<p[i]&&(b<0||p[i]>p[b]))b=i;}if(b<0)break;int j=b+d[b],v=p[b];SEQ[NS++]=b<j?b:j;int t=p[b];p[b]=p[j];p[j]=t;t=d[b];d[b]=d[j];d[j]=t;for(int i=0;i<N;i++)if(p[i]>v)d[i]=-d[i];}}
static int alignB(S X,S Y){int c=!any(X^Y);for(int i=0;i<NS;i++){Y=swapadj(Y,SEQ[i]);c+=!any(X^Y);}return c;}
/* ---------- K3 미래: 관찰 동치로 묶기 ---------- */
static int refineA(const u8*nx,const u8*q,int*cls){int cnt=0;static int key[1<<17];int seen[2]={-1,-1};for(int i=0;i<W;i++){if(seen[q[i]]<0)seen[q[i]]=cnt++;cls[i]=seen[q[i]];}
  for(int r=0;r<W;r++){int nc[W],k=0;static int used[W];for(int i=0;i<W;i++){int h=cls[i]*W+cls[nx[i]];if(!key[h]){key[h]=++k;used[k-1]=h;}nc[i]=key[h]-1;}for(int i=0;i<k;i++)key[used[i]]=0;if(k==cnt)break;cnt=k;memcpy(cls,nc,sizeof nc);}return cnt;}
#ifdef __AVX512VBMI__
static inline void step(const u8*nx,const u8*v,u8*o){__m512i t0=_mm512_loadu_si512(v),t1=_mm512_loadu_si512(v+64),t2=_mm512_loadu_si512(v+128),t3=_mm512_loadu_si512(v+192);
  for(int i=0;i<W;i+=64){__m512i x=_mm512_loadu_si512(nx+i);__mmask64 h=_mm512_movepi8_mask(x);_mm512_storeu_si512(o+i,_mm512_mask_blend_epi8(h,_mm512_permutex2var_epi8(t0,x,t1),_mm512_permutex2var_epi8(t2,x,t3)));}}
#else
static inline void step(const u8*nx,const u8*v,u8*o){for(int i=0;i<W;i++)o[i]=v[nx[i]];}
#endif
/* 묶음 번호를 이웃 상태 번호와 합쳐 다시 매긴다. 모으기는 벡터, 번호 매기기는 스칼라 */
static int refineB(const u8*nx,const u8*q,u8*cls){int cnt=0;int seen[2]={-1,-1};for(int i=0;i<W;i++){if(seen[q[i]]<0)seen[q[i]]=cnt++;cls[i]=seen[q[i]];}
  static uint16_t key[1<<16];for(int r=0;r<W;r++){u8 g[W],nc[W];uint16_t used[W];int k=0;step(nx,cls,g);for(int i=0;i<W;i++){int h=cls[i]<<8|g[i];if(!key[h]){used[k]=h;key[h]=++k;}nc[i]=key[h]-1;}for(int i=0;i<k;i++)key[used[i]]=0;if(k==cnt)break;cnt=k;memcpy(cls,nc,W);}return cnt;}
/* ---------- K4 보존: 충돌하는 상태 차이의 집합 ---------- */
static S confA(const u8*init,const u8*sum,const int*cls){S d={0};for(int i=0;i<W;i++)if(init[i])for(int j=i+1;j<W;j++)if(init[j]&&sum[i]==sum[j]&&cls[i]!=cls[j])((u64*)&d)[(i^j)>>6]|=1ull<<((i^j)&63);return d;}
static S confB(S init,const S*sum,int ns,const S*cp,int nc){S d={0},a=init,s[8],c[8];memcpy(s,sum,ns*32);memcpy(c,cp,nc*32);int g=0;
  for(int i=1;i<W;i++){int k=__builtin_ctz(i);g^=1<<k;a=flip(a,k);S same=init&a,df={0};for(int j=0;j<ns;j++){s[j]=flip(s[j],k);same&=~(s[j]^sum[j]);}for(int j=0;j<nc;j++){c[j]=flip(c[j],k);df|=c[j]^cp[j];}if(any(same&df))((u64*)&d)[g>>6]|=1ull<<(g&63);}return d;}
/* ---------- K5 최소 추가 변수 ---------- */
static int hitA(S D){int best=99;for(int m=0;m<W;m++){int ok=1;for(int d=1;d<W&&ok;d++)if(get(&D,d)&&!(d&m))ok=0;int c=__builtin_popcount(m);if(ok&&c<best)best=c;}return best;}
static S MISS[W];
static int hitB(S D){int best=99;for(int m=0;m<W;m++)if(!any(D&MISS[m])){int c=__builtin_popcount(m);if(c<best)best=c;}return best;}
static S pack(const u8*b){S r={0};for(int i=0;i<W;i++)((u64*)&r)[i>>6]|=(u64)b[i]<<(i&63);return r;}
#define T 400
static I P[T][200];static int PL[T];static u8 XA[T][W],Q[T][W],NX[T][W],IN[T][W],SM[T][W];static S XB[T],QB[T],INB[T],SMB[T][2];
static volatile long sink;
#define TIME(name,reps,body) {double best=1e30;for(int z=0;z<5;z++){double t=now();for(int rr=0;rr<reps;rr++)for(int i=0;i<cases;i++){body;}t=(now()-t)/((double)reps*cases);if(t<best)best=t;}printf("%s,%.2f\n",name,best);}
int main(int argc,char**argv){
  for(int k=0;k<N;k++)for(int i=0;i<4;i++)((u64*)&VAR[k])[i]=k<6?MK[k]:(i>>(k-6)&1?~0ull:0);
  sjt(); for(int m=0;m<W;m++)for(int d=1;d<W;d++)if(!(d&m))((u64*)&MISS[m])[d>>6]|=1ull<<(d&63);
  long bad=0,chk=0;
  for(int i=0;i<T;i++){PL[i]=prog(P[i],16);evalA(P[i],PL[i],XA[i]);XB[i]=evalB(P[i],PL[i]);for(int w=0;w<W;w++)bad+=get(&XB[i],w)!=XA[i][w];chk+=W;
    /* 전이: 변수마다 짧은 식 또는 유지 */
    u8 b[N][W];for(int k=0;k<N;k++){if(rnd()%3==0)for(int w=0;w<W;w++)b[k][w]=w>>k&1;else{I q[60];int n=prog(q,4);evalA(q,n,b[k]);}}
    for(int w=0;w<W;w++){NX[i][w]=0;for(int k=0;k<N;k++)NX[i][w]|=b[k][w]<<k;}
    I q[60];int n=prog(q,5);evalA(q,n,Q[i]);QB[i]=pack(Q[i]);n=prog(q,3);evalA(q,n,IN[i]);INB[i]=pack(IN[i]);
    u8 s0[W],s1[W];n=prog(q,2);evalA(q,n,s0);n=prog(q,2);evalA(q,n,s1);for(int w=0;w<W;w++)SM[i][w]=s0[w]|s1[w]<<1;SMB[i][0]=pack(s0);SMB[i][1]=pack(s1);}
  static int CA[T][W];static u8 CB[T][W];static S CP[T][8],D[T];static int NC[T];long classes=0;
  for(int i=0;i<T;i++){int a=refineA(NX[i],Q[i],CA[i]),c=refineB(NX[i],Q[i],CB[i]);bad+=a!=c;classes+=a;for(int w=0;w<W;w++)bad+=CA[i][w]!=CB[i][w];chk+=W+1;
    NC[i]=a<=2?1:32-__builtin_clz(a-1);for(int k=0;k<NC[i];k++){u8 t[W];for(int w=0;w<W;w++)t[w]=CA[i][w]>>k&1;CP[i][k]=pack(t);}
    S x=confA(IN[i],SM[i],CA[i]),y=confB(INB[i],SMB[i],2,CP[i],NC[i]);bad+=any(x^y);D[i]=x;bad+=hitA(x)!=hitB(x);chk+=2;}
  for(int i=0;i<24;i++){int j=i%3?i:(i+1)%T;u8 y[W];int pm[N];for(int k=0;k<N;k++)pm[k]=k;for(int k=N-1;k>0;k--){int r=rnd()%(k+1),t=pm[k];pm[k]=pm[r];pm[r]=t;}
    for(int w=0;w<W;w++){int u=0;for(int k=0;k<N;k++)u|=((w>>k)&1)<<pm[k];y[u]=XA[j][w];}bad+=alignA(XA[i],y)!=alignB(XB[i],pack(y));chk++;}
  fprintf(stderr,"대조 %ld건, 불일치 %ld건, 평균 묶음 %.1f, 교환열 %d\n",chk,bad,(double)classes/T,NS);
  if(bad)return 1;
  int cases=T;u8 o[W];int cl[W];u8 cb[W];
  puts("kernel,ns");
  TIME("K1_식평가_A",20,evalA(P[i],PL[i],o);sink+=o[3])
  TIME("K1_식평가_B",2000,S r=evalB(P[i],PL[i]);sink+=((u64*)&r)[0])
  TIME("K3_미래_A",10,sink+=refineA(NX[i],Q[i],cl))
  TIME("K3_미래_B",10,sink+=refineB(NX[i],Q[i],cb))
  TIME("K4_보존_A",2,S r=confA(IN[i],SM[i],CA[i]);sink+=((u64*)&r)[0])
  TIME("K4_보존_B",10,S r=confB(INB[i],SMB[i],2,CP[i],NC[i]);sink+=((u64*)&r)[0])
  TIME("K5_최소변수_A",2,sink+=hitA(D[i]))
  TIME("K5_최소변수_B",100,sink+=hitB(D[i]))
  cases=12;
  TIME("K2_대응_A",1,sink+=alignA(XA[i],XA[i]))
  TIME("K2_대응_B",3,sink+=alignB(XB[i],XB[i]))
}

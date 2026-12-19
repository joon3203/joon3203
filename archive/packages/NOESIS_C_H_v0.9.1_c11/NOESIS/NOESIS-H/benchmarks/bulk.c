/* 변수 수 n을 키우며 세 가지 실행 방식을 측정한다. 식 하나 = 이항 연산 OPS개.
 * 흐름식: 중간 결과를 2^n비트 배열 전체로 만들고 메모리에 저장
 * 블록식: 4KB 블록마다 식 전체를 끝낸다. 변수 열은 상수라 읽을 입력이 없다
 * 모으기: 다음 상태 번호로 값을 읽는다(불규칙 접근)
 * gcc -O3 -march=native -fopenmp bulk.c -o bulk && ./bulk */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <time.h>
#include <omp.h>
typedef uint64_t u64;
#define OPS 16
static const u64 MK[6]={0xAAAAAAAAAAAAAAAAull,0xCCCCCCCCCCCCCCCCull,0xF0F0F0F0F0F0F0F0ull,0xFF00FF00FF00FF00ull,0xFFFF0000FFFF0000ull,0xFFFFFFFF00000000ull};
static double now(){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec*1e9+t.tv_nsec;}
static inline u64 var(int k,u64 w){return k<6?MK[k]:-(w>>(k-6)&1);}
static volatile u64 sink;
#define BEST(x) ({double b=1e30,t0=now();for(int z=0;z<200&&(z<3||now()-t0<3e8);z++){double t_=now();x;t_=now()-t_;if(t_<b)b=t_;}b;})
__attribute__((noinline,optimize("no-tree-vectorize"))) static u64 scalar(int n){u64 a=0,L=1ull<<(n-6);for(u64 w=0;w<L;w++){u64 r=var(0,w);for(int o=0;o<OPS;o++){u64 v=var((o*7+1)%n,w);r=o%3==0?r&v:o%3==1?r|v:r^v;}a|=r;}return a;}
static u64 blockrun(int n,u64 s,u64 e){u64 a=0;static __thread u64 t[512] __attribute__((aligned(64)));for(u64 b=s;b<e;b+=512){int len=e-b<512?e-b:512;for(int i=0;i<len;i++)t[i]=MK[0];
  for(int o=0;o<OPS;o++){int k=(o*7+1)%n;if(k<6){u64 m=MK[k];if(o%3==0)for(int i=0;i<len;i++)t[i]&=m;else if(o%3==1)for(int i=0;i<len;i++)t[i]|=m;else for(int i=0;i<len;i++)t[i]^=m;}
   else{if(o%3==0)for(int i=0;i<len;i++)t[i]&=-((b+i)>>(k-6)&1);else if(o%3==1)for(int i=0;i<len;i++)t[i]|=-((b+i)>>(k-6)&1);else for(int i=0;i<len;i++)t[i]^=-((b+i)>>(k-6)&1);}}
  for(int i=0;i<len;i++)a|=t[i];}return a;}
static u64 stream(int n,u64**V,u64*t){u64 L=1ull<<(n-6),a=0;for(u64 i=0;i<L;i++)t[i]=V[0][i];for(int o=0;o<OPS;o++){u64*v=V[(o*7+1)%n];if(o%3==0)for(u64 i=0;i<L;i++)t[i]&=v[i];else if(o%3==1)for(u64 i=0;i<L;i++)t[i]|=v[i];else for(u64 i=0;i<L;i++)t[i]^=v[i];}for(u64 i=0;i<L;i++)a|=t[i];return a;}
static u64 par(int n,u64 L){u64 a=0;
 #pragma omp parallel for num_threads(2) reduction(|:a)
 for(int c=0;c<2;c++)a|=blockrun(n,L*c/2,L*(c+1)/2);
 return a;}
int main(){puts("n,scalar64,stream_simd,block_simd,block_simd_2core,gather");
 for(int n=8;n<=28;n+=2){u64 L=1ull<<(n-6);double s=BEST(sink+=scalar(n)),b=BEST(sink+=blockrun(n,0,L));
  double p=BEST(sink+=par(n,L));
  u64*V[40],*t=aligned_alloc(64,L*8<64?64:L*8);for(int k=0;k<n;k++){V[k]=aligned_alloc(64,L*8<64?64:L*8);for(u64 i=0;i<L;i++)V[k][i]=var(k,i);}
  double st=BEST(sink+=stream(n,V,t));for(int k=0;k<n;k++)free(V[k]);free(t);
  double g=-1;if(n<=26){u64 M=1ull<<n;uint32_t*x=malloc(M*4);uint8_t*v=malloc(M),*o=malloc(M);u64 r=1234567;for(u64 i=0;i<M;i++){r^=r<<13;r^=r>>7;r^=r<<17;x[i]=r&(M-1);v[i]=r>>40&1;o[i]=0;}
   g=BEST({for(u64 i=0;i<M;i++)o[i]=v[x[i]];sink+=o[M/2];});free(x);free(v);free(o);}
  printf("%d,%.1f,%.1f,%.1f,%.1f,%.1f\n",n,s,st,b,p,g);fflush(stdout);}}

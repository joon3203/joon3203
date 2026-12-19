#include <stdio.h>
#include <assert.h>
// order[j] is the offset of copy j within a contiguous source slice.
static int order[8],used[8];
static void test(int n,int gap,int dir,int j){
 int k=n-gap;
 if(j<k){
  for(int t=0;t<k;t++)if(!used[t]){
   used[t]=1;order[j]=t;test(n,gap,dir,j+1);used[t]=0;
  }
  return;
 }
 int a[8];
 for(int i=0;i<n;i++) a[i]=i;
 int s=dir>0?0:gap;
 printf("%d,%d,%d,",n,gap,dir);
 for(int t=0;t<k;t++){
  int i=s+order[t];
  assert(0<=i+dir*gap && i+dir*gap<n);
  a[i+dir*gap]=a[i];putchar('0'+i);
 }
 putchar(',');for(int i=0;i<n;i++)putchar('0'+a[i]);putchar('\n');
}
int main(void){
 puts("size,gap,direction,read_sequence,origin");
 for(int n=2;n<=8;n++)for(int gap=1;gap<n;gap++)
 for(int dir=-1;dir<=1;dir+=2)test(n,gap,dir,0);
}

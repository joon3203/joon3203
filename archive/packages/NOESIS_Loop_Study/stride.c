#include <stdio.h>
int main(void){
 puts("n,k,s,d,read_step,write_step,origin");
 for(int n=3;n<=12;n++)for(int k=2;k<=n;k++)
 for(int a=-3;a<=3;a++)if(a)for(int b=-3;b<=3;b++)if(b)
 for(int s=0;s<n;s++)if(s+(k-1)*a>=0&&s+(k-1)*a<n)
 for(int d=0;d<n;d++)if(d+(k-1)*b>=0&&d+(k-1)*b<n){
  int x[12]; for(int i=0;i<n;i++)x[i]=i;
  for(int i=0;i<k;i++)x[d+b*i]=x[s+a*i];
  printf("%d,%d,%d,%d,%d,%d,",n,k,s,d,a,b);
  for(int i=0;i<n;i++)putchar("0123456789AB"[x[i]]);
  putchar('\n');
 }
}

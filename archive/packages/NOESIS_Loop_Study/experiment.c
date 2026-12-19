#include <stdio.h>
#include <stdlib.h>
#include <assert.h>
#include <string.h>
enum { MAX = 12 };
/* d = destination start, s = source start, k = number of elements */
static void run(int *a, int d, int s, int k, int rev) {
    if (!rev) {
        for (int i=0; i<k; i++) a[d+i]=a[s+i];
    } else {
        for (int i=k-1; i>=0; i--) a[d+i]=a[s+i];
    }
}
int main(void){
    puts("n,src,dst,length,reverse,origin,errors,binary_cases,binary_hidden");
    for(int n=1;n<=MAX;n++)for(int k=1;k<=n;k++)
    for(int s=0;s+k<=n;s++)for(int d=0;d+k<=n;d++)for(int r=0;r<2;r++){
        int a[MAX],snap[MAX];
        for(int i=0;i<n;i++)a[i]=snap[i]=i;
        run(a,d,s,k,r);
        memmove(snap+d,snap+s,(size_t)k*sizeof(int));
        int err=0;
        for(int i=0;i<n;i++)err+=a[i]!=snap[i];
        int samples=0,hidden=0;
        if(err){
            samples=1<<n;
            for(int m=0;m<samples;m++){
                int b[MAX],ref[MAX];
                for(int i=0;i<n;i++)b[i]=ref[i]=(m>>i)&1;
                run(b,d,s,k,r);
                memmove(ref+d,ref+s,(size_t)k*sizeof(int));
                int same=1;
                for(int i=0;i<n;i++){
                    assert(b[i]==((m>>a[i])&1));
                    if(b[i]!=ref[i])same=0;
                }
                hidden+=same;
            }
        }
        printf("%d,%d,%d,%d,%d,",n,s,d,k,r);
        for(int i=0;i<n;i++)putchar("0123456789AB"[a[i]]);
        printf(",%d,%d,%d\n",err,samples,hidden);
    }
}

#include <stdio.h>
#include <assert.h>
static void copy(int *p, const int *q, int k){
    for(int i=0;i<k;i++)p[i]=q[i];
}
int main(void){
    int tally[2][2]={{0}};
    for(int n=1;n<=12;n++)for(int k=1;k<=n;k++)
    for(int s=0;s+k<=n;s++)for(int d=0;d+k<=n;d++)
    for(int shared=0;shared<=1;shared++){
        int a[12],b[12];
        for(int i=0;i<n;i++){a[i]=i;b[i]=i;}
        int *p=a+d,*q=(shared?a:b)+s;
        int conflict=0;
        for(int i=0;i<k;i++)for(int j=i+1;j<k;j++)
            if(p+i==q+j)conflict=1;
        copy(p,q,k);
        int changed=0;
        for(int i=0;i<k;i++)changed|=(p[i]!=s+i);
        assert(changed==conflict);
        tally[shared][changed]++;
    }
    printf("separate %d %d\nshared %d %d\n",tally[0][0],tally[0][1],tally[1][0],tally[1][1]);
}

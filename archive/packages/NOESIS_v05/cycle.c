// Pure Boolean inputs, no side effects. Test 5-cycle a-d-c-b-e-a.
#include <assert.h>
#include <stdio.h>
#include <stdbool.h>
int main(void) {
  int total=0;
  puts("a,b,c,d,e,result,reads");
  for(int w=0;w<32;w++){
    bool a=w&1,b=w&2,c=w&4,d=w&8,e=w&16;
    bool gold=(a&&d)||(d&&c)||(c&&b)||(b&&e)||(e&&a);
    int reads=0;
    #define LOOK(x) (++reads,(x))
    bool val=LOOK(a) ? (LOOK(d)||LOOK(e)||(LOOK(b)&&LOOK(c)))
                     : (LOOK(b) ? (LOOK(c)||LOOK(e)) : (LOOK(c)&&LOOK(d)));
    assert(val==gold);total+=reads;
    printf("%d,%d,%d,%d,%d,%d,%d\n",a,b,c,d,e,val,reads);
  }
  assert(total==102);
}

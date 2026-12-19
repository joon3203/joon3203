#include <stdio.h>

int main()
{
    char type;
    int Sh, Sm, Eh, Em;
    scanf("%c %d %d %d %d", &type, &Sh, &Sm, &Eh, &Em);
    int d = -Sh*60 - Sm+ Eh*60 + Em;
    int fee = 0, fp;
    if(type == 'S')
        fp = 300;
    if(type == 'M')
        fp = 400;
    if(type == 'L')
        fp = 500;
    if(d > 10 && d <= 180)
    {
        if(d % 10 > 0)
        {
            fee = fp*((d-10+(10-d%10))/10);
        }
        else
        {
            fee = fp*((d-10)/10);
        }

    }
    else if(d > 180)
    {
        if(d % 10 > 0)
        {
            fee = (((d - 180) + (10-d%10))/10) * (fp * 1.1) + 17 * fp;
        }
        else
        {
            fee = ((d - 180)/10) * (fp * 1.1) + 17 * fp;
        }
    }
    else if(d <= 10)
    {
        fee = 0;
    }
    printf("%d", fee);
}
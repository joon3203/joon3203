#include <stdio.h>
#include <ctype.h>

int sumDigits(char str[])
{
    int cn = 0, sum = 0;
    for(int i = 0; i < sizeof(str); i++)
    {
        if(isdigit(str[i]))
        {
            cn *= 10;
            cn += (str[i] - '0');
        }
        else
        {
            sum += cn;
            cn = 0;
        }
    }
    return sum;
}

int main()
{
    char str[1000] = "1234AAA111";
    printf("%d", sumDigits(str));
}
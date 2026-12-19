#include <stdio.h>

int main()
{
    int i = 0;
    int I[1000];

    for(i = 0; I[i] != 0; i++)
    {
        scanf("%d", &I[i]);
        if(I[i] == 0)
        {
            break;
        }
    }


    if(i == 0)
    {
        printf("None");
    }
    
    int sum = 0;
    int max = I[0];
    int min = I[0];
    for(int j = 0; j < i + 1; j++)
    {
        sum += I[j];
        if(I[j] > max)
        {
            max = I[j];
        }
        if(I[j] < min)
        {
            min = I[j];
        }
    }
    float avg = (float)sum / i;
    printf("%.2f, %d, %d",avg, max, min);

}
#include <stdio.h>
#include <string.h>

int main()
{
    int k = 0;
    char str[][100] = {};
    while(strcmp(str[k], "quit") != 1)
    {
        gets(str[k]);
    }
    char *ptoken;
    char *delimiter = " ";
    ptoken = strtok(str, delimiter);
    int max = 0;
    while(ptoken != NULL)
    {
        if(max < strlen(ptoken))
        {
            max = strlen(ptoken);
        }
        ptoken = strtok(NULL, delimiter);
    }
    char str1[][max] = {};
    int i = 0, j = 0;
    ptoken = strtok(str[i][j], delimiter);
    while(ptoken != NULL)
    {
        if(strlen(ptoken)==max)
        {
           strcpy(str[i],ptoken);
        }
        i++;
    }

    for(int j = 0; j < i; j++)
    {
        printf("%s", str[i]);
    }
}
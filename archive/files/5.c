int diff(int set1[], int set2[], int res[])
{
    int k = 0;
    for(int i = 0; i < 5; i++)
    {
        for(int j = 0; j < 5; j++)
        {
            if(set1[i] == set2[j])
            {
                res[k] = set1[i];
                k++;
            }
        }
    }
    for(int j = 0; j < sizeof(res)/sizeof(res[0]); j++)
    {
        for(int k = j+1; k < sizeof(res)/sizeof(res[0]); k++)
        {
            if(res[j] > res[k])
            {
                int temp;
                temp = res[j];
                res[j] = res[k];
                res[k] = temp;
            }
        }
    }
    return res;
}
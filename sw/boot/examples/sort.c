#include <stdio.h>

int main(void)
{
    int a[6];
    puts("Enter 6 integers:");
    for (int i = 0; i < 6; i++)
        if (scanf("%d", &a[i]) != 1) return 1;

    for (int end = 5; end > 0; end--) {
        for (int i = 0; i < end; i++) {
            if (a[i] > a[i+1]) {
                int t = a[i];
                a[i] = a[i+1];
                a[i+1] = t;
            }
        }
        printf("Pass %d |", 6-end);
        for (int i = 0; i < 6; i++)
            printf(" %d", a[i]);
        putchar('\n');
    }
    return 0;
}

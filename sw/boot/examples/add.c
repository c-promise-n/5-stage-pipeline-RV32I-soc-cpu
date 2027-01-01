#include <stdio.h>

int main(void)
{
    int a, b;
    printf("Enter two integers: ");
    if (scanf("%d %d", &a, &b) != 2) {
        puts("Invalid input");
        return 1;
    }
    printf("%d + %d = %d\n", a, b, a + b);
    return 0;
}

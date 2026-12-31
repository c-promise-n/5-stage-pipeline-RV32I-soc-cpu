#include <stdio.h>

static volatile int seed = 7;
static volatile int count;

int main(void)
{
    printf("Hello, RV32I!\n");
    printf("data=%d bss=%d\n", seed, count);
    seed++;
    count++;
    return 7;
}

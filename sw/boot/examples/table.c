#include <stdio.h>

int main(void)
{
    for (int row = 1; row <= 9; row++) {
        for (int col = 1; col <= row; col++)
            printf("%3d", row * col);
        putchar('\n');
    }
    return 0;
}

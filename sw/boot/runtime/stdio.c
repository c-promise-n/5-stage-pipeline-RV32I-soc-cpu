#include <stdio.h>

void init_stdio(void)
{
    /* Make prompts visible before scanf, even without a trailing newline. */
    setvbuf(stdout, NULL, _IONBF, 0);
    setvbuf(stderr, NULL, _IONBF, 0);
}

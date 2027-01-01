#ifndef RV_MINI_STDIO_H
#define RV_MINI_STDIO_H
/* Small integer-only subset for GCC installations without newlib. */
#define EOF (-1)
int putchar(int);
int getchar(void);
int puts(const char *);
int printf(const char *, ...) __attribute__((format(printf,1,2)));
int scanf(const char *, ...) __attribute__((format(scanf,1,2)));
#endif

/*=============================================================================
 * apps/hello.c —— 流水线版本的上板冒烟程序（newlib）
 *
 * 它刻意把"跑 C 才会暴露的问题"全踩一遍：
 *   .data 初值、.bss 清零、软乘除（RV32I 没有 M 扩展）、
 *   字符串常量、栈上数组、递归（压栈深度）、malloc（验证 _sbrk）、
 *   printf 的宽度/补零/指针/字符串。
 *
 * 全对 → CPU + newlib + 桩函数 三层都通了。
 * 退出码 = 排序后数组的校验和，同时写 MMIO_EXIT 供 testbench 判断停机。
 *===========================================================================*/
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "board.h"

/* .data：初值必须真的从镜像里来 */
static volatile int values[] = { 42, -7, 19, 0, 5, 5, -100, 3 };

/* .bss：必须被 crt0 清零 */
static volatile uint32_t bss_probe[4];

/* 递归：把栈压下去，同时测 jal/jalr 和 RA 的保存 */
static int fib(int n)
{
    return n < 2 ? n : fib(n - 1) + fib(n - 2);
}

static void bubble_sort(int *a, int n)
{
    for (int i = 0; i < n - 1; i++)
        for (int j = 0; j < n - 1 - i; j++)
            if (a[j] > a[j + 1]) {
                int t = a[j];
                a[j] = a[j + 1];
                a[j + 1] = t;
            }
}

static uint32_t checksum(const int *a, int n)
{
    uint32_t s = 0;

    for (int i = 0; i < n; i++)
        s = s * 31u + (uint32_t)a[i];
    return s;
}

int main(void)
{
    /* 无缓冲：崩了也能看到已经打出的内容 */
    setvbuf(stdout, NULL, _IONBF, 0);

    printf("=== RV32I pipeline / newlib ===\r\n");
    printf("build %s %s\r\n", __DATE__, __TIME__);

    /* 软乘除：RV32I 没有 M 扩展，走 libgcc 的 __mulsi3 / __divsi3 */
    volatile int m1 = 1234, m2 = 5678;
    printf("mul %d*%d = %d\r\n", m1, m2, m1 * m2);
    printf("div %d/%d = %d, rem %d\r\n", m1, m2, m1 / m2, m1 % m2);
    printf("neg -2147483648/2 = %d\r\n", (int)(-2147483647 - 1) / 2);

    /* .bss 必须全 0 */
    printf("bss %" PRIu32 " %" PRIu32 " %" PRIu32 " %" PRIu32 "\r\n", bss_probe[0], bss_probe[1],
           bss_probe[2], bss_probe[3]);

    /* 栈上数组 + 排序 */
    int a[8];
    const int n = (int)(sizeof(a) / sizeof(a[0]));

    for (int i = 0; i < n; i++)
        a[i] = values[i];

    printf("in  :");
    for (int i = 0; i < n; i++)
        printf(" %d", a[i]);
    printf("\r\n");

    bubble_sort(a, n);

    printf("out :");
    for (int i = 0; i < n; i++)
        printf(" %d", a[i]);
    printf("\r\n");

    /* 递归 */
    printf("fib(12) = %d\r\n", fib(12));

    /* malloc：验证 _sbrk */
    char *p = (char *)malloc(64);
    if (p != NULL) {
        strcpy(p, "heap ok");
        printf("malloc: %s @ %p\r\n", p, (void *)p);
        free(p);
    } else {
        printf("malloc FAILED\r\n");
    }

    /* 格式化：宽度、补零、指针、字符串 */
    uint32_t ck = checksum(a, n);
    printf("ck 0x%08" PRIx32 " %" PRIu32 "\r\n", ck, ck);
    printf("pad [%-6d] [%06u] [%5s]\r\n", 42, 42u, "ab");

#ifdef DEMO_FLOAT
    /* newlib 的 %f 需要链接时加 -u _printf_float（Makefile 的 FLOAT=1） */
    printf("float %.6f %.3f\r\n", 3.1415926, -0.5);
#endif

    printf("=== done, exit %" PRIu32 " ===\r\n", ck);
    return (int)ck;
}

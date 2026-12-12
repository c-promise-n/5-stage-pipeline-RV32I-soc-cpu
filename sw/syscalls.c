/*=============================================================================
 * syscalls.c —— newlib 需要的系统调用桩（"libc stubs"）
 *
 * newlib 内部不知道 UART 在哪、堆在哪、程序怎么结束，它把这些留成固定名字
 * 的空函数。libnosys（--specs=nosys.specs）提供的是"全部返回失败"的版本，
 * 这里给出真正可用的实现，强符号会覆盖 libnosys 的弱实现。
 *
 * 只有五个是"必须真写"的：
 *   _write    printf 的出口
 *   _sbrk     malloc 的来源（newlib 的 stdout 缓冲也可能用到）
 *   _isatty   决定 stdio 的缓冲策略：返回 1 = 行缓冲
 *   _fstat    让 isatty 认得出这是字符设备（S_IFCHR）
 *   _exit     不能返回
 * 其余（_read/_close/_lseek/_kill/_getpid）用默认语义即可。
 *===========================================================================*/
#include <stddef.h>
#include <stdint.h>
#include <sys/types.h>
#include <sys/stat.h>
#include <unistd.h>
#include <errno.h>

#include "board.h"
#include "uart.h"

#ifndef S_IFCHR
#define S_IFCHR 0020000
#endif

/* ---- 堆：link.ld 提供 ---- */
extern char __heap_start;
extern char __heap_end;

static char *brk_ptr = &__heap_start;

void *_sbrk(ptrdiff_t incr)
{
    char *prev = brk_ptr;
    char *next;

    /* 两个要点：
     *   1) 返回"旧的 break"，不是新的
     *   2) 新的 break 必须 8 字节对齐 —— newlib 的 malloc 会在堆里放
     *      long long / double 的元数据，指针不齐时在你的 CPU 上可能触发
     *      非对齐访问异常 */
    if (incr > 0)
        next = (char *)(((uintptr_t)prev + (uintptr_t)incr + 7u) & ~(uintptr_t)7u);
    else
        next = prev + incr;

    if (next > &__heap_end || next < &__heap_start) {
        errno = ENOMEM;
        return (void *)-1;
    }
    brk_ptr = next;
    return prev;
}

/* ---- 输出：printf 最终都落到这里 ---- */
ssize_t _write(int fd, const void *buf, size_t n)
{
    const char *p = (const char *)buf;
    size_t i;

    (void)fd;                       /* 1 = stdout，2 = stderr，都送串口 */
    for (i = 0; i < n; i++)
        uart_putc(p[i]);
    return (ssize_t)n;              /* 必须返回实际写出的字节数 */
}

/* ---- 输入：暂时不支持，返回 EOF ---- */
ssize_t _read(int fd, void *buf, size_t n)
{
    (void)fd;
    (void)buf;
    (void)n;
    return 0;
}

int _fstat(int fd, struct stat *st)
{
    (void)fd;
    st->st_mode = S_IFCHR;          /* 字符设备 → isatty 才会返回 1 */
    return 0;
}

int _isatty(int fd)
{
    (void)fd;
    return 1;                       /* 行缓冲 */
}

int _close(int fd)
{
    (void)fd;
    return -1;
}

off_t _lseek(int fd, off_t offset, int whence)
{
    (void)fd;
    (void)offset;
    (void)whence;
    return 0;
}

__attribute__((noreturn)) void _exit(int status)
{
    /* 写 MMIO_EXIT 通知 testbench / 板子；然后停住，绝不返回 */
    *(volatile uint32_t *)(uintptr_t)MMIO_EXIT = (uint32_t)status;
    for (;;)
        ;
}

int _kill(int pid, int sig)
{
    (void)pid;
    (void)sig;
    errno = EINVAL;
    return -1;
}

int _getpid(void)
{
    return 1;
}

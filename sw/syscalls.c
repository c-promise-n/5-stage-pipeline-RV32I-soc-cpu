/* newlib 的堆、串口 I/O 和退出接口。 */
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

/* 等待首字节，随后只取 FIFO 中已有的数据，避免等待填满 stdio 缓冲。 */
ssize_t _read(int fd, void *buf, size_t n)
{
    uint8_t *p = buf;
    (void)fd;
    if (n == 0)
        return 0;

    p[0] = (uint8_t)uart_getc();
    size_t count = 1;
    while (count < n) {
        int c = uart_try_getc();
        if (c < 0)
            break;
        p[count++] = (uint8_t)c;
    }
    return (ssize_t)count;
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
#ifdef UART_BOOT_APP
    extern void boot_return(int) __attribute__((noreturn));
    boot_return(status);
#else
    uart_flush();
    *(volatile uint32_t *)(uintptr_t)MMIO_EXIT = (uint32_t)status;
    for (;;)
        ;
#endif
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

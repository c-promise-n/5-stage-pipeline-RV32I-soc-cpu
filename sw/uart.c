/*=============================================================================
 * uart.c —— 轮询式 MMIO 串口
 *
 * 关键点：写之前必须等 busy 位。
 * 100 MHz / 115200 ≈ 8680 个时钟一个字节，CPU 连写三个字节时，
 * 没有反压的 UART 只能吃下第一个 —— 现象是 "printf 只打出每行第一个字符"。
 *===========================================================================*/
#include <stdint.h>

#include "board.h"
#include "uart.h"

#define REG32(addr) (*(volatile uint32_t *)(uintptr_t)(addr))

void uart_putc(char c)
{
    while (REG32(UART_TX) & 1u) {
        /* 等 TX 空闲（bit0 = busy） */
    }
    REG32(UART_TX) = (uint32_t)(uint8_t)c;
}

void uart_puts(const char *s)
{
    while (*s != '\0')
        uart_putc(*s++);
}

/* 调试必备：打 PC、校验和、错误码 */
void uart_puthex(uint32_t v)
{
    static const char dig[] = "0123456789abcdef";

    uart_puts("0x");
    for (int i = 28; i >= 0; i -= 4)
        uart_putc(dig[(v >> i) & 0xfu]);
}

int uart_try_getc(void)
{
    uint32_t r = REG32(UART_RX);

    if ((r & 1u) == 0)
        return -1;
    return (int)((r >> 8) & 0xffu);
}

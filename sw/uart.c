#include "board.h"
#include "uart.h"

#define REG8(addr) (*(volatile uint8_t *)(uintptr_t)(addr))

void uart_flush(void)
{
    while (REG8(UART_STATUS) & UART_TX_BUSY)
        ;
}

void uart_putc(char c)
{
    uart_flush();
    REG8(UART_TX) = (uint8_t)c;
}

void uart_puts(const char *s)
{
    while (*s != '\0')
        uart_putc(*s++);
}

void uart_puthex(uint32_t v)
{
    static const char dig[] = "0123456789abcdef";

    uart_puts("0x");
    for (int i = 28; i >= 0; i -= 4)
        uart_putc(dig[(v >> i) & 0xfu]);
}

int uart_try_getc(void)
{
    if (REG8(UART_STATUS) & UART_RX_EMPTY)
        return -1;
    return REG8(UART_RX);
}

int uart_getc(void)
{
    int c;
    do {
        c = uart_try_getc();
    } while (c < 0);
    return c;
}

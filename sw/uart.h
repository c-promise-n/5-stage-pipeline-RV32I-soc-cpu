#ifndef SW_UART_H
#define SW_UART_H

#include <stdint.h>

void uart_flush(void);
void uart_putc(char c);
void uart_puts(const char *s);
void uart_puthex(uint32_t v);

/* 字节范围 0..255，包括 NUL 和 0xff。 */
int uart_try_getc(void); /* FIFO 空时返回 -1 */
int uart_getc(void);     /* 等待一个字节 */

#endif

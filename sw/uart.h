/*=============================================================================
 * uart.h —— MMIO 串口（见 board.h 的地址说明）
 *===========================================================================*/
#ifndef SW_UART_H
#define SW_UART_H

#include <stdint.h>

void uart_putc(char c);
void uart_puts(const char *s);
void uart_puthex(uint32_t v);

/* 非阻塞读一个字节；没有数据时返回 -1。
 * 注意：当前 RTL 尚未实现 UART RX，本函数暂时恒返回 -1。 */
int  uart_try_getc(void);

#endif /* SW_UART_H */

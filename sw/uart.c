/*=============================================================================
 * uart.c —— 轮询式 MMIO 串口
 *
 * 与当前 RTL 的约定（rtl/soc/uart_reg.v）：
 *   1) TX 写必须是 8 位 store（C 里用 volatile uint8_t 写，编译成 SB，
 *      wstrb=4'b0001）；32 位 SW（wstrb=1111）会被 uart_reg 的
 *      `strb == 4'b0001` 条件拒绝。
 *   2) 发送忙时读 UART_TX 的 bit0 = tx_busy；写前先轮询该位。
 *   3) 当前硬件没有 UART RX，uart_try_getc 暂不可用。
 * 当前 uart_top 默认波特率为 115200（100 MHz / 115200 ≈ 868 个周期/位）。
 *===========================================================================*/
#include <stdint.h>

#include "board.h"
#include "uart.h"

#define REG32(addr) (*(volatile uint32_t *)(uintptr_t)(addr))
#define REG8(addr)  (*(volatile uint8_t  *)(uintptr_t)(addr))

void uart_putc(char c)
{
    while (REG32(UART_TX) & 1u) {
        /* 等 TX 空闲（bit0 = busy） */
    }
    /* 必须是 8 位 store（SB），不能用 32 位 SW：硬件只接受 wstrb=0001 */
    REG8(UART_TX) = (uint8_t)c;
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
    /* 当前 RTL 没有实现 UART RX（uart_reg 的 0x80000004 只是 tx_busy），
     * 因此暂时没有输入可读。等硬件加入 uart_rx 后再按约定实现。 */
    return -1;
}

#ifndef SW_BOARD_H
#define SW_BOARD_H

/* rtl/core/bus.v、defines.vh 和 sw/link.ld */
#define RAM_BASE            0x00000000u
#define RAM_SIZE            (32u * 1024u)
#define F_CPU               100000000u
#define MMIO_BASE           0x80000000u
#define MMIO_EXIT           0x80002010

/* rtl/soc/uart_reg.v 对三个寄存器都要求 strb = 0001。 */
#define UART_TX             (MMIO_BASE + 0u)  /* SB */
#define UART_RX             (MMIO_BASE + 4u)  /* LBU，读出并弹出 FIFO 队首 */
#define UART_STATUS         (MMIO_BASE + 8u)  /* LBU */
#define UART_TX_BUSY        (1u << 0)
#define UART_RX_EMPTY       (1u << 1)
#define UART_RX_FULL        (1u << 2)
#define UART_BAUD           115200u

#endif

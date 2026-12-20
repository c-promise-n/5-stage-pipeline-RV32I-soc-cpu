#ifndef SW_BOARD_H
#define SW_BOARD_H

/*=============================================================================
 * board.h —— 板级地址映射（软件侧的唯一事实来源）
 *
 * 这里的每个地址都必须和 rtl/core/bus.v 的译码、sw/link.ld 的 RAM 区间
 * 保持一致。三处任何一处改了，另外两处必须同步。
 *
 * 系统约定（流水线版本）
 *   RAM    0x0000_0000  32 KB   统一地址空间：代码 + 只读数据 + 数据 + 栈 + 堆
 *   MMIO   0x8000_0000  64 KB   外设窗口
 *
 * 复位后 PC = 0x0000_0000，即 .text 的第一个字节（link.ld 保证 _start 在最前）。
 *===========================================================================*/

#define RAM_BASE            0x00000000u
#define RAM_SIZE            (32u * 1024u)

#define MMIO_BASE           0x80000000u

/* UART（当前 RTL：rtl/soc/uart_reg.v + uart_tx.v，只有发送）
 *   UART_TX (0x80000000)
 *     - 写：必须用 8 位 store（SB，wstrb=4'b0001）写低 8 位；
 *           硬件只接受 wstrb==0001，32 位 SW（wstrb=1111）会被丢弃。
 *     - 读：返回 {31'b0, tx_busy}，bit0 = 发送忙。
 *   0x80000004 在 bus.v 中被译码为 UART 的第二个字地址，但当前 uart_reg
 *   没有 RX 功能（读回仍然是 tx_busy）。UART RX 需要 RTL 增加 uart_rx 后再使用。
 *   当前 uart_top 默认波特率为 115200（PC 串口工具需设 115200 8N1）。 */
#define UART_TX             0x80000000u
#define UART_BAUD           115200u

/* 退出/停机：写任意值（包括 0）都会置 exit_valid，并把写入值锁存到 exit_code。
 * 软件在 crt0/_exit 中用 32 位 SW 写退出码；硬件 exit_reg 支持任意 wstrb。 */
#define MMIO_EXIT           0x80002010u

/* 以下外设在当前 RTL 中尚未实现（bus.v 只译码 RAM/UART/EXIT）：
 *   timer  0x80001000（mtime/mtimecmp）
 *   GPIO   0x80002000（SW/SEG7/LED）
 * 需要它们时先由硬件补齐译码和模块，再在软件中添加对应常量。 */

/* 时钟频率（只用于软件延时，不影响 UART 波特率——那是 RTL 的事） */
#define F_CPU               100000000u

#endif /* SW_BOARD_H */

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

/* UART：与 bus.v 注释一致
 *   写：低 8 位 = 要发送的字节
 *   读：bit0 = TX 忙；RX 寄存器 bit0 = 有数据，bit15:8 = 数据 */
#define UART_TX             0x80000000u
#define UART_RX             0x80000004u

/* 定时器 */
#define MMIO_MTIME          0x80001000u
#define MMIO_MTIMECMP       0x80001004u

/* 板载外设 */
#define MMIO_SW             0x80002000u
#define MMIO_SEG7           0x80002004u
#define MMIO_LED            0x80002008u

/* 退出/停机：写非零值表示程序结束，值为退出码。
 * testbench 监视这个写操作即可判断"跑完了"；板上可接到 LED。
 * 如果 RTL 暂时没译码这个地址，把 rtl 里改成和 0x80002008（LED）同一个
 * 寄存器即可，软件不用动。 */
#define MMIO_EXIT           0x80002010u

/* 时钟频率（只用于软件延时，不影响 UART 波特率——那是 RTL 的事） */
#define F_CPU               100000000u

#endif /* SW_BOARD_H */

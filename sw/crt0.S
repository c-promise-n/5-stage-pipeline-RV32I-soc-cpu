#include "board.h"

    .section .text.start, "ax", @progbits
    .globl  _start
    .type   _start, @function
_start:
    /* gp 生效前禁止链接器把 la 松弛成 gp 相对寻址。 */
    .option push
    .option norelax
    la      sp, _stack_top
    la      gp, __global_pointer$
    .option pop

    /* 按键复位不会重新配置 BRAM，每次都从只读副本恢复 .data。 */
    la      t0, __data_start
    la      t1, __data_end
    la      t2, __data_load
1:  bgeu    t0, t1, 2f
    lw      t3, 0(t2)
    sw      t3, 0(t0)
    addi    t0, t0, 4
    addi    t2, t2, 4
    j       1b

2:  la      t0, __bss_start
    la      t1, __bss_end
3:  bgeu    t0, t1, 4f
    sw      zero, 0(t0)
    addi    t0, t0, 4
    j       3b

4:  call    main
#ifdef USE_NEWLIB
    /* newlib exit 刷新 stdio 后进入 syscalls.c 的 _exit。 */
    call    exit
#else
    mv      s0, a0
    call    uart_flush
    li      t0, MMIO_EXIT
    sw      s0, 0(t0)
#endif
5:  j       5b

    .size   _start, . - _start
    .section .note.GNU-stack, "", @progbits

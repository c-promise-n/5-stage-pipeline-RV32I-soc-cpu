    .section .text.start,"ax",@progbits
    .globl _start
_start:
    .option push
    .option norelax
    la sp, _stack_top
    la gp, __global_pointer$
    .option pop
    la t0, __bss_start
    la t1, __bss_end
1:  bgeu t0, t1, 2f
    sw zero, 0(t0)
    addi t0, t0, 4
    j 1b
2:
#ifdef USE_NEWLIB
    call init_stdio
#endif
    li a0, 0
    li a1, 0
    call main
#ifdef USE_NEWLIB
    call exit
#endif
    .globl boot_return
boot_return:
    mv s0, a0
    call uart_flush
    mv a0, s0
    jalr zero, 4(zero)

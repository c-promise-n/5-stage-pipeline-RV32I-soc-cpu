/*=============================================================================
 * crt0.S —— 新 lib（newlib）运行的入口
 *
 * 顺序（不能乱）：
 *   1. sp = _stack_top，按 ABI 16 字节对齐
 *   2. gp = __global_pointer$（norelax，避免自举死锁）
 *   3. 清 .bss（C 标准要求未初始化全局变量为 0；newlib 也依赖它）
 *   4. call main
 *   5. 退出码写 MMIO_EXIT，然后停住
 *
 * 关于 __libc_init_array：
 *   newlib 的它依赖 _init 和 __init_array_start 等符号，那些通常由 crti.o
 *   和默认链接脚本提供。本工程用 -nostartfiles + 自定义 link.ld，没有它们，
 *   所以这里**不调用**。printf/malloc 都不需要它；只有 C++ 静态构造、
 *   __attribute__((constructor)) 才需要。真要用时见 sw/README.md。
 *===========================================================================*/
    .section .text.start, "ax", @progbits
    .globl  _start
    .type   _start, @function
_start:
    /* ---- 1. 栈 ---- */
    la      sp, _stack_top
    andi    sp, sp, -16

    /* ---- 2. gp ----
     * 必须包 norelax：否则 la 会被松弛成 addi gp, gp, off，
     * 而此刻 gp 还是 0 —— 全局变量访问全部落到 0+偏移上。 */
    .option push
    .option norelax
    la      gp, __global_pointer$
    .option pop

    /* ---- 3. 清 .bss ---- */
    la      t0, __bss_start
    la      t1, __bss_end
1:  bgeu    t0, t1, 2f
    sw      zero, 0(t0)
    addi    t0, t0, 4
    j       1b
2:
    /* ---- 4. 进 C ---- */
    call    main

    /* ---- 5. 停机 ----
     * 退出码写 MMIO_EXIT：testbench 据此判断程序结束，板上可接 LED。 */
    li      t0, 0x80002010
    sw      a0, 0(t0)
3:  j       3b

    .size   _start, . - _start
    .section .note.GNU-stack, "", @progbits

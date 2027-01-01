    .section .text.start,"ax",@progbits
    .globl _start
    .option norelax
_start:
    j cold
    j returned                   /* fixed return vector at address 4 */
cold:
    li a1, 0
    j init
returned:
    li a1, 1                     /* a0 still contains the exit code */
init:
    li sp, 4096
    la gp, __global_pointer$
    call monitor
    j cold

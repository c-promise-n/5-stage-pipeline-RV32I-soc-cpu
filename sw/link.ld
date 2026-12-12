/*=============================================================================
 * link.ld —— 流水线版本（统一地址空间）
 *
 * 布局：
 *   0x0000_0000  .text  + .rodata     ← 复位 PC 指向这里
 *                .data
 *                .bss (NOLOAD，镜像里没有，crt0 清零)
 *                heap  (newlib malloc 从 __heap_start 往上)
 *   0x0000_7000  __heap_end
 *   0x0000_7000..0x0000_8000  栈（4 KB，向下生长）
 *   0x0000_8000  _stack_top
 *
 * 与 RTL 的对应关系：RAM 的第 N 个字 <=> 地址 4N，深度必须 >= 8192 字。
 * 如果 RTL 仍是哈佛结构（IMEM 与 DMEM 分开），见 sw/README.md 的"哈佛结构"一节。
 *===========================================================================*/
OUTPUT_ARCH("riscv")
ENTRY(_start)

MEMORY
{
    RAM (rwx) : ORIGIN = 0x00000000, LENGTH = 32K
}

SECTIONS
{
    /* _start 必须位于镜像第一个字，与复位 PC 对应 */
    .text : ALIGN(4)
    {
        KEEP(*(.text.start))
        *(.text .text.*)
    } > RAM

    .rodata : ALIGN(4)
    {
        *(.rodata .rodata.*)
        *(.srodata .srodata.*)
    } > RAM

    /* 构造/析构表：本工程不调用 __libc_init_array，这里只是给它们一个明确位置，
       避免 ld 把它们丢到孤儿段。真要用构造函数见 README 第 7 节。 */
    .init_array : ALIGN(4)
    {
        __init_array_start = .;
        KEEP(*(.init_array .init_array.*))
        __init_array_end = .;
    } > RAM

    .fini_array : ALIGN(4)
    {
        __fini_array_start = .;
        KEEP(*(.fini_array .fini_array.*))
        __fini_array_end = .;
    } > RAM

    .data : ALIGN(4)
    {
        *(.data .data.*)
        *(.sdata .sdata.*)
    } > RAM

    /* NOLOAD：不占镜像空间，由 crt0 清零 */
    .bss (NOLOAD) : ALIGN(4)
    {
        __bss_start = .;
        *(.sbss .sbss.*)
        *(.bss .bss.*)
        *(COMMON)
        . = ALIGN(4);
        __bss_end = .;
    } > RAM

    /* gp 必须落在 small-data 的 ±2KB 内。本工程用 -msmall-data-limit=0，
       gp 只是保险；但 crt0 仍会初始化它，避免以后改选项时踩坑。 */
    . = ALIGN(16);
    __global_pointer$ = . + 0x800;

    . = ALIGN(8);                 /* newlib 的 malloc 要求堆 8 字节对齐 */
    __heap_start = .;

    _stack_top = ORIGIN(RAM) + LENGTH(RAM);
    __heap_end = _stack_top - 0x1000;    /* 预留 4 KB 栈 */

    ASSERT(__heap_start + 0x800 <= __heap_end,
           "RAM 不够：代码+数据已经吃掉堆和栈（32KB 里至少留 2KB 堆 + 4KB 栈）")

    /DISCARD/ : { *(.comment) *(.eh_frame) }
}

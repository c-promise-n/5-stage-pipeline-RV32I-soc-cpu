OUTPUT_ARCH("riscv")
ENTRY(_start)

MEMORY
{
    RAM (rwx) : ORIGIN = 0x00000000, LENGTH = 32K
}

SECTIONS
{
    .text : ALIGN(4)
    {
        KEEP(*(.text.start))
        *(.text .text.*)
    } > RAM
    ASSERT(_start == ORIGIN(RAM), "Reset PC must point to _start")

    .rodata : ALIGN(4)
    {
        *(.rodata .rodata.*)
        *(.srodata .srodata.*)
    } > RAM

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

    /* 在可写 .data 之后保留等长的初值副本。objcopy 按 LMA 导出。 */
    .data ALIGN(8) : AT(ADDR(.data) + SIZEOF(.data))
    {
        __data_start = .;
        *(.data .data.*)
        *(.sdata .sdata.*)
        . = ALIGN(4);
        __data_end = .;
    } > RAM
    __data_load = LOADADDR(.data);

    .bss (LOADADDR(.data) + SIZEOF(.data)) (NOLOAD) :
    {
        . = ALIGN(4);
        __bss_start = .;
        *(.sbss .sbss.*)
        *(.bss .bss.*)
        *(COMMON)
        . = ALIGN(4);
        __bss_end = .;
    } > RAM

    __global_pointer$ = __data_start + 0x800;
    __heap_start = ALIGN(16);
    _stack_top = ORIGIN(RAM) + LENGTH(RAM);
    __heap_end = _stack_top - 0x1000;
    ASSERT(__heap_start + 0x800 <= __heap_end, "RAM needs 2 KiB heap + 4 KiB stack")

    /DISCARD/ : { *(.comment) *(.eh_frame) }
}

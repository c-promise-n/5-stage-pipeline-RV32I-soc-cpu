OUTPUT_ARCH("riscv")
ENTRY(_start)
MEMORY { APP (rwx) : ORIGIN = 0x1000, LENGTH = 0x6000 }
SECTIONS {
  .text : { KEEP(*(.text.start)) *(.text .text.*) } > APP
  .rodata : { *(.rodata .rodata.* .srodata .srodata.*) } > APP
  /* Every run transfers a fresh image. VMA and LMA are identical. */
  .data : ALIGN(8) {
    __global_pointer$ = . + 0x800;
    *(.data .data.* .sdata .sdata.*)
  } > APP
  .bss (NOLOAD) : ALIGN(8) {
    __bss_start = .;
    *(.sbss .sbss.* .bss .bss.* COMMON)
    . = ALIGN(16);
    __bss_end = .;
  } > APP
  __heap_start = ALIGN(16);
  __heap_end = 0x7000;
  _stack_top = 0x8000;
  ASSERT(_start == 0x1000, "Wrong entry")
  ASSERT(__heap_start + 2048 <= __heap_end, "Application too large: reserve at least 2 KiB for heap")
  /DISCARD/ : { *(.eh_frame .comment) }
}

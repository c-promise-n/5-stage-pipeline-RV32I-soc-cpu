OUTPUT_ARCH("riscv")
ENTRY(_start)
MEMORY { BOOT (rwx) : ORIGIN = 0, LENGTH = 4096 }
SECTIONS {
  .text : { KEEP(*(.text.start)) *(.text .text.*) } > BOOT
  .rodata : { *(.rodata .rodata.* .srodata .srodata.*) } > BOOT
  .data : { *(.data .data.* .sdata .sdata.*) } > BOOT
  .bss (NOLOAD) : { *(.bss .bss.* .sbss .sbss.* COMMON) } > BOOT
  __global_pointer$ = 0x800;
  ASSERT(_start == 0, "Wrong reset vector")
  ASSERT(. <= 3072, "Loader exceeds 3 KiB + 1 KiB stack")
  ASSERT(SIZEOF(.data) == 0, "Boot code must not depend on initialized writable data")
  /DISCARD/ : { *(.eh_frame .comment) }
}

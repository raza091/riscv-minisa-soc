OUTPUT_ARCH(riscv)
ENTRY(_start)
MEMORY { IMEM (rx) : ORIGIN = 0x00000000, LENGTH = 4K }
SECTIONS {
  .text : { *(.text.init) *(.text*) *(.rodata*) } > IMEM
}

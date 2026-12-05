.section .text.init
.globl _start
_start:
    li   sp, 0x00000800      # top of 2KB DMEM RAM
    call main
1:  j    1b                  # halt

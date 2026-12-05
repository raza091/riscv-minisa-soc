#!/usr/bin/env bash
# Build the bare-metal firmware and emit imem.hex for the SoC instruction memory.
# Requires a RISC-V bare-metal toolchain (riscv64-unknown-elf-gcc).
set -e
cd "$(dirname "$0")"
riscv64-unknown-elf-gcc -march=rv32i -mabi=ilp32 -nostdlib -nostartfiles \
  -ffreestanding -O2 -Wl,--no-warn-rwx-segments -T link.ld crt0.S main.c -o firmware.elf
riscv64-unknown-elf-objcopy -O binary firmware.elf firmware.bin
python3 - <<'PY'
b=open('firmware.bin','rb').read()
w=[b[i:i+4].ljust(4,b'\x00') for i in range(0,len(b),4)]
open('imem.hex','w').write('\n'.join('%08x'%int.from_bytes(x,'little') for x in w)+'\n')
print('imem.hex words:', len(w))
PY

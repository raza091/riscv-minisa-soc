#!/usr/bin/env bash
# Standalone DMA verification (no CPU needed):
#   tb_dma        - engine: block copy, fixed-dst stream, fixed-src stream
#   tb_dma_integ  - DMA moves data from the real SKY130 DMEM into the real
#                   MiniSA MMIO; result is checked against the direct-fed golden
set -e
cd "$(dirname "$0")/.."
RTLP="rtl/peripherals/dma.v"
MINISA="rtl/minisa/mac_add.v rtl/minisa/pe.v rtl/minisa/systolic_array_4x4.v \
 rtl/minisa/sa_controller.v rtl/minisa/sa_top.v rtl/minisa/sa_mmio.v"
MEM="tb/sky130_defines.v rtl/mem/sky130_sram_models.v rtl/mem/dmem.v"

echo "== DMA engine =="
iverilog -g2012 -s tb_dma -o /tmp/sim_dma tb/tb_dma.v $RTLP && vvp /tmp/sim_dma

echo; echo "== DMA -> MiniSA integration (vs golden) =="
iverilog -g2012 -s tb_dma_integ -o /tmp/sim_dma_integ \
  tb/tb_dma_integ.v $MEM $RTLP $MINISA && vvp /tmp/sim_dma_integ

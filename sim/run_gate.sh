#!/usr/bin/env bash
# Post-synthesis gate-level sim of the mapped netlist against sky130 cell models.
# Set SKY130_LIBS_REF to your sky130A libs.ref, and NETLIST to your synth output.
set -e
cd "$(dirname "$0")/.."
: "${SKY130_LIBS_REF:?set SKY130_LIBS_REF to <...>/sky130A/libs.ref}"
: "${NETLIST:=syn/outputs/riscv_minisa_soc_final.v}"
cp fw/imem.hex .
xrun -sv -timescale 1ns/1ps \
  tb/sky130_defines.v \
  $SKY130_LIBS_REF/sky130_fd_sc_hd/verilog/primitives.v \
  $SKY130_LIBS_REF/sky130_fd_sc_hd/verilog/sky130_fd_sc_hd.v \
  rtl/mem/sky130_sram_models.v \
  "$NETLIST" \
  tb/tb_soc_gate.v \
  -top tb_soc -access +rwc -l sim_gate.log

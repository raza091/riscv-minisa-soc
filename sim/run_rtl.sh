#!/usr/bin/env bash
# RTL simulation of the full SoC (CPU + MiniSA + peripherals).
# Works with Icarus Verilog (iverilog) or Cadence xrun.
set -e
cd "$(dirname "$0")/.."
RTL="rtl/core/riscv_pkg.sv rtl/core/alu.sv rtl/core/imm_gen.sv rtl/core/decoder.sv \
 rtl/core/control.sv rtl/core/regfile.sv rtl/core/forwarding_unit.sv rtl/core/hazard_unit.sv \
 rtl/core/if_stage.sv rtl/core/id_stage.sv rtl/core/ex_stage.sv rtl/core/pipeline_reg_if_id.sv \
 rtl/core/riscv_2s_top.sv \
 rtl/minisa/mac_add.v rtl/minisa/pe.v rtl/minisa/systolic_array_4x4.v rtl/minisa/sa_controller.v \
 rtl/minisa/sa_top.v rtl/minisa/sa_mmio.v \
 rtl/peripherals/uart_tx.v rtl/peripherals/uart_cfg.v rtl/peripherals/spi_mmio.v rtl/peripherals/i2c_mmio.v \
 rtl/peripherals/eth_tx.v rtl/peripherals/eth_mmio.v rtl/peripherals/dma.v \
 rtl/mem/sky130_sram_models.v rtl/mem/imem.v rtl/mem/dmem.v \
 rtl/riscv_minisa_soc.sv tb/tb_soc.v"
cp fw/imem.hex .
if command -v iverilog >/dev/null; then
  iverilog -g2012 -s tb_soc -o /tmp/soc_rtl $RTL && vvp /tmp/soc_rtl
else
  xrun -sv -timescale 1ns/1ps $RTL -top tb_soc -access +rwc -l sim_rtl.log
fi

# Innovus block-level P&R

Place-and-route of `riscv_minisa_soc` as a **block** (no I/O pad ring — top
ports become pins on the die edge). Pads would only be needed for a bonded,
pad-framed tapeout; a block GDS is the standard RTL-to-GDS deliverable.

The two SKY130 SRAM macros (`u_imem/u_macro`, `u_dmem/u_macro`) are placed as
hard macros in the floorplan — that, plus CTS and routing over them, is the main
work here; the external Ethernet PHY and `eth_tx_clk_i` are off-chip (a second
asynchronous input clock, already grouped in the SDC).

## Layout
```
innovus/
  run_innovus.bash         launcher (checks env + inputs, calls Innovus)
  run.tcl                  master flow: sources user_variables, then stages
  scripts/
    user_variables.tcl     design/paths/corner/clock (PDK via $SKY130_LIBS_REF)
    mmmc.view              single SS-setup corner (add FF + cap table for signoff)
    01_import.tcl          read LEF + netlist + MMMC, init_design
    # 02_floorplan .. 07_signoff added step by step
  inputs/
    netlist/riscv_minisa_soc.v   <- copy the Genus gate netlist here (not committed)
    sdc/riscv_minisa_soc.sdc     <- copy the synthesis SDC here (not committed)
  outputs/                 run artifacts (gitignored)
```

## Inputs to copy on the VM (generated / PDK — kept out of git)
- Netlist: `genus/ver14/outputs/riscv_minisa_soc_final.v`  ->  `innovus/inputs/netlist/riscv_minisa_soc.v`
- SDC:     `genus/inputs/sdc/riscv_minisa_soc.sdc`          ->  `innovus/inputs/sdc/riscv_minisa_soc.sdc`

## Run
```bash
export SKY130_LIBS_REF=/your/path/to/sky130A/libs.ref   # same as Genus
export CLK_NS=11                                         # 91 MHz, matches synthesis
VERSION_DIR=run1 ./run_innovus.bash
```
Currently stops after **import** (reads LEF/netlist/libs/SDC, builds the design).
Floorplan, power, place, CTS, route and signoff are added one stage at a time.

No PDK files, netlists, or logs are committed — the flow reads the PDK from
`$SKY130_LIBS_REF` at runtime; SKY130 is referenced by name only.

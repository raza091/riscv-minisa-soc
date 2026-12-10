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
    user_variables.tcl     design/paths/corners/clock, cell lists, dont_use, knobs
    mmmc.view              SLOW (SS, setup) + FAST (FF, hold) corners
    01_import.tcl          process node, SI-aware, read design, set_dont_use
    02_floorplan.tcl       die from utilization, connectivity-driven macro placement, taps, pins
    03_powerplan.tcl       core ring (met4/met5), met4 stripes, follow-pins + macro PG
    04_place.tcl           timing-driven std-cell placement + pre-CTS opt, congestion
    05_prects_route.tcl    early global route + pre-CTS RC extraction + timing
    06_cts.tcl             CCOpt: clk buf/inv cell lists + 2W/2S NDR, post-CTS opt
    07_route.tcl           timing + SI driven detailed route, antenna fix + diode insertion
    08_postroute_opt.tcl   post-route RC extract + setup/hold optimization
    09_fillers.tcl         filler cells + metal fill (density)
    10_signoff.tcl         signoff STA (setup+hold) + DRC + netlist/SPEF/SDF/GDS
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
VERSION_DIR=run1 ./run_innovus.bash   # launches innovus -stylus (Common UI)
```

Metrics are on (`enable_metrics -on`); every stage does `create_snapshot` plus
`write_db` into `run<N>/dbs/`, so you can reopen any step (`read_db
run1/dbs/04_place.db`). Reports land in `run<N>/reports/` (congestion, pre-CTS
RC/timing, clock tree, DRC/antenna, signoff setup+hold, power, area).

Bring the flow up **one stage at a time**: comment out the later `source` lines
in `run.tcl`, run, check the reports, then enable the next. Optional: set
`STREAM_MAP` to the sky130 strmout layer map for PDK-correct GDS layers.

No PDK files, netlists, DBs, or logs are committed — the flow reads the PDK from
`$SKY130_LIBS_REF` at runtime; SKY130 is referenced by name only.

#!/usr/bin/env bash
# Launch Innovus block-level P&R.
#   export SKY130_LIBS_REF=.../sky130A/libs.ref   (PDK path; not committed)
#   export CLK_NS=11                               (match synthesis, 91 MHz)
#   VERSION_DIR=run1 ./run_innovus.bash
set -e
cd "$(dirname "$(readlink -f "$0")")"
: "${SKY130_LIBS_REF:?set SKY130_LIBS_REF to <...>/sky130A/libs.ref}"
export CLK_NS="${CLK_NS:-11}"
export VERSION_DIR="${VERSION_DIR:-run1}"
[ -f inputs/netlist/riscv_minisa_soc.v ] || { echo "ERROR: copy the Genus netlist to inputs/netlist/riscv_minisa_soc.v"; exit 1; }
[ -f inputs/sdc/riscv_minisa_soc.sdc   ] || { echo "ERROR: copy the SDC to inputs/sdc/riscv_minisa_soc.sdc"; exit 1; }
# -stylus: Stylus Common UI (set_db / init_design / place_opt_design / ...).
# Innovus defaults to the legacy UI, where these commands do not exist.
innovus -stylus -files run.tcl -log "$VERSION_DIR/logs/innovus.log"

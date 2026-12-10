#-----------------------------------------------------------------------------
# 01_import.tcl -- process node, SI-aware setup, read design, dont_use.
#-----------------------------------------------------------------------------
set_db design_process_node 130           ;# sky130 = 130 nm

# SI-aware delay calculation on from the start (timing + SI driven flow)
set_db delaycal_enable_si true
set_db timing_analysis_type ocv

# ---- read LEF + netlist + MMMC, build design ----
set_db init_lef_files    $LEF_FILES
set_db init_mmmc_file    "$LOCAL_DIR/scripts/mmmc.view"
set_db init_verilog      $NETLIST
set_db init_top_cell     $DESIGN
set_db init_power_nets   $PWR_NET
set_db init_ground_nets  $GND_NET
init_design

# ---- dont_use: weakest buffers/inverters + scan/low-power/delay cells ----
foreach c $DONT_USE_CELLS {
    if { [get_db base_cells $c] ne "" } { set_dont_use $c true }
}
foreach p $DONT_USE_PATTERNS {
    foreach bc [get_db base_cells $p] { set_dont_use [get_db $bc .name] true }
}
report_dont_use > $REPORTS_DIR/01_dont_use.rpt

# ---- global PG connections (sky130 pins) ----
connect_global_net $PWR_NET -type pg_pin -pin_base_name VPWR -all
connect_global_net $GND_NET -type pg_pin -pin_base_name VGND -all
connect_global_net $PWR_NET -type tie_hi -all
connect_global_net $GND_NET -type tie_lo -all

check_design -type all > $REPORTS_DIR/01_check_design.rpt
report_timing -nworst 1 > $REPORTS_DIR/01_import_timing.rpt
puts "IMPORT: [llength [get_db insts]] insts; macros: [get_db insts *u_macro* .name]"

save_step 01_import

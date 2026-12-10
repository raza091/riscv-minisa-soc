#-----------------------------------------------------------------------------
# 01_import.tcl -- read LEF + netlist + MMMC (libs/SDC) and build the design.
# After this runs cleanly you have a netlist with physical views, ready to
# floorplan. No placement/power yet.
#-----------------------------------------------------------------------------
set_db init_lef_files   $LEF_FILES
set_db init_mmmc_file    "$LOCAL_DIR/scripts/mmmc.view"
set_db init_verilog      $NETLIST
set_db init_top_cell     $DESIGN
set_db init_power_nets   $PWR_NET
set_db init_ground_nets  $GND_NET

init_design

# sanity: connect global power/ground to the standard sky130 pins
connect_global_net $PWR_NET -type pg_pin -pin_base_name VPWR -all
connect_global_net $GND_NET -type pg_pin -pin_base_name VGND -all
connect_global_net $PWR_NET -type tie_hi -all
connect_global_net $GND_NET -type tie_lo -all

# quick post-import sanity reports
check_design -type all
report_timing -nworst 1 > $REPORTS_DIR/import_timing.rpt
puts "IMPORT DONE: [get_db current_design .name], [llength [get_db insts]] instances"

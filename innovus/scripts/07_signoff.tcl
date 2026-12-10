#-----------------------------------------------------------------------------
# 07_signoff.tcl -- post-route SI-aware extraction, setup+hold opt, fillers,
# final checks and output files (netlist, SPEF, SDF, GDS).
#-----------------------------------------------------------------------------
# post-route RC extraction (SI-aware)
set_db extract_rc_engine       post_route
set_db extract_rc_effort_level high
extract_rc
write_parasitics -spef_file $OUTPUTS_DIR/07_postRoute.spef

# final post-route optimization, both corners
opt_design -post_route -setup -hold

# core fillers
add_fillers -base_cells $FILL_CELLS -prefix FILLER

# ---- signoff reports ----
report_timing -setup -path_type full_clock -nworst 10 > $REPORTS_DIR/07_signoff_setup.rpt
report_timing -hold  -path_type full_clock -nworst 10 > $REPORTS_DIR/07_signoff_hold.rpt
report_power  > $REPORTS_DIR/07_power.rpt
report_area   > $REPORTS_DIR/07_area.rpt
report_congestion > $REPORTS_DIR/07_congestion.rpt
verify_connectivity -report $REPORTS_DIR/07_connectivity.rpt
verify_drc          -report $REPORTS_DIR/07_drc.rpt
catch { verify_process_antenna -report $REPORTS_DIR/07_antenna.rpt }

# ---- outputs ----
write_netlist $OUTPUTS_DIR/${DESIGN}_pnr.v
write_sdf     $OUTPUTS_DIR/${DESIGN}_pnr.sdf
# GDS: add -map_file <sky130 strmout layer map> for PDK-correct layers
if { [info exists ::env(STREAM_MAP)] } {
    write_stream -mode ALL -map_file $::env(STREAM_MAP) $OUTPUTS_DIR/${DESIGN}.gds
} else {
    write_stream -mode ALL $OUTPUTS_DIR/${DESIGN}.gds
}

save_step 07_signoff
puts "SIGNOFF DONE -> $OUTPUTS_DIR"

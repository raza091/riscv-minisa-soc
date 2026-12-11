#-----------------------------------------------------------------------------
# 10_signoff.tcl -- final signoff: extraction, setup+hold STA, DRC/connectivity/
# antenna checks, and output files (netlist, SPEF, SDF, GDS).
#-----------------------------------------------------------------------------
set_db extract_rc_engine post_route
extract_rc
catch { write_parasitics -spef_file $OUTPUTS_DIR/10_signoff.spef }

# ---- signoff timing (both corners via MMMC) ----
report_timing -late -path_type full_clock -nworst 10 > $REPORTS_DIR/10_signoff_setup.rpt
report_timing -early  -path_type full_clock -nworst 10 > $REPORTS_DIR/10_signoff_hold.rpt
report_power  > $REPORTS_DIR/10_power.rpt
report_area   > $REPORTS_DIR/10_area.rpt

# ---- physical verification ----
catch { verify_connectivity    -report $REPORTS_DIR/10_connectivity.rpt }
catch { verify_drc             -report $REPORTS_DIR/10_drc.rpt }
catch { verify_process_antenna -report $REPORTS_DIR/10_antenna.rpt }

# ---- outputs ----
write_netlist $OUTPUTS_DIR/${DESIGN}_pnr.v
catch { write_sdf $OUTPUTS_DIR/${DESIGN}_pnr.sdf }
# GDS: set STREAM_MAP to the sky130 strmout layer map for PDK-correct layers
if {[info exists ::env(STREAM_MAP)]} {
    write_stream -mode ALL -map_file $::env(STREAM_MAP) $OUTPUTS_DIR/${DESIGN}.gds
} else {
    write_stream -mode ALL $OUTPUTS_DIR/${DESIGN}.gds
}

save_step 10_signoff
puts "SIGNOFF DONE -> $OUTPUTS_DIR"

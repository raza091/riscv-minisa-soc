#-----------------------------------------------------------------------------
# 05_prects_route.tcl -- early global route (trial route) + pre-CTS RC
# extraction and timing. No real wires are committed here; this gives an early
# read on congestion and timing with estimated RC before the clock tree.
#-----------------------------------------------------------------------------
catch { early_global_route }

# pre-CTS RC extraction report
set_db extract_rc_engine pre_route
extract_rc
catch { write_parasitics -spef_file $OUTPUTS_DIR/05_preCTS.spef }

report_congestion                                    > $REPORTS_DIR/05_egr_congestion.rpt
report_timing -setup -path_type full_clock -nworst 5 > $REPORTS_DIR/05_preCTS_setup.rpt
report_timing -hold  -path_type full_clock -nworst 5 > $REPORTS_DIR/05_preCTS_hold.rpt
save_step 05_prects_route

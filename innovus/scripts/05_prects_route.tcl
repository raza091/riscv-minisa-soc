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

report_congestion -overflow                                    > $REPORTS_DIR/05_egr_congestion.rpt
report_setup_hold 05_preCTS 5 -path_type full_clock
save_step 05_prects_route

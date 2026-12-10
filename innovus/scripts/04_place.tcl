#-----------------------------------------------------------------------------
# 04_place.tcl -- timing-driven placement + pre-CTS optimization,
# congestion report, and pre-CTS RC extraction report.
#-----------------------------------------------------------------------------
set_db place_global_timing_effort high      ;# timing-driven placement
set_db place_global_cong_effort   auto
set_db opt_fix_fanout_load        true

place_opt_design

# ---- congestion ----
report_congestion            > $REPORTS_DIR/04_congestion.rpt
report_congestion -hotspot  >> $REPORTS_DIR/04_congestion.rpt

# ---- pre-CTS RC extraction + timing ----
set_db extract_rc_engine pre_route
extract_rc
write_parasitics -spef_file $OUTPUTS_DIR/04_preCTS.spef
report_timing -setup -path_type full_clock -nworst 5 > $REPORTS_DIR/04_preCTS_timing_setup.rpt
report_timing -hold  -path_type full_clock -nworst 5 > $REPORTS_DIR/04_preCTS_timing_hold.rpt

save_step 04_place

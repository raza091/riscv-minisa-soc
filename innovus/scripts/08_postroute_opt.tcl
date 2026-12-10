#-----------------------------------------------------------------------------
# 08_postroute_opt.tcl -- SI-aware post-route RC extraction + setup/hold opt.
# This is where real post-route timing is closed on actual wire RC.
#-----------------------------------------------------------------------------
set_db extract_rc_engine       post_route
catch { set_db extract_rc_effort_level high }
extract_rc
catch { write_parasitics -spef_file $OUTPUTS_DIR/08_postRoute.spef }

opt_design -post_route -setup -hold

report_timing -setup -nworst 10 > $REPORTS_DIR/08_postRoute_setup.rpt
report_timing -hold  -nworst 10 > $REPORTS_DIR/08_postRoute_hold.rpt
report_congestion               > $REPORTS_DIR/08_congestion.rpt
save_step 08_postroute_opt

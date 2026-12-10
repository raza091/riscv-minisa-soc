#-----------------------------------------------------------------------------
# 04_place.tcl -- standard-cell placement + pre-CTS optimization (timing driven).
# Macros are fixed from floorplan; this places the logic around them.
#-----------------------------------------------------------------------------
set_db place_global_timing_effort high      ;# timing-driven placement
set_db place_global_cong_effort   auto
catch { set_db opt_fix_fanout_load true }

place_opt_design                             ;# place + pre-CTS optimization

report_congestion               > $REPORTS_DIR/04_congestion.rpt
catch { check_place             > $REPORTS_DIR/04_check_place.rpt }
report_timing -setup -nworst 5  > $REPORTS_DIR/04_place_setup.rpt
report_timing -hold  -nworst 5  > $REPORTS_DIR/04_place_hold.rpt
save_step 04_place

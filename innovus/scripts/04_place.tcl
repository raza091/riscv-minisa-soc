#-----------------------------------------------------------------------------
# 04_place.tcl -- standard-cell placement + pre-CTS optimization (timing driven).
# Macros are fixed from floorplan; this places the logic around them.
#-----------------------------------------------------------------------------
set_db place_global_timing_effort high      ;# timing-driven placement
set_db place_global_cong_effort   auto
catch { set_db opt_fix_fanout_load true }

place_opt_design                             ;# place + pre-CTS optimization

report_congestion -overflow               > $REPORTS_DIR/04_congestion.rpt
catch { check_place             > $REPORTS_DIR/04_check_place.rpt }
report_setup_hold 04_place 5
save_step 04_place

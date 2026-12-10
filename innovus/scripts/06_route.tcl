#-----------------------------------------------------------------------------
# 06_route.tcl -- timing-driven + SI-driven detailed routing with antenna fix
# (diode insertion using $DIODE_CELL).
#-----------------------------------------------------------------------------
set_db route_design_with_timing_driven true
set_db route_design_with_si_driven      true
set_db route_design_fix_antenna         true
set_db route_design_antenna_diode_insertion true
set_db route_design_antenna_cell_name   $DIODE_CELL

route_design

report_congestion              > $REPORTS_DIR/06_congestion.rpt
verify_connectivity -report $REPORTS_DIR/06_connectivity.rpt
verify_drc -report $REPORTS_DIR/06_drc.rpt
catch { verify_process_antenna -report $REPORTS_DIR/06_antenna.rpt }
report_timing -setup -nworst 5 > $REPORTS_DIR/06_postRoute_setup.rpt
report_timing -hold  -nworst 5 > $REPORTS_DIR/06_postRoute_hold.rpt
save_step 06_route

#-----------------------------------------------------------------------------
# 07_route.tcl -- timing-driven + SI-driven detailed routing with antenna fix
# (diode insertion using $DIODE_CELL).
#-----------------------------------------------------------------------------
set_db route_design_with_timing_driven true
set_db route_design_with_si_driven      true
set_db route_design_fix_antenna         true
set_db route_design_antenna_diode_insertion true
set_db route_design_antenna_cell_name   $DIODE_CELL

route_design

report_congestion              > $REPORTS_DIR/07_congestion.rpt
catch { verify_connectivity -report $REPORTS_DIR/07_connectivity.rpt }
catch { verify_drc          -report $REPORTS_DIR/07_drc.rpt }
report_timing -late -nworst 5 > $REPORTS_DIR/07_route_setup.rpt
report_timing -early  -nworst 5 > $REPORTS_DIR/07_route_hold.rpt
save_step 07_route

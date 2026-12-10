#-----------------------------------------------------------------------------
# run.tcl -- Innovus block-level P&R master flow.
# Sources user_variables, then each stage in order. Built up step by step;
# right now it stops after import (floorplan onward added in later steps).
#-----------------------------------------------------------------------------
set LOCAL_DIR [file dirname [info script]]
source $LOCAL_DIR/scripts/user_variables.tcl

# versioned run dir (set VERSION_DIR in the launcher; defaults to run1)
set VERSION_DIR [expr {[info exists ::env(VERSION_DIR)] ? $::env(VERSION_DIR) : "run1"}]
set OUTPUTS_DIR "$LOCAL_DIR/$VERSION_DIR/outputs"
set REPORTS_DIR "$LOCAL_DIR/$VERSION_DIR/reports"
set LOGS_DIR    "$LOCAL_DIR/$VERSION_DIR/logs"
file mkdir $OUTPUTS_DIR $REPORTS_DIR $LOGS_DIR

# ---- stages ----
source $LOCAL_DIR/scripts/01_import.tcl
# source $LOCAL_DIR/scripts/02_floorplan.tcl   ;# next step
# source $LOCAL_DIR/scripts/03_powerplan.tcl
# source $LOCAL_DIR/scripts/04_place.tcl
# source $LOCAL_DIR/scripts/05_cts.tcl
# source $LOCAL_DIR/scripts/06_route.tcl
# source $LOCAL_DIR/scripts/07_signoff.tcl

puts "run.tcl: stages complete through import."

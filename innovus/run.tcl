#-----------------------------------------------------------------------------
# run.tcl -- Innovus block-level P&R master flow (Common UI).
# Runs import -> floorplan -> power -> place -> CTS -> route -> signoff.
# Every stage: create_snapshot (metrics) + write_db into the DBS folder.
#-----------------------------------------------------------------------------
set LOCAL_DIR [file dirname [info script]]
source $LOCAL_DIR/scripts/user_variables.tcl

# versioned run dir (VERSION_DIR from the launcher; default run1)
set VERSION_DIR [expr {[info exists ::env(VERSION_DIR)] ? $::env(VERSION_DIR) : "run1"}]
set RUN_DIR     "$LOCAL_DIR/$VERSION_DIR"
set OUTPUTS_DIR "$RUN_DIR/outputs"
set REPORTS_DIR "$RUN_DIR/reports"
set LOGS_DIR    "$RUN_DIR/logs"
set DBS_DIR     "$RUN_DIR/dbs"
file mkdir $OUTPUTS_DIR $REPORTS_DIR $LOGS_DIR $DBS_DIR

# metrics collection on for the whole run
enable_metrics -on

# save a design snapshot (metrics) + .db after each stage
proc save_step {name} {
    global DBS_DIR
    catch { create_snapshot -name $name }
    write_db $DBS_DIR/$name.db
    puts ">>> saved step '$name' -> $DBS_DIR/$name.db"
}

# ---- stages (run them one at a time while bringing the flow up) ----
source $LOCAL_DIR/scripts/01_import.tcl
source $LOCAL_DIR/scripts/02_floorplan.tcl
# --- enable the next stage only after the previous one looks right ---
# source $LOCAL_DIR/scripts/03_powerplan.tcl
# source $LOCAL_DIR/scripts/04_place.tcl
# source $LOCAL_DIR/scripts/05_cts.tcl
# source $LOCAL_DIR/scripts/06_route.tcl
# source $LOCAL_DIR/scripts/07_signoff.tcl

puts "run.tcl: P&R flow complete."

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

# uniform setup + hold timing report at every stage.
#   -setup = late/max (slow corner) ; -hold = early/min (fast corner).
#   extra args pass through (e.g. -path_type full_clock).
proc report_setup_hold {tag {nworst 5} args} {
    global REPORTS_DIR
    # Prefer -setup/-hold; if this build rejects them, fall back to the exact
    # equivalents -late (setup/max corner) / -early (hold/min corner).
    if {[catch { report_timing -setup -nworst $nworst {*}$args > $REPORTS_DIR/${tag}_setup.rpt }]} {
        catch { report_timing -late  -nworst $nworst {*}$args > $REPORTS_DIR/${tag}_setup.rpt }
    }
    if {[catch { report_timing -hold  -nworst $nworst {*}$args > $REPORTS_DIR/${tag}_hold.rpt }]} {
        catch { report_timing -early -nworst $nworst {*}$args > $REPORTS_DIR/${tag}_hold.rpt }
    }
    puts ">>> timing: $REPORTS_DIR/${tag}_setup.rpt , ${tag}_hold.rpt"
}

# ---- staged flow ----------------------------------------------------------
# Full, ordered stage list. Control how far to run with env RUN_TO (stage
# NUMBER, 1..10); default = all. e.g.  RUN_TO=4 ./run_innovus.bash  stops after
# placement. Each stage ends in save_step (snapshot + .db) so you can reload any
# point with  read_db <VERSION_DIR>/dbs/<stage>.db  .
set STAGES {
    01_import 02_floorplan 03_powerplan 04_place 05_prects_route
    06_cts 07_route 08_postroute_opt 09_fillers 10_signoff
}
set RUN_TO [expr {[info exists ::env(RUN_TO)] ? $::env(RUN_TO) : [llength $STAGES]}]

set n 0
foreach s $STAGES {
    incr n
    if {$n > $RUN_TO} { puts ">>> stopping before stage $s (RUN_TO=$RUN_TO)"; break }
    puts "=============================================================="
    puts ">>> STAGE $n/$RUN_TO : $s"
    puts "=============================================================="
    source $LOCAL_DIR/scripts/$s.tcl
}

puts "run.tcl: P&R flow complete (ran to stage $RUN_TO)."

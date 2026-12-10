#-----------------------------------------------------------------------------
# 03_powerplan.tcl -- core PG ring, vertical stripes, follow-pins + macro PG.
# sky130 metal directions: met1/met3/met5 horizontal, met2/met4 vertical.
# Each step guarded + status-printed so one run surfaces all syntax issues.
#-----------------------------------------------------------------------------
# macro PG pin names vary; connect whichever exist
foreach pp {vccd1 vccd2 vdd VPWR} { catch { connect_global_net $PWR_NET -type pg_pin -pin_base_name $pp -all } }
foreach gp {vssd1 vssd2 vss VGND} { catch { connect_global_net $GND_NET -type pg_pin -pin_base_name $gp -all } }

# ---- core ring: horizontal on met5 (top/bottom), vertical on met4 (left/right) ----
if {[catch {
    add_rings -nets [list $PWR_NET $GND_NET] -type core_rings -follow core \
        -layer {top met5 bottom met5 left met4 right met4} \
        -width 1.6 -spacing 1.6 -offset 2.0
} e]} { puts "ADD_RINGS FAILED: $e" } else { puts "ADD_RINGS OK" }

# ---- vertical power stripes on met4 ----
if {[catch {
    add_stripes -nets [list $PWR_NET $GND_NET] -layer met4 -direction vertical \
        -width 1.0 -spacing 1.0 -set_to_set_distance 40 -start_from left
} e]} { puts "ADD_STRIPES FAILED: $e" } else { puts "ADD_STRIPES OK" }

# ---- connect std-cell rails (met1 follow-pins), macro PG and stripes ----
if {[catch {
    route_special -connect {core_pin block_pin} -nets [list $PWR_NET $GND_NET] \
        -layer_change_range {li1 met5} -allow_jogging true -allow_layer_change true
} e]} { puts "ROUTE_SPECIAL FAILED: $e" } else { puts "ROUTE_SPECIAL OK" }

catch { check_design -type pg_short > $REPORTS_DIR/03_pg_check.rpt }
save_step 03_powerplan

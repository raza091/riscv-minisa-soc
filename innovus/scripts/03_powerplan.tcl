#-----------------------------------------------------------------------------
# 03_powerplan.tcl -- core PG ring, vertical stripes, follow-pins + macro PG.
# sky130 metal directions: met1/met3/met5 horizontal, met2/met4 vertical.
#-----------------------------------------------------------------------------
# make sure SRAM macro PG pins are on the right nets (pin names vary by macro)
foreach pp {vccd1 vccd2 vdd VPWR} { catch { connect_global_net $PWR_NET -type pg_pin -pin_base_name $pp -all } }
foreach gp {vssd1 vssd2 vss VGND} { catch { connect_global_net $GND_NET -type pg_pin -pin_base_name $gp -all } }

# ---- core ring: horizontal on met5 (top/bottom), vertical on met4 (left/right) ----
add_rings -nets [list $PWR_NET $GND_NET] -type core_rings -follow core \
    -layer {top met5 bottom met5 left met4 right met4} \
    -width 1.6 -spacing 1.6 -offset 2.0

# ---- vertical power stripes on met4 ----
add_stripes -nets [list $PWR_NET $GND_NET] -layer met4 -direction vertical \
    -width 1.0 -spacing 1.0 -set_to_set_distance 40 -start_from left

# ---- connect std-cell rails (met1 follow-pins), macro PG and stripes ----
route_special -connect {core_pin block_pin} -nets [list $PWR_NET $GND_NET] \
    -layer_change_range {li1 met5} -allow_jogging true -allow_layer_change true

check_design -type pg_short > $REPORTS_DIR/03_pg_check.rpt
save_step 03_powerplan

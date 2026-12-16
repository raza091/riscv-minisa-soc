#-----------------------------------------------------------------------------
# 03_powerplan.tcl -- core PG ring (met4), vertical stripes on MET5 (above the
# macro met3/met4 so they don't short the SRAM pins), follow-pins + macro PG
# connect, PG short check.
#-----------------------------------------------------------------------------
# macro PG pin names vary by macro; connect whichever exist
foreach pp {vccd1 vccd2 vdd VPWR} { catch { connect_global_net $PWR_NET -type pg_pin -pin_base_name $pp -all } }
foreach gp {vssd1 vssd2 vss VGND} { catch { connect_global_net $GND_NET -type pg_pin -pin_base_name $gp -all } }

# ---- core ring on met4 (around the core; does not cross the macros) ----
add_rings -nets [list $PWR_NET $GND_NET] -type core_rings -follow core \
    -layer {top met4 bottom met4 left met4 right met4} \
    -width 1.6 -spacing 1.6 -offset 2.0

# ---- vertical power stripes on MET5 ----
# met5 is above the SRAM macros' top metal, so stripes pass over cleanly and only
# via down to the macro PG pins -> no PG shorts (met4 stripes shorted the macros).
add_stripes -nets [list $PWR_NET $GND_NET] -layer met5 -direction vertical \
    -width 1.6 -spacing 1.6 -set_to_set_distance 50 -start_from left

# ---- connect follow-pins (core_pin) + macro PG (block_pin) to stripes/ring ----
# NOTE: -connect takes core_pin/block_pin (not "stripe"); nets flag is -nets.
route_special -connect {core_pin block_pin} -nets [list $PWR_NET $GND_NET]

# ---- PG checks (this build: check_pg_shorts with -out_file; check_pgv for opens)
check_pg_shorts -out_file $REPORTS_DIR/03_pg_shorts.rpt
catch { check_pgv }

# timing check (pre-placement ideal; per-stage record).
report_setup_hold 03_powerplan 5
save_step 03_powerplan

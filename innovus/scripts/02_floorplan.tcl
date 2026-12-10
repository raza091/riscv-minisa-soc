#-----------------------------------------------------------------------------
# 02_floorplan.tcl -- die/core from utilization, place the two SRAM macros,
# halos, well-taps, IO pins.
#-----------------------------------------------------------------------------
# -core_density_size = {aspectRatio rowDensity left bottom right top}
create_floorplan -site unithd \
    -core_density_size [list $ASPECT $CORE_UTIL $CORE_MARGIN $CORE_MARGIN $CORE_MARGIN $CORE_MARGIN]

# ---- place the SRAM macros top-anchored, side by side (fit inside the core) ----
set cb [join [get_db current_design .core_bbox]]
lassign $cb cllx clly curx cury
set cw [expr {$curx - $cllx}]
set ch [expr {$cury - $clly}]

set m0 [lindex $SRAM_INSTS 0]
set m1 [lindex $SRAM_INSTS 1]
set b0 [join [get_db [get_db insts $m0] .base_cell.bbox]]
set b1 [join [get_db [get_db insts $m1] .base_cell.bbox]]
lassign $b0 bx0 by0 bx1 by1 ; set w0 [expr {$bx1-$bx0}] ; set h0 [expr {$by1-$by0}]
lassign $b1 cx0 cy0 cx1 cy1 ; set w1 [expr {$cx1-$cx0}] ; set h1 [expr {$cy1-$cy0}]

# top-anchored, horizontally centered, with a routing channel between them.
# MACRO_ORIENT flips the macros so their (native-top) pins face the core below.
set gap [expr {2*$MACRO_HALO + 20}]
set total_w [expr {$w0 + $gap + $w1}]
set x0 [expr {$cllx + ($cw - $total_w)/2.0}]
set x1 [expr {$x0 + $w0 + $gap}]
set y0 [expr {$cury - $MACRO_HALO - $h0}]
set y1 [expr {$cury - $MACRO_HALO - $h1}]
place_inst $m0 $x0 $y0 $MACRO_ORIENT
place_inst $m1 $x1 $y1 $MACRO_ORIENT
puts "MACRO FIT: core ${cw}x${ch}; m0 ${w0}x${h0}; m1 ${w1}x${h1}; total_w ${total_w}; right_edge [expr {$x1+$w1}] vs core_right [expr {$curx-$MACRO_HALO}]"

foreach m $SRAM_INSTS {
    create_place_halo -insts $m -halo_deltas "$MACRO_HALO $MACRO_HALO $MACRO_HALO $MACRO_HALO"
    set_db [get_db insts $m] .place_status fixed
}

# ---- well taps (latch-up), spread across rows ----
catch { add_well_taps -cell $TAP_CELL -cell_interval 25 -prefix WELLTAP }

# ---- IO pins spread on the die edges ----
catch { assign_io_pins -pins [get_db ports .name] }

catch { write_floorplan $OUTPUTS_DIR/02_floorplan.fp }
catch { report_floorplan > $REPORTS_DIR/02_floorplan.rpt }
catch { check_design -type floorplan > $REPORTS_DIR/02_check_fp.rpt }
save_step 02_floorplan

#-----------------------------------------------------------------------------
# 02_floorplan.tcl -- die/core from utilization, both SRAM macros stood VERTICAL
# on the left and right edges with pins facing the central logic channel,
# placement halos, well-taps, IO pins.
#-----------------------------------------------------------------------------
# -core_density_size = {aspectRatio rowDensity left bottom right top}
create_floorplan -site unithd \
    -core_density_size [list $ASPECT $CORE_UTIL $CORE_MARGIN $CORE_MARGIN $CORE_MARGIN $CORE_MARGIN]

set cb [join [get_db current_design .core_bbox]]
lassign $cb cllx clly curx cury
set cw [expr {$curx - $cllx}]
set ch [expr {$cury - $clly}]

set m0 [lindex $SRAM_INSTS 0]   ;# imem -> left edge
set m1 [lindex $SRAM_INSTS 1]   ;# dmem -> right edge

# native macro footprints
set b0 [join [get_db [get_db insts $m0] .base_cell.bbox]] ; lassign $b0 a b c d
set nw0 [expr {$c-$a}] ; set nh0 [expr {$d-$b}]
set b1 [join [get_db [get_db insts $m1] .base_cell.bbox]] ; lassign $b1 a b c d
set nw1 [expr {$c-$a}] ; set nh1 [expr {$d-$b}]

# Stand the macros vertical. R90/R270 rotate 90 deg, so the placed footprint
# swaps width<->height (a wide macro becomes tall).
# Defaults assume native pins on the macro's top edge, so these put the pins on
# the INNER side (facing the center). If the pins end up facing OUTWARD, swap the
# two values (ORIENT_L <-> ORIENT_R).
set ORIENT_L R90     ;# left  macro: pins on its RIGHT edge -> face center
set ORIENT_R R270    ;# right macro: pins on its LEFT  edge -> face center
set w0 $nh0 ; set h0 $nw0
set w1 $nh1 ; set h1 $nw1

# left macro: flush to the left edge, vertically centered
set x0 [expr {$cllx + $MACRO_HALO}]
set y0 [expr {$clly + ($ch - $h0)/2.0}]
# right macro: flush to the right edge, vertically centered
set x1 [expr {$curx - $MACRO_HALO - $w1}]
set y1 [expr {$clly + ($ch - $h1)/2.0}]

place_inst $m0 $x0 $y0 $ORIENT_L
place_inst $m1 $x1 $y1 $ORIENT_R

set center_channel [expr {$x1 - ($x0 + $w0)}]
puts "MACRO FIT: core ${cw}x${ch}; left ${w0}x${h0}@($x0,$y0) $ORIENT_L; right ${w1}x${h1}@($x1,$y1) $ORIENT_R; center_channel ${center_channel} um"

# ---- halos + fix ----
foreach m $SRAM_INSTS {
    create_place_halo -insts $m -halo_deltas "$MACRO_HALO $MACRO_HALO $MACRO_HALO $MACRO_HALO"
    set_db [get_db insts $m] .place_status fixed
}

# ---- well taps (latch-up) ----
catch { add_well_taps -cell $TAP_CELL -cell_interval 25 -prefix WELLTAP }

# ---- IO pins spread on the die edges ----
catch { assign_io_pins -pins [get_db ports .name] }

catch { write_floorplan $OUTPUTS_DIR/02_floorplan.fp }
catch { report_floorplan > $REPORTS_DIR/02_floorplan.rpt }
catch { check_design -type floorplan > $REPORTS_DIR/02_check_fp.rpt }
save_step 02_floorplan

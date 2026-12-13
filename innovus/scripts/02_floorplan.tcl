#-----------------------------------------------------------------------------
# 02_floorplan.tcl -- fixed-dimension core (CORE_W x CORE_H), two SRAM macros
# stacked vertically and centered: imem on top, dmem on bottom. Halos, well-taps,
# IO pins. Standard cells are left unplaced (stage 04 places them).
#-----------------------------------------------------------------------------
# -core_size = {width height left bottom right top}
create_floorplan -site unithd \
    -core_size [list $CORE_W $CORE_H $CORE_MARGIN $CORE_MARGIN $CORE_MARGIN $CORE_MARGIN]

set cb [join [get_db current_design .core_bbox]]
lassign $cb cllx clly curx cury
set cw [expr {$curx - $cllx}]
set ch [expr {$cury - $clly}]

set m0 [lindex $SRAM_INSTS 0]   ;# imem -> top
set m1 [lindex $SRAM_INSTS 1]   ;# dmem -> bottom

# macro footprints in the chosen orientation (R0/R180 keep w/h; R90/R270 swap)
set b0 [join [get_db [get_db insts $m0] .base_cell.bbox]] ; lassign $b0 a b c d
set nw0 [expr {$c-$a}] ; set nh0 [expr {$d-$b}]
set b1 [join [get_db [get_db insts $m1] .base_cell.bbox]] ; lassign $b1 a b c d
set nw1 [expr {$c-$a}] ; set nh1 [expr {$d-$b}]
if {$MACRO_ORIENT in {R90 R270 MX90 MY90}} {
    set w0 $nh0 ; set h0 $nw0 ; set w1 $nh1 ; set h1 $nw1
} else {
    set w0 $nw0 ; set h0 $nh0 ; set w1 $nw1 ; set h1 $nh1
}

# imem: top, horizontally centered
set x0 [expr {$cllx + ($cw - $w0)/2.0}]
set y0 [expr {$cury - $MACRO_HALO - $h0}]
# dmem: bottom, horizontally centered
set x1 [expr {$cllx + ($cw - $w1)/2.0}]
set y1 [expr {$clly + $MACRO_HALO}]

place_inst $m0 $x0 $y0 $MACRO_ORIENT
place_inst $m1 $x1 $y1 $MACRO_ORIENT

set vgap [expr {$y0 - ($y1 + $h1)}]
puts "MACRO FIT: core ${cw}x${ch}; imem ${w0}x${h0}@($x0,$y0); dmem ${w1}x${h1}@($x1,$y1); vgap_between ${vgap} um"

# ---- halos + fix ----
foreach m $SRAM_INSTS {
    create_place_halo -insts $m -halo_deltas "$MACRO_HALO $MACRO_HALO $MACRO_HALO $MACRO_HALO"
    set_db [get_db insts $m] .place_status fixed
}

# ---- well taps + IO pins ----
catch { add_well_taps -cell $TAP_CELL -cell_interval 25 -prefix WELLTAP }
catch { assign_io_pins -pins [get_db ports .name] }

catch { write_floorplan $OUTPUTS_DIR/02_floorplan.fp }

# timing check (still pre-placement ideal; included for a per-stage record).
report_setup_hold 02_floorplan 5
save_step 02_floorplan

#-----------------------------------------------------------------------------
# 02_floorplan.tcl -- die/core from utilization, place the two SRAM macros,
# halos, well-taps, IO pins.
#-----------------------------------------------------------------------------
# -core_density_size = {aspectRatio rowDensity left bottom right top}
create_floorplan -site unithd \
    -core_density_size [list $ASPECT $CORE_UTIL $CORE_MARGIN $CORE_MARGIN $CORE_MARGIN $CORE_MARGIN]

# ---- place the SRAM macros along the top edge, side by side ----
set cb [join [get_db current_design .core_bbox]]
lassign $cb cllx clly curx cury
set cw [expr {$curx - $cllx}]
set ch [expr {$cury - $clly}]
set my  [expr {$clly + 0.60*$ch}]           ;# upper band of the core
set m0x [expr {$cllx + 0.06*$cw}]
set m1x [expr {$cllx + 0.54*$cw}]
place_inst [lindex $SRAM_INSTS 0] $m0x $my R0
place_inst [lindex $SRAM_INSTS 1] $m1x $my R0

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

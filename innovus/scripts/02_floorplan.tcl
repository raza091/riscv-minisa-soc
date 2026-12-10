#-----------------------------------------------------------------------------
# 02_floorplan.tcl -- professional, connectivity-driven macro placement.
# create_floorplan, then place_design co-places the standard cells AND the two
# SRAM macros from the netlist (position + orientation chosen to minimize wire
# to each memory's connected logic). Macros are then fixed with halos. The trial
# std-cell placement is kept so the floorplan reflects the real design; stage 04
# refines it.
#-----------------------------------------------------------------------------
# -core_density_size = {aspectRatio rowDensity left bottom right top}
create_floorplan -site unithd \
    -core_density_size [list $ASPECT $CORE_UTIL $CORE_MARGIN $CORE_MARGIN $CORE_MARGIN $CORE_MARGIN]

# keep standard cells a little clear of the macros during placement
catch { set_db place_global_max_density 0.9 }
catch { set_db place_detail_legalization_inst_gap 2 }

# ---- connectivity-driven placement (macros are movable -> placed by wirelength) ----
if {[catch {place_design -concurrent_macros} e]} {
    puts "NOTE: place_design -concurrent_macros not supported ($e); trying plain place_design"
    place_design
}

# ---- lock the macros + keep-out halos for routing/power ----
foreach m $SRAM_INSTS {
    set_db [get_db insts $m] .place_status fixed
    catch { create_place_halo -insts $m -halo_deltas "$MACRO_HALO $MACRO_HALO $MACRO_HALO $MACRO_HALO" }
}
puts "MACRO PLACEMENT (connectivity-driven):"
foreach m $SRAM_INSTS { puts "  $m  @ [get_db insts $m .location]  orient [get_db insts $m .orient]" }

# clear the trial std-cell placement so the floorplan is macros-only
# (stage 04 does the real standard-cell placement). Macros stay fixed.
if {[catch {set_db [get_db insts -if {!.base_cell.is_block}] .place_status unplaced}]} {
    catch {set_db [get_db insts -if {.is_macro == false}] .place_status unplaced}
}

# ---- well taps + IO pins ----
catch { add_well_taps -cell $TAP_CELL -cell_interval 25 -prefix WELLTAP }
catch { assign_io_pins -pins [get_db ports .name] }

catch { write_floorplan $OUTPUTS_DIR/02_floorplan.fp }
catch { report_congestion > $REPORTS_DIR/02_congestion.rpt }
save_step 02_floorplan

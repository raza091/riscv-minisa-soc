#-----------------------------------------------------------------------------
# 01_import.tcl -- process node, SI-aware setup, read design, dont_use.
# Optional global settings are guarded (attr/command names vary by version).
#-----------------------------------------------------------------------------
# process node (newer attr; fall back to legacy setDesignMode)
if {[catch {set_db design_process_node 130}]} { catch {setDesignMode -process 130} }

# SI-aware delay calc + OCV (non-fatal if the attr name differs here)
if {[catch {set_db delaycal_enable_si true}]}  { catch {setDelayCalMode -SIAware true} }
if {[catch {set_db timing_analysis_type ocv}]} { catch {setAnalysisMode -analysisType onChipVariation} }

# ---- read LEF + netlist + MMMC, build design ----
set_db init_lef_files    $LEF_FILES
set_db init_mmmc_file    "$LOCAL_DIR/scripts/mmmc.view"
set_db init_verilog      $NETLIST
set_db init_top_cell     $DESIGN
set_db init_power_nets   $PWR_NET
set_db init_ground_nets  $GND_NET
init_design

# ---- dont_use: weakest buffers/inverters + scan/low-power/delay cells ----
foreach c $DONT_USE_CELLS {
    if {[get_db base_cells $c] ne ""} {
        if {[catch {set_dont_use $c}]} { catch {set_db [get_db base_cells $c] .dont_use true} }
    }
}
foreach p $DONT_USE_PATTERNS {
    foreach bc [get_db base_cells $p] {
        set nm [get_db $bc .name]
        if {[catch {set_dont_use $nm}]} { catch {set_db $bc .dont_use true} }
    }
}
catch { report_dont_use > $REPORTS_DIR/01_dont_use.rpt }

# ---- global PG connections (sky130 pins) ----
connect_global_net $PWR_NET -type pg_pin -pin_base_name VPWR -all
connect_global_net $GND_NET -type pg_pin -pin_base_name VGND -all
connect_global_net $PWR_NET -type tie_hi -all
connect_global_net $GND_NET -type tie_lo -all

catch { check_design -type all > $REPORTS_DIR/01_check_design.rpt }
catch { report_timing -nworst 1 > $REPORTS_DIR/01_import_timing.rpt }
puts "IMPORT: [llength [get_db insts]] insts; macros: [get_db insts *u_macro* .name]"

save_step 01_import

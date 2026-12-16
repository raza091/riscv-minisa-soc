#-----------------------------------------------------------------------------
# 01_import.tcl -- Stylus Common UI import: read MMMC + LEF + netlist,
# init_design, process node, SI-aware, dont_use.
#-----------------------------------------------------------------------------
# optional global settings (attr names vary across versions; non-fatal)
catch { set_db design_process_node 130 }
catch { set_db delaycal_enable_si true }
catch { set_db timing_analysis_type ocv }

# declare the single-supply power/ground nets so VPWR/VGND exist in the design
catch { set_db init_power_nets  $PWR_NET }
catch { set_db init_ground_nets $GND_NET }

# ---- read design (Stylus command-based) ----
read_mmmc     $LOCAL_DIR/scripts/mmmc.view
read_physical -lef $LEF_FILES
read_netlist  $NETLIST
if {[catch {init_design -top $DESIGN}]} { init_design }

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
# report_dont_use/reportDontUseCells is obsolete in 19.11 -> list via get_db
catch { set _fh [open $REPORTS_DIR/01_dont_use.rpt w]
        puts $_fh [get_db base_cells -if {.dont_use} .name]; close $_fh }

# ---- global PG connections (guarded; macro PG pin names vary) ----
catch { connect_global_net $PWR_NET -type pg_pin -pin_base_name VPWR -all }
catch { connect_global_net $GND_NET -type pg_pin -pin_base_name VGND -all }
catch { connect_global_net $PWR_NET -type tie_hi -all }
catch { connect_global_net $GND_NET -type tie_lo -all }

catch { check_design -type all > $REPORTS_DIR/01_check_design.rpt }
# pre-placement ideal timing (no physical info yet; real timing starts at 04).
report_setup_hold 01_import 5
catch { puts "IMPORT: [llength [get_db insts]] insts" }
catch { puts "MACROS: [get_db [get_db insts *u_macro*] .name]" }

save_step 01_import

#-----------------------------------------------------------------------------
# 09_fillers.tcl -- std-cell filler insertion (continuous rows / well continuity)
# and metal fill (density). Done AFTER all placement/routing optimization so the
# optimizer was free to add/resize cells first.
#-----------------------------------------------------------------------------
# filler cells fill the gaps between placed std cells
add_fillers -base_cells $FILL_CELLS -prefix FILLER
catch { verify_drc -report $REPORTS_DIR/09_drc_after_fillers.rpt }

# metal fill for metal-density DRC (run last, on routed metal).
# params vary by version -> guarded; drop -timing_aware if it complains.
if {[catch {
    add_metal_fill -layers {met1 met2 met3 met4 met5} -timing_aware none
} e]} { puts "METAL FILL note: $e  (adjust add_metal_fill options for this version)" }

catch { verify_drc -report $REPORTS_DIR/09_drc_after_fill.rpt }

# timing check (fillers/fill don't change timing; kept for a per-stage record).
report_setup_hold 09_fillers 5
save_step 09_fillers

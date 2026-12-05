puts "#=== riscv_minisa_soc synthesis ==="
set LOCAL_DIR [file dirname [info script]]
source $LOCAL_DIR/scripts/user_variables.tcl
set_db max_cpus_per_server "$CPU"

set VERSION_DIR [getenv VERSION_DIR]
set OUTPUTS_DIR "[pwd]/$VERSION_DIR/outputs"
set REPORTS_DIR "[pwd]/$VERSION_DIR/reports"
set LOGS_DIR    "[pwd]/$VERSION_DIR/logs"
file mkdir $OUTPUTS_DIR $REPORTS_DIR $LOGS_DIR

# ---- libraries + RTL ----
set_db init_lib_search_path $LIB_DIR
set_db init_hdl_search_path $RTL_DIR
set_db library $LIB_FILES
read_hdl -language sv $RTL_FILES

# physically-aware synthesis: real RC estimate instead of the wireload model.
# Guarded: if LEF load fails, synthesis still completes on wireload.
if { [info exists LEF_FILES] } {
    catch { set_db init_lef_search_path $LEF_DIR }
    if { [catch { read_physical -lef $LEF_FILES } msg] } {
        puts " USER-WARN: read_physical failed ($msg); using wireload"
    } else {
        set_db interconnect_mode ple
        puts " USER-INFO: physical (PLE) interconnect mode enabled"
    }
}

# ---- elaborate + sanity ----
if { [info exists TOP_PARAMS] && [llength $TOP_PARAMS] > 0 } {
    puts " USER-INFO: elaborating with param overrides: $TOP_PARAMS"
    elaborate $DESIGN -parameters $TOP_PARAMS
} else {
    elaborate $DESIGN
}
time_info Elaboration
check_design -unresolved

# ---- constraints ----
read_sdc $SDC_PATH
report_timing -lint > ${REPORTS_DIR}/${DESIGN}_lint.rpt

# ---- optimization setup ----
foreach inst $DONT_TOUCH_LIST { catch {set_db [get_db insts $inst] .preserve true} }
foreach lc  $DONT_USE_LIST    { catch {set_db [get_db lib_cells $lc] .avoid true} }
set_db syn_generic_effort $SYN_EFF
set_db syn_map_effort     $MAP_EFF
set_db syn_opt_effort     $OPT_EFF
source $LOCAL_DIR/scripts/user_constraints.tcl

# ---- synthesis: generic -> map -> opt ----
syn_generic ; write_hdl > ${OUTPUTS_DIR}/${DESIGN}_generic.v
syn_map     ; write_hdl > ${OUTPUTS_DIR}/${DESIGN}_map.v
syn_opt
source $LOCAL_DIR/scripts/user_cmd_after_synthesis.tcl
write_hdl > ${OUTPUTS_DIR}/${DESIGN}_final.v
write_sdc > ${OUTPUTS_DIR}/${DESIGN}.sdc

# ---- reports ----
report_messages > ${REPORTS_DIR}/${DESIGN}_messages.rpt
report_gates    > ${REPORTS_DIR}/${DESIGN}_gates.rpt
report_power    > ${REPORTS_DIR}/${DESIGN}_power.rpt
report_area     > ${REPORTS_DIR}/${DESIGN}_area.rpt
report_qor      > ${REPORTS_DIR}/${DESIGN}_qor.rpt
check_timing    > ${REPORTS_DIR}/${DESIGN}_check_timing.rpt
report_timing -max_paths 20 > ${REPORTS_DIR}/${DESIGN}_timing.rpt
source $LOCAL_DIR/scripts/user_reports.tcl

# ---- equivalence dofile (run in Conformal later) ----
write_do_lec -revised_design ${OUTPUTS_DIR}/${DESIGN}_final.v \
    -logfile ${LOGS_DIR}/rtl2final.lec.log > ${OUTPUTS_DIR}/rtl2final.lec.do
puts "#=== synthesis finished ==="
exit

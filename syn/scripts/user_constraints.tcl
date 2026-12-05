#-----------------------------------------------------------------------------
# user_constraints.tcl -- keep hierarchy + path groups (checklist section 7)
#-----------------------------------------------------------------------------
set_db auto_ungroup none        ;# keep hierarchy readable for first runs

# group paths: separate reg<->reg, IO, and (if macros used) memory paths
set in_ports [remove_from_collection [all_inputs] [get_ports clk_i]]
set mem [get_cells -hierarchical -filter "is_memory"]
if {[sizeof_collection $mem] > 0} {
    set reg [remove_from_collection [all_registers] $mem]
    group_path -name mem2reg -from $mem      -to $reg
    group_path -name reg2mem -from $reg      -to $mem
    group_path -name in2mem  -from $in_ports -to $mem
    group_path -name mem2out -from $mem      -to [all_outputs]
} else {
    set reg [all_registers]
}
group_path -name reg2reg -from $reg      -to $reg
group_path -name in2reg  -from $in_ports -to $reg
group_path -name reg2out -from $reg      -to [all_outputs]
group_path -name in2out  -from $in_ports -to [all_outputs]

#=============================================================================
# riscv_minisa_soc.sdc  -- period overridable: CLK_NS=<ns> ./run_genus.bash
#=============================================================================
set PER     [expr {[info exists ::env(CLK_NS)] ? $::env(CLK_NS) : 20.0}]
set ETH_PER 40.0

create_clock -name sys_clk -period $PER     [get_ports clk_i]
create_clock -name eth_clk -period $ETH_PER [get_ports eth_tx_clk_i]
set_clock_groups -asynchronous -group {sys_clk} -group {eth_clk}

set_clock_uncertainty -setup 0.5 [all_clocks]
set_clock_uncertainty -hold  0.1 [all_clocks]
set_clock_latency -source 0.3 [all_clocks]

set in_ports  [remove_from_collection [all_inputs] [get_ports {clk_i eth_tx_clk_i rst_ni eth_tx_rst_ni}]]
set_input_delay  -clock sys_clk [expr 0.40*$PER] $in_ports
set_output_delay -clock sys_clk [expr 0.40*$PER] [all_outputs]
set_input_delay  -clock eth_clk [expr 0.40*$ETH_PER] [get_ports eth_tx_rst_ni]
set_output_delay -clock eth_clk [expr 0.40*$ETH_PER] [get_ports {eth_mii_txd_o* eth_mii_tx_en_o}]

# async reset: not timed
set_false_path -from [get_ports {rst_ni eth_tx_rst_ni}]
# imem firmware-load port: slow bootloader interface, not fmax-critical
set_false_path -from [get_ports {prog_en_i prog_we_i prog_addr_i* prog_data_i*}]

set_driving_cell -lib_cell sky130_fd_sc_hd__inv_2 -pin Y [all_inputs]
set_load 0.05 [all_outputs]
set_max_transition 1.5 [current_design]
set_max_capacitance 0.3 [current_design]

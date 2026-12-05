#=============================================================================
# riscv_minisa_soc.sdc  -- every line commented (checklist section 4)
#=============================================================================
set CLK      clk_i
set PER      20.0            ;# ns, 50 MHz first target (override via variables)
set ETH_PER  40.0            ;# ns, 25 MHz MII TX_CLK (from PHY)

# --- primary clock on the CPU/SoC clock pin ---
create_clock -name sys_clk -period $PER  [get_ports $CLK]
# --- Ethernet TX clock: a SEPARATE, asynchronous clock sourced by the PHY ---
create_clock -name eth_clk -period $ETH_PER [get_ports eth_tx_clk_i]

# --- the two clocks never have a real timing relationship: do NOT time across ---
set_clock_groups -asynchronous -group {sys_clk} -group {eth_clk}

# --- synthesis clock-tree guardband (ideal clock; CTS not built yet) ---
#   uncertainty = setup margin (jitter + planned skew + margin). Hold handled at P&R.
set_clock_uncertainty -setup 0.5 [get_clocks sys_clk]
set_clock_uncertainty -hold  0.1 [get_clocks sys_clk]
set_clock_uncertainty -setup 0.5 [get_clocks eth_clk]
set_clock_uncertainty -hold  0.1 [get_clocks eth_clk]
# small source latency so arrival numbers are realistic pre-CTS
set_clock_latency -source 0.3 [all_clocks]

# --- IO timing: constrain every port against its launching/capturing clock ---
set in_ports  [remove_from_collection [all_inputs] [get_ports {clk_i eth_tx_clk_i rst_ni eth_tx_rst_ni}]]
set out_ports [all_outputs]
# inputs valid 40% into the cycle; outputs must arrive 40% before the far flop
set_input_delay  -clock sys_clk [expr 0.40*$PER] $in_ports
set_output_delay -clock sys_clk [expr 0.40*$PER] $out_ports
# Ethernet pins are launched by eth_clk
set_input_delay  -clock eth_clk [expr 0.40*$ETH_PER] [get_ports eth_tx_rst_ni]
set_output_delay -clock eth_clk [expr 0.40*$ETH_PER] [get_ports {eth_mii_txd_o* eth_mii_tx_en_o}]

# --- async reset: not a timed path ---
set_false_path -from [get_ports {rst_ni eth_tx_rst_ni}]

# --- the CDC synchronizers in eth_mmio: don't time the crossing itself ---
# (clock_groups above already covers it; keep flop names preserved in RTL)

# --- drive / load realism so transition/cap reports mean something ---
set_driving_cell -lib_cell sky130_fd_sc_hd__inv_2 -pin Y [all_inputs]
set_load 0.05 [all_outputs]      ;# ~50 fF external
set_max_transition 1.5 [current_design]
set_max_capacitance 0.3 [current_design]

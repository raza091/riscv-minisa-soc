#-----------------------------------------------------------------------------
# 06_cts.tcl -- clock tree synthesis (CCOpt) + post-CTS optimization.
# Clock buffer/inverter cell lists + a non-default (2W/2S) clock routing rule.
#-----------------------------------------------------------------------------
set_db cts_buffer_cells   $CTS_BUF_CELLS
set_db cts_inverter_cells $CTS_INV_CELLS

# non-default rule for clock nets: 2x width + 2x spacing
create_route_rule -name CTS_2W2S -spacing_multiplier 2 -width_multiplier 2
create_route_type -name cts_route -non_default_rule CTS_2W2S \
    -top_preferred_layer met5 -bottom_preferred_layer met3
catch { set_db cts_route_type       cts_route }
catch { set_db cts_top_route_type   cts_route }
catch { set_db cts_trunk_route_type cts_route }
catch { set_db cts_leaf_route_type  cts_route }

ccopt_design

# post-CTS optimization with propagated clocks (fix setup + hold)
catch { set_db opt_fix_fanout_load true }
opt_design -post_cts -setup -hold

report_clock_trees -summary     > $REPORTS_DIR/06_clock_tree.rpt
report_congestion               > $REPORTS_DIR/06_congestion.rpt
report_timing -setup -nworst 5  > $REPORTS_DIR/06_postCTS_setup.rpt
report_timing -hold  -nworst 5  > $REPORTS_DIR/06_postCTS_hold.rpt
save_step 06_cts

#-----------------------------------------------------------------------------
# 05_cts.tcl -- clock tree synthesis (CCOpt): buffer/inverter cell lists and a
# non-default rule (2x width / 2x spacing) for the clock nets.
#-----------------------------------------------------------------------------
# CTS cells
set_db cts_buffer_cells   $CTS_BUF_CELLS
set_db cts_inverter_cells $CTS_INV_CELLS

# non-default rule for clock routing: double width + double spacing
create_route_rule -name CTS_2W2S -spacing_multiplier 2 -width_multiplier 2
create_route_type -name cts_route -non_default_rule CTS_2W2S \
    -top_preferred_layer met5 -bottom_preferred_layer met3
set_db cts_route_type       cts_route
set_db cts_top_route_type   cts_route
set_db cts_trunk_route_type cts_route
set_db cts_leaf_route_type  cts_route

ccopt_design

report_clock_trees -summary        > $REPORTS_DIR/05_clock_tree.rpt
report_congestion                  > $REPORTS_DIR/05_congestion.rpt
report_timing -setup -nworst 5     > $REPORTS_DIR/05_postCTS_setup.rpt
report_timing -hold  -nworst 5     > $REPORTS_DIR/05_postCTS_hold.rpt
save_step 05_cts

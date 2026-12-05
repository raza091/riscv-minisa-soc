#-----------------------------------------------------------------------------
# user_variables.tcl -- all design/tool/path settings for the Genus run.
# Self-contained repo layout. Point PDK_DIR at YOUR sky130 install.
#-----------------------------------------------------------------------------
set CPU 4
set DESIGN "riscv_minisa_soc"

# Top parameter overrides (positional: UART_CLKS_PER_BIT SPI_CLKS_PER_HALF I2C_CLKS_PER_PHASE).
# Empty = use the RTL defaults (real baud/rates). For a fast gate-sim netlist
# that matches tb_soc.v, use: set TOP_PARAMS {4 2 2}
set TOP_PARAMS {}

set CLK_PERIOD_NS 20.0          ;# 50 MHz first target for sky130 hd
set SYN_EFF high
set MAP_EFF high
set OPT_EFF high

# Memory style: 1 = sky130 SRAM macros (small), 0 = flop RAM (large, no macros)
set USE_SRAM 1

# --- sky130 PDK libs.ref (set env SKY130_LIBS_REF; never commit a site path) ---
set PDK_DIR  [getenv SKY130_LIBS_REF]
set LIB_DIR  "${PDK_DIR}/sky130_fd_sc_hd/lib"
set LEF_DIR  "${PDK_DIR}/sky130_fd_sc_hd/techlef ${PDK_DIR}/sky130_fd_sc_hd/lef"
set LIB_FILES [list sky130_fd_sc_hd__ss_100C_1v60.lib]   ;# SS corner (worst setup)
set LEF_FILES [list sky130_fd_sc_hd__nom.tlef sky130_fd_sc_hd.lef]
if { $USE_SRAM } {
    append LIB_DIR " ${PDK_DIR}/sky130_sram_macros/lib"
    append LEF_DIR " ${PDK_DIR}/sky130_sram_macros/lef"
    lappend LIB_FILES sky130_sram_1kbyte_1rw1r_32x256_8_TT_1p8V_25C.lib
    lappend LIB_FILES sky130_sram_2kbyte_1rw1r_32x512_8_TT_1p8V_25C.lib
    lappend LEF_FILES sky130_sram_1kbyte_1rw1r_32x256_8.lef
    lappend LEF_FILES sky130_sram_2kbyte_1rw1r_32x512_8.lef
}

# --- RTL: self-contained under ../rtl ---
set RTL  $LOCAL_DIR/../rtl
set RTL_DIR "$RTL $RTL/core $RTL/minisa $RTL/peripherals $RTL/mem"
# NOTE: sky130_sram_models.v is SIM-ONLY (behavioral). It is NOT listed here;
# synthesis resolves the macros from their .lib. Do not add it to RTL_FILES.
set RTL_FILES [list \
    riscv_pkg.sv alu.sv imm_gen.sv decoder.sv control.sv regfile.sv \
    forwarding_unit.sv hazard_unit.sv if_stage.sv id_stage.sv ex_stage.sv \
    pipeline_reg_if_id.sv riscv_2s_top.sv \
    mac_add.v pe.v systolic_array_4x4.v sa_controller.v sa_top.v sa_mmio.v \
    uart_tx.v spi_mmio.v i2c_mmio.v eth_tx.v eth_mmio.v \
    imem.v dmem.v riscv_minisa_soc.sv ]

set SDC_PATH $LOCAL_DIR/inputs/sdc/riscv_minisa_soc.sdc

set DONT_TOUCH_LIST "*u_macro*"                  ;# preserve SRAM macro instances
set DONT_USE_LIST   "*probe* *lpflow* *sdf* *dly*"

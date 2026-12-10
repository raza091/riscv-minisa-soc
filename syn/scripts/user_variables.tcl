# user_variables.tcl -- design/tool/path settings. Point PDK_DIR at your sky130.
set CPU 4
set DESIGN "riscv_minisa_soc"
# Top param overrides (positional: UART0 UART1 SPI I2C baud/rate). Empty = RTL defaults.
# For a fast gate-sim netlist matching tb_soc.v use: set TOP_PARAMS {4 4 2 2}
set TOP_PARAMS {}
set SYN_EFF high
set MAP_EFF high
set OPT_EFF high
set USE_SRAM 1
set PDK_DIR  [getenv SKY130_LIBS_REF]
set LIB_DIR  "${PDK_DIR}/sky130_fd_sc_hd/lib"
set LEF_DIR  "${PDK_DIR}/sky130_fd_sc_hd/techlef ${PDK_DIR}/sky130_fd_sc_hd/lef"
set LIB_FILES [list sky130_fd_sc_hd__ss_100C_1v60.lib]
set LEF_FILES [list sky130_fd_sc_hd__nom.tlef sky130_fd_sc_hd.lef]
if { $USE_SRAM } {
    append LIB_DIR " ${PDK_DIR}/sky130_sram_macros/lib"
    append LEF_DIR " ${PDK_DIR}/sky130_sram_macros/lef"
    lappend LIB_FILES sky130_sram_1kbyte_1rw1r_32x256_8_TT_1p8V_25C.lib
    lappend LIB_FILES sky130_sram_2kbyte_1rw1r_32x512_8_TT_1p8V_25C.lib
    lappend LEF_FILES sky130_sram_1kbyte_1rw1r_32x256_8.lef
    lappend LEF_FILES sky130_sram_2kbyte_1rw1r_32x512_8.lef
}
set RTL  $LOCAL_DIR/../rtl
set RTL_DIR "$RTL $RTL/core $RTL/minisa $RTL/peripherals $RTL/mem"
# sky130_sram_models.v is SIM-ONLY; NOT listed here (macros come from .lib at synth)
set RTL_FILES [list \
    riscv_pkg.sv alu.sv imm_gen.sv decoder.sv control.sv regfile.sv \
    forwarding_unit.sv hazard_unit.sv if_stage.sv id_stage.sv ex_stage.sv \
    pipeline_reg_if_id.sv riscv_2s_top.sv \
    mac_add.v pe.v systolic_array_4x4.v sa_controller.v sa_top.v sa_mmio.v \
    uart_tx.v uart_cfg.v spi_mmio.v i2c_mmio.v eth_tx.v eth_mmio.v \
    imem.v dmem.v riscv_minisa_soc.sv ]
set SDC_PATH $LOCAL_DIR/inputs/sdc/riscv_minisa_soc.sdc
set DONT_TOUCH_LIST "*u_macro*"
set DONT_USE_LIST   "*probe* *lpflow* *sdf* *dly*"

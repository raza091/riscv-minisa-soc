#-----------------------------------------------------------------------------
# user_variables.tcl  -- Innovus block-level P&R, all design/tool/path specifics.
# PDK path comes from $SKY130_LIBS_REF (same env var as the Genus flow).
# Nothing site-specific is committed; export SKY130_LIBS_REF before running.
#-----------------------------------------------------------------------------
set DESIGN   "riscv_minisa_soc"

# --- target clock period (ns). Keep in step with synthesis (ver14 = 11 ns). ---
# The SDC reads $::env(CLK_NS); export CLK_NS=11 so P&R constrains at 91 MHz.
set CLK_NS   [expr {[info exists ::env(CLK_NS)] ? $::env(CLK_NS) : 11.0}]

# --- inputs (copied in on the VM; see innovus/README.md) ---
set NETLIST  "$LOCAL_DIR/inputs/netlist/${DESIGN}.v"   ;# ver14 gate netlist from Genus
set SDC_FILE "$LOCAL_DIR/inputs/sdc/${DESIGN}.sdc"     ;# same SDC used for synthesis

# --- PDK root (libs.ref). Export SKY130_LIBS_REF; do NOT commit a site path. ---
set PDK_DIR  [getenv SKY130_LIBS_REF]
set HD       "$PDK_DIR/sky130_fd_sc_hd"
set SRAM     "$PDK_DIR/sky130_sram_macros"

# --- LEF: tech + std cells + the two SRAM macros (physical views) ---
set LEF_FILES [list \
    "$HD/techlef/sky130_fd_sc_hd__nom.tlef" \
    "$HD/lef/sky130_fd_sc_hd.lef" \
    "$SRAM/lef/sky130_sram_1kbyte_1rw1r_32x256_8.lef" \
    "$SRAM/lef/sky130_sram_2kbyte_1rw1r_32x512_8.lef" ]

# --- Liberty for timing (SS setup corner + the two SRAM TT libs) ---
# Hold signoff later wants an FF corner too; SS-only matches the Genus run for now.
set LIB_SS [list \
    "$HD/lib/sky130_fd_sc_hd__ss_100C_1v60.lib" \
    "$SRAM/lib/sky130_sram_1kbyte_1rw1r_32x256_8_TT_1p8V_25C.lib" \
    "$SRAM/lib/sky130_sram_2kbyte_1rw1r_32x512_8_TT_1p8V_25C.lib" ]

# --- power/ground net names (sky130 hd std cells use VPWR/VGND) ---
set PWR_NET  "VPWR"
set GND_NET  "VGND"

# --- the two SRAM macro instances in the netlist (for floorplan/powerplan) ---
set SRAM_INSTS [list "u_imem/u_macro" "u_dmem/u_macro"]

# --- effort / general ---
set_multi_cpu_usage -local_cpu 4

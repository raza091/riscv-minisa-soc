#-----------------------------------------------------------------------------
# user_variables.tcl -- Innovus block-level P&R (Common UI). Design/tool/path
# specifics only. PDK comes from $SKY130_LIBS_REF (same env var as Genus).
#-----------------------------------------------------------------------------
set DESIGN   "riscv_minisa_soc"

# target clock period (ns); SDC reads $::env(CLK_NS). Keep == synthesis (11 ns).
set CLK_NS   [expr {[info exists ::env(CLK_NS)] ? $::env(CLK_NS) : 11.0}]

# inputs (copied in on the VM; see innovus/README.md)
set NETLIST  "$LOCAL_DIR/inputs/netlist/${DESIGN}.v"
set SDC_FILE "$LOCAL_DIR/inputs/sdc/${DESIGN}.sdc"

# ---- PDK root (export SKY130_LIBS_REF; never commit a site path) ----
set PDK_DIR  [getenv SKY130_LIBS_REF]
set HD       "$PDK_DIR/sky130_fd_sc_hd"
set SRAM     "$PDK_DIR/sky130_sram_macros"

# ---- LEF: tech + std cells + the two SRAM macros ----
set LEF_FILES [list \
    "$HD/techlef/sky130_fd_sc_hd__nom.tlef" \
    "$HD/lef/sky130_fd_sc_hd.lef" \
    "$SRAM/lef/sky130_sram_1kbyte_1rw1r_32x256_8.lef" \
    "$SRAM/lef/sky130_sram_2kbyte_1rw1r_32x512_8.lef" ]

# ---- Liberty: SLOW (setup) and FAST (hold) corners ----
set LIB_SS [list \
    "$HD/lib/sky130_fd_sc_hd__ss_100C_1v60.lib" \
    "$SRAM/lib/sky130_sram_1kbyte_1rw1r_32x256_8_TT_1p8V_25C.lib" \
    "$SRAM/lib/sky130_sram_2kbyte_1rw1r_32x512_8_TT_1p8V_25C.lib" ]
set LIB_FF [list \
    "$HD/lib/sky130_fd_sc_hd__ff_n40C_1v95.lib" \
    "$SRAM/lib/sky130_sram_1kbyte_1rw1r_32x256_8_TT_1p8V_25C.lib" \
    "$SRAM/lib/sky130_sram_2kbyte_1rw1r_32x512_8_TT_1p8V_25C.lib" ]
# (SRAM ships TT only, so it is reused in both corners.)

# ---- power/ground nets (sky130 hd std cells) ----
set PWR_NET  "VPWR"
set GND_NET  "VGND"

# ---- SRAM macro instances (floorplan / powerplan) ----
set SRAM_INSTS [list "u_imem/u_macro" "u_dmem/u_macro"]

# ---- special physical cells (sky130 hd) ----
set TAP_CELL   "sky130_fd_sc_hd__tapvpwrvgnd_1"
set FILL_CELLS "sky130_fd_sc_hd__fill_1 sky130_fd_sc_hd__fill_2 sky130_fd_sc_hd__fill_4 sky130_fd_sc_hd__fill_8"
set DIODE_CELL "sky130_fd_sc_hd__diode_2"   ;# antenna-fix diode

# ---- CTS cells (clock buffers / inverters; skip the weakest _1/_2) ----
set CTS_BUF_CELLS "sky130_fd_sc_hd__clkbuf_4 sky130_fd_sc_hd__clkbuf_8 sky130_fd_sc_hd__clkbuf_16"
set CTS_INV_CELLS "sky130_fd_sc_hd__clkinv_4 sky130_fd_sc_hd__clkinv_8 sky130_fd_sc_hd__clkinv_16"

# ---- cells to keep off the menu: scan/low-power/delay + weakest buffers ----
# Note: this removes small-drive BUFFERS/INVERTERS only. Extend to "*_1" for all
# drive-1 logic if you want, but that can starve the mapper of needed cells.
set DONT_USE_CELLS {
    sky130_fd_sc_hd__clkbuf_1  sky130_fd_sc_hd__clkinv_1
    sky130_fd_sc_hd__buf_1     sky130_fd_sc_hd__inv_1
    sky130_fd_sc_hd__dlygate4sd1_1  sky130_fd_sc_hd__dlygate4sd2_1
    sky130_fd_sc_hd__dlygate4sd3_1
}
set DONT_USE_PATTERNS {*__lpflow* *probe* *__sdf* *__sdlclk*}

# ---- floorplan knobs ----
set CORE_W      900.0    ;# core width  (um) - set by dimension
set CORE_H      1300.0   ;# core height (um)
set CORE_MARGIN 20.0     ;# core-to-die on all sides (room for the power ring)
set MACRO_HALO  15.0     ;# keep-out around each SRAM macro
set MACRO_ORIENT R0      ;# per-macro orientation (R0/R90/R180/R270/MX/MY...)

# CPU count (name differs by Innovus UI/version; non-fatal if neither matches)
if {[catch {set_multi_cpu_usage -local_cpu 4}]} { catch {setMultiCpuUsage -localCpu 4} }

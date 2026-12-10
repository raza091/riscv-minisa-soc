`timescale 1ns/1ps
// dmem: sky130 2KB SRAM macro (512x32), RW port, byte write-mask.
// POSEDGE-clocked (Part B): writes get a full cycle (fixes reg2mem); reads are
// 1-cycle synchronous and are covered by the core's load stall.
module dmem #(parameter integer AW = 11) (   // 11 -> 512 words
    input  wire        clk_i, req_i, we_i,
    input  wire [3:0]  be_i,
    input  wire [31:0] addr_i, wdata_i,
    output wire [31:0] rdata_o
);
    sky130_sram_2kbyte_1rw1r_32x512_8 u_macro (
        .clk0 (clk_i), .csb0(~req_i), .web0(~(req_i & we_i)),
        .wmask0(be_i), .addr0(addr_i[10:2]), .din0(wdata_i), .dout0(rdata_o),
        .clk1 (clk_i), .csb1(1'b1), .addr1(9'b0), .dout1()
    );
endmodule

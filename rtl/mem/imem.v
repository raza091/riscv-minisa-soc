`timescale 1ns/1ps
// imem: sky130 1KB SRAM macro (256x32). Fetch via read port (port1); firmware
// load via RW port (port0). Clocked on ~clk_i so the sync read resolves within
// the cycle (looks async to the core).
module imem #(parameter integer AW = 10) (   // 10 -> 256 words
    input  wire        clk_i,
    input  wire        prog_en_i, prog_we_i,
    input  wire [31:0] prog_addr_i, prog_data_i,
    input  wire [31:0] addr_i,
    output wire [31:0] rdata_o
);
    wire clk_n = ~clk_i;
    sky130_sram_1kbyte_1rw1r_32x256_8 u_macro (
        .clk0 (clk_n), .csb0(~prog_en_i), .web0(~prog_we_i), .wmask0(4'hF),
        .addr0(prog_addr_i[9:2]), .din0(prog_data_i), .dout0(),
        .clk1 (clk_n), .csb1(1'b0), .addr1(addr_i[9:2]), .dout1(rdata_o)
    );
endmodule

//=============================================================================
// File      : pe.v  (DEBUG VERSION)
// Description:
//   Temporary debug version – prints weight loading and MAC inputs
//=============================================================================

`timescale 1ns/1ps

module pe #(
    parameter integer DATA_WIDTH = 8,
    parameter integer ACC_WIDTH  = 32,
    parameter         SIGNED     = 1,
    parameter integer ROW        = 0,   // for debug
    parameter integer COL        = 0    // for debug
)(
    input  wire                   clk,
    input  wire                   rst_n,

    input  wire                   weight_en,
    input  wire [DATA_WIDTH-1:0]  weight_in,

    input  wire [DATA_WIDTH-1:0]  act_in,
    output reg  [DATA_WIDTH-1:0]  act_out,

    input  wire [ACC_WIDTH-1:0]   psum_in,
    output wire [ACC_WIDTH-1:0]   psum_out,

    input  wire                   enable
);

    reg [DATA_WIDTH-1:0] weight_r;

    // Weight register + debug print
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            weight_r <= 0;
        end
        else if (weight_en) begin
            weight_r <= weight_in;
        end
    end

    // Activation register
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            act_out <= 0;
        else if (enable)
            act_out <= act_in;
    end

    // MAC
    mac_add #(
        .DATA_WIDTH (DATA_WIDTH),
        .ACC_WIDTH  (ACC_WIDTH),
        .SIGNED     (SIGNED),
        .USE_REG    (1)
    ) u_mac_add (
        .clk      (clk),
        .rst_n    (rst_n),
        .enable   (enable),
        .a        (act_in),
        .b        (weight_r),
        .psum_in  (psum_in),
        .result   (psum_out)
    );

endmodule
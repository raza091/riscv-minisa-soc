//=============================================================================
// File      : sa_top.v
// Description:
//   Synthesizable top for MiniSA: wraps sa_controller + systolic_array_4x4
//   into one module. This is the design handed to Genus/Innovus.
//
//   NOTE: weight_matrix / act_matrix / result_matrix are unpacked array ports,
//   which flatten to large pin buses at the block boundary (A:128, B:128,
//   C:512 pins). Fine for a block-level synth/P&R exercise; for a real chip
//   top you would stream these over a bus + local buffers instead of exposing
//   whole matrices as pins (the design is I/O-dominated as-is).
//=============================================================================

`timescale 1ns/1ps

module sa_top #(
    parameter integer DATA_WIDTH = 8,
    parameter integer ACC_WIDTH  = 32
)(
    input  wire                   clk,
    input  wire                   rst_n,

    // Control
    input  wire                   start,
    output wire                   done,
    output wire                   busy,

    // Operand matrices
    input  wire [DATA_WIDTH-1:0]  weight_matrix [0:3][0:3],   // B
    input  wire [DATA_WIDTH-1:0]  act_matrix    [0:3][0:3],   // A

    // Result matrix
    output wire [ACC_WIDTH-1:0]   result_matrix [0:3][0:3]    // C = A * B
);

    //-------------------------------------------------------------------------
    // Controller <-> array interconnect
    //-------------------------------------------------------------------------
    wire                    enable, weight_en;
    wire [1:0]              weight_row_sel;
    wire [4*DATA_WIDTH-1:0] weight_in;              // packed {col3,col2,col1,col0}
    wire [DATA_WIDTH-1:0]   act_in         [0:3];
    wire [ACC_WIDTH-1:0]    result_from_sa [0:3];

    //-------------------------------------------------------------------------
    // Controller
    //-------------------------------------------------------------------------
    sa_controller #(
        .DATA_WIDTH (DATA_WIDTH),
        .ACC_WIDTH  (ACC_WIDTH)
    ) u_ctrl (
        .clk            (clk),
        .rst_n          (rst_n),
        .start          (start),
        .done           (done),
        .busy           (busy),
        .weight_matrix  (weight_matrix),
        .act_matrix     (act_matrix),
        .enable         (enable),
        .weight_en      (weight_en),
        .weight_row_sel (weight_row_sel),
        .weight_in      (weight_in),
        .act_in         (act_in),
        .result_from_sa (result_from_sa),
        .result_matrix  (result_matrix)
    );

    //-------------------------------------------------------------------------
    // Systolic array
    //-------------------------------------------------------------------------
    systolic_array_4x4 #(
        .DATA_WIDTH (DATA_WIDTH),
        .ACC_WIDTH  (ACC_WIDTH),
        .SIGNED     (1)
    ) u_sa (
        .clk            (clk),
        .rst_n          (rst_n),
        .enable         (enable),
        .weight_en      (weight_en),
        .weight_row_sel (weight_row_sel),
        .weight_in      (weight_in),
        .act_in         (act_in),
        .result_out     (result_from_sa)
    );

endmodule

//=============================================================================
// File      : systolic_array_4x4.v
// Project   : 4x4 INT8 Weight-Stationary Systolic Array
// Description:
//   Improved version with proper weight loading support.
//   - weight_row_sel selects which row of PEs will load weights
//   - Activations flow left → right
//   - Partial sums flow top → bottom
//=============================================================================

`timescale 1ns/1ps

module systolic_array_4x4 #(
    parameter integer DATA_WIDTH = 8,
    parameter integer ACC_WIDTH  = 32,
    parameter         SIGNED     = 1
)(
    input  wire                   clk,
    input  wire                   rst_n,

    // Global control
    input  wire                   enable,
    input  wire                   weight_en,
    input  wire [1:0]             weight_row_sel,   // NEW: which row to load (0-3)

    // Weight input (one row at a time)
    input  wire [4*DATA_WIDTH-1:0] weight_in,   // packed: {w3, w2, w1, w0}

    // Activation input (left side)
    input  wire [DATA_WIDTH-1:0]  act_in [0:3],

    // Results (bottom of each column)
    output wire [ACC_WIDTH-1:0]   result_out [0:3]
);

    //-------------------------------------------------------------------------
    // Internal wires
    //-------------------------------------------------------------------------
    // Horizontal activation wires
    wire [DATA_WIDTH-1:0] act_wire [0:3][0:4];

    // Vertical partial sum wires
    wire [ACC_WIDTH-1:0]  psum_wire [0:4][0:3];

    //-------------------------------------------------------------------------
    // Connect left side activations
    //-------------------------------------------------------------------------
    genvar r, c;
    generate
        for (r = 0; r < 4; r = r + 1) begin : gen_act_in
            assign act_wire[r][0] = act_in[r];
        end
    endgenerate

    //-------------------------------------------------------------------------
    // Top of columns = 0
    //-------------------------------------------------------------------------
    generate
        for (c = 0; c < 4; c = c + 1) begin : gen_psum_top
            assign psum_wire[0][c] = {ACC_WIDTH{1'b0}};
        end
    endgenerate

//-------------------------------------------------------------------------
// 4x4 PE Array
//-------------------------------------------------------------------------
generate
    for (r = 0; r < 4; r = r + 1) begin : gen_row
        for (c = 0; c < 4; c = c + 1) begin : gen_col

            // Only the selected row loads weight
            wire pe_weight_en = weight_en & (weight_row_sel == r[1:0]);

            pe #(
                .DATA_WIDTH (DATA_WIDTH),
                .ACC_WIDTH  (ACC_WIDTH),
                .SIGNED     (SIGNED),
                .ROW        (r),
                .COL        (c)
            ) u_pe (
                .clk        (clk),
                .rst_n      (rst_n),

                // Weight load
                .weight_en  (pe_weight_en),
                .weight_in  (weight_in[c*DATA_WIDTH +: DATA_WIDTH]),

                // Activation (horizontal)
                .act_in     (act_wire[r][c]),
                .act_out    (act_wire[r][c+1]),

                // Partial Sum (vertical)
                .psum_in    (psum_wire[r][c]),
                .psum_out   (psum_wire[r+1][c]),

                // Control
                .enable     (enable)
            );

        end
    end
endgenerate

    //-------------------------------------------------------------------------
    // Results from bottom
    //-------------------------------------------------------------------------
    generate
        for (c = 0; c < 4; c = c + 1) begin : gen_result
            assign result_out[c] = psum_wire[4][c];
        end
    endgenerate

endmodule
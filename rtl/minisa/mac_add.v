//=============================================================================
// File      : mac_add.v
// Project   : 4x4 Weight-Stationary Systolic Array
// Description:
//   Lightweight Multiply-Add unit for Processing Element.
//   Performs: result = psum_in + (a * b)
//
//   - Combinational multiply + add
//   - Optional output register (USE_REG parameter)
//   - Supports signed / unsigned via parameter
//=============================================================================

`timescale 1ns/1ps

module mac_add #(
    parameter integer DATA_WIDTH = 8,
    parameter integer ACC_WIDTH  = 32,
    parameter         SIGNED     = 1,   // 1 = signed, 0 = unsigned
    parameter         USE_REG    = 1    // 1 = registered output, 0 = combinational
)(
    input  wire                   clk,
    input  wire                   rst_n,
    input  wire                   enable,

    input  wire [DATA_WIDTH-1:0]  a,         // activation
    input  wire [DATA_WIDTH-1:0]  b,         // weight
    input  wire [ACC_WIDTH-1:0]   psum_in,   // incoming partial sum

    output wire [ACC_WIDTH-1:0]   result
);

    //-------------------------------------------------------------------------
    // Multiply
    //-------------------------------------------------------------------------
    wire signed [2*DATA_WIDTH-1:0] product_s;
    wire        [2*DATA_WIDTH-1:0] product_u;
    wire        [2*DATA_WIDTH-1:0] product;

    assign product_s = $signed(a) * $signed(b);
    assign product_u = a * b;
    assign product   = SIGNED ? product_s : product_u;

    //-------------------------------------------------------------------------
    // Add with sign extension
    //-------------------------------------------------------------------------
    wire signed [ACC_WIDTH-1:0] psum_ext  = $signed(psum_in);
    wire signed [ACC_WIDTH-1:0] prod_ext  = $signed({{(ACC_WIDTH-2*DATA_WIDTH){product[2*DATA_WIDTH-1]}}, product});
    wire signed [ACC_WIDTH-1:0] sum_s     = psum_ext + prod_ext;

    wire [ACC_WIDTH-1:0] sum_u = psum_in + {{(ACC_WIDTH-2*DATA_WIDTH){1'b0}}, product};
    wire [ACC_WIDTH-1:0] sum   = SIGNED ? sum_s : sum_u;

    //-------------------------------------------------------------------------
    // Output (registered or combinational)
    //-------------------------------------------------------------------------
    generate
        if (USE_REG) begin : g_reg
            reg [ACC_WIDTH-1:0] result_r;

            always @(posedge clk or negedge rst_n) begin
                if (!rst_n)
                    result_r <= {ACC_WIDTH{1'b0}};
                else if (enable)
                    result_r <= sum;
            end

            assign result = result_r;
        end
        else begin : g_comb
            assign result = sum;
        end
    endgenerate

endmodule
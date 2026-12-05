//=============================================================================
// File      : sa_controller.v
// Description:
//   Controller for 4x4 Weight-Stationary Systolic Array.
//   Row-by-row weight loading (weight_row_sel), skewed activation streaming,
//   and result capture during compute. Packed weight_in = {col3,col2,col1,col0}.
//=============================================================================

`timescale 1ns/1ps

module sa_controller #(
    parameter integer DATA_WIDTH = 8,
    parameter integer ACC_WIDTH  = 32
)(
    input  wire                         clk,
    input  wire                         rst_n,

    // User control
    input  wire                         start,
    output reg                          done,
    output reg                          busy,

    // Matrix inputs
    input  wire [DATA_WIDTH-1:0]        weight_matrix [0:3][0:3], // B
    input  wire [DATA_WIDTH-1:0]        act_matrix    [0:3][0:3], // A

    // Outputs to Systolic Array
    output reg                          enable,
    output reg                          weight_en,
    output reg  [1:0]                   weight_row_sel,
    output reg  [4*DATA_WIDTH-1:0]      weight_in,     // packed {col3,col2,col1,col0}
    output reg  [DATA_WIDTH-1:0]        act_in    [0:3],

    // Results from array
    input  wire [ACC_WIDTH-1:0]         result_from_sa [0:3],
    output reg  [ACC_WIDTH-1:0]         result_matrix  [0:3][0:3]
);

    // FSM states
    localparam S_IDLE    = 3'd0;
    localparam S_LOAD_W  = 3'd1;
    localparam S_COMPUTE = 3'd2;
    localparam S_DRAIN   = 3'd3;
    localparam S_DONE    = 3'd4;

    reg [2:0] state;
    reg [4:0] cnt;
    reg [1:0] load_row;

    integer i, j;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state          <= S_IDLE;
            done           <= 1'b0;
            busy           <= 1'b0;
            enable         <= 1'b0;
            weight_en      <= 1'b0;
            weight_row_sel <= 2'd0;
            weight_in      <= 0;
            cnt            <= 0;
            load_row       <= 0;

            for (i = 0; i < 4; i = i + 1) begin
                act_in[i] <= 0;
                for (j = 0; j < 4; j = j + 1)
                    result_matrix[i][j] <= 0;
            end
        end
        else begin
            // defaults
            done      <= 1'b0;
            enable    <= 1'b0;
            weight_en <= 1'b0;

            case (state)
                //----------------------------------------------
                S_IDLE: begin
                    busy <= 1'b0;
                    cnt  <= 0;
                    if (start) begin
                        busy     <= 1'b1;
                        load_row <= 0;
                        state    <= S_LOAD_W;
                    end
                end

                //----------------------------------------------
                // Load one row of weights per cycle
                //----------------------------------------------
                S_LOAD_W: begin
                    weight_en      <= 1'b1;
                    weight_row_sel <= load_row;

                    // Pack the selected row: byte c = weight_matrix[load_row][c]
                    weight_in <= {weight_matrix[load_row][3], weight_matrix[load_row][2],
                                  weight_matrix[load_row][1], weight_matrix[load_row][0]};

                    if (load_row == 2'd3) begin
                        state <= S_COMPUTE;
                        cnt   <= 0;
                    end else begin
                        load_row <= load_row + 1'b1;
                    end
                end

                //----------------------------------------------
                // Stream activations (skewed) and capture results
                //----------------------------------------------
                S_COMPUTE: begin
                    enable <= 1'b1;
                    cnt    <= cnt + 1'b1;

                    // Diagonal skew: array row i receives COLUMN i of A
                    for (i = 0; i < 4; i = i + 1) begin
                        if (cnt >= i && (cnt - i) < 4)
                            act_in[i] <= act_matrix[cnt - i][i];
                        else
                            act_in[i] <= 0;
                    end

                    // Capture: C[m][c] is on result_from_sa[c] at cnt = 5 + c + m
                    for (i = 0; i < 4; i = i + 1)
                        if (cnt >= (5 + i) && cnt <= (8 + i))
                            result_matrix[cnt - 5 - i][i] <= result_from_sa[i];

                    if (cnt == 5'd14) begin
                        state <= S_DRAIN;
                        cnt   <= 0;
                    end
                end

                //----------------------------------------------
                // Drain: idle padding (all results latched during COMPUTE)
                //----------------------------------------------
                S_DRAIN: begin
                    enable <= 1'b1;
                    cnt    <= cnt + 1'b1;
                    if (cnt == 5'd6)
                        state <= S_DONE;
                end

                //----------------------------------------------
                S_DONE: begin
                    done  <= 1'b1;
                    busy  <= 1'b0;
                    state <= S_IDLE;
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule

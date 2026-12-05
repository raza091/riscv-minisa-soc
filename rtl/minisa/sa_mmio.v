//=============================================================================
// File      : sa_mmio.v
// Project   : MiniSA 4x4 INT8 Systolic Array
// Author    : Ali Raza Tariq
//-----------------------------------------------------------------------------
// Description:
//   Native single-cycle MMIO slave for MiniSA (sa_top), for a simple RISC-V
//   load/store bus (req/we/be/addr/wdata/gnt/rdata), e.g. riscv_2s_core's dmem.
//   gnt = req (always ready); writes registered on the clock; reads async.
//   MiniSA computes in the background; software polls STATUS.done.
//   Register map identical to sa_apb.
//
//   0x00 CTRL   (W)  bit0 = start (self-clearing)
//   0x04 STATUS (R)  bit0 = busy, bit1 = done (sticky, cleared on next start)
//   0x10..0x1C WEIGHTS B (W) word r = {B[r][3..0]}
//   0x20..0x2C ACTS    A (W) word r = {A[r][3..0]}
//   0x40..0x7C RESULT  C (R) k = row*4+col -> C[row][col] (INT32)
//=============================================================================

`timescale 1ns/1ps

module sa_mmio #(
    parameter integer DATA_WIDTH = 8,
    parameter integer ACC_WIDTH  = 32
)(
    input  wire        clk_i,
    input  wire        rst_ni,
    // native slave bus
    input  wire        req_i,
    input  wire        we_i,
    input  wire [3:0]  be_i,     // unused (word accesses)
    input  wire [31:0] addr_i,
    input  wire [31:0] wdata_i,
    output wire        gnt_o,
    output reg  [31:0] rdata_o
);

    assign gnt_o = req_i;        // single-cycle: always ready

    wire wr = req_i & we_i;

    reg  [DATA_WIDTH-1:0] weight_mat [0:3][0:3];
    reg  [DATA_WIDTH-1:0] act_mat    [0:3][0:3];
    reg                   start_pulse;
    reg                   done_sticky;
    wire                  sa_done, sa_busy;
    wire [ACC_WIDTH-1:0]  result_mat [0:3][0:3];
    integer r, c;

    // ── Writes + control + done latch ───────────────────────────
    always @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            start_pulse <= 1'b0;
            done_sticky <= 1'b0;
            for (r = 0; r < 4; r = r + 1)
                for (c = 0; c < 4; c = c + 1) begin
                    weight_mat[r][c] <= {DATA_WIDTH{1'b0}};
                    act_mat[r][c]    <= {DATA_WIDTH{1'b0}};
                end
        end else begin
            start_pulse <= 1'b0;
            if (sa_done) done_sticky <= 1'b1;
            if (wr) begin
                case (addr_i[7:0])
                    8'h00: if (wdata_i[0]) begin start_pulse <= 1'b1; done_sticky <= 1'b0; end
                    8'h10: {weight_mat[0][3],weight_mat[0][2],weight_mat[0][1],weight_mat[0][0]} <= wdata_i;
                    8'h14: {weight_mat[1][3],weight_mat[1][2],weight_mat[1][1],weight_mat[1][0]} <= wdata_i;
                    8'h18: {weight_mat[2][3],weight_mat[2][2],weight_mat[2][1],weight_mat[2][0]} <= wdata_i;
                    8'h1C: {weight_mat[3][3],weight_mat[3][2],weight_mat[3][1],weight_mat[3][0]} <= wdata_i;
                    8'h20: {act_mat[0][3],act_mat[0][2],act_mat[0][1],act_mat[0][0]} <= wdata_i;
                    8'h24: {act_mat[1][3],act_mat[1][2],act_mat[1][1],act_mat[1][0]} <= wdata_i;
                    8'h28: {act_mat[2][3],act_mat[2][2],act_mat[2][1],act_mat[2][0]} <= wdata_i;
                    8'h2C: {act_mat[3][3],act_mat[3][2],act_mat[3][1],act_mat[3][0]} <= wdata_i;
                    default: ;
                endcase
            end
        end
    end

    // ── Reads (async / combinational) ───────────────────────────
    always @(*) begin
        case (addr_i[7:0])
            8'h04: rdata_o = {30'b0, done_sticky, sa_busy};
            8'h10: rdata_o = {weight_mat[0][3],weight_mat[0][2],weight_mat[0][1],weight_mat[0][0]};
            8'h14: rdata_o = {weight_mat[1][3],weight_mat[1][2],weight_mat[1][1],weight_mat[1][0]};
            8'h18: rdata_o = {weight_mat[2][3],weight_mat[2][2],weight_mat[2][1],weight_mat[2][0]};
            8'h1C: rdata_o = {weight_mat[3][3],weight_mat[3][2],weight_mat[3][1],weight_mat[3][0]};
            8'h20: rdata_o = {act_mat[0][3],act_mat[0][2],act_mat[0][1],act_mat[0][0]};
            8'h24: rdata_o = {act_mat[1][3],act_mat[1][2],act_mat[1][1],act_mat[1][0]};
            8'h28: rdata_o = {act_mat[2][3],act_mat[2][2],act_mat[2][1],act_mat[2][0]};
            8'h2C: rdata_o = {act_mat[3][3],act_mat[3][2],act_mat[3][1],act_mat[3][0]};
            8'h40: rdata_o = result_mat[0][0];  8'h44: rdata_o = result_mat[0][1];
            8'h48: rdata_o = result_mat[0][2];  8'h4C: rdata_o = result_mat[0][3];
            8'h50: rdata_o = result_mat[1][0];  8'h54: rdata_o = result_mat[1][1];
            8'h58: rdata_o = result_mat[1][2];  8'h5C: rdata_o = result_mat[1][3];
            8'h60: rdata_o = result_mat[2][0];  8'h64: rdata_o = result_mat[2][1];
            8'h68: rdata_o = result_mat[2][2];  8'h6C: rdata_o = result_mat[2][3];
            8'h70: rdata_o = result_mat[3][0];  8'h74: rdata_o = result_mat[3][1];
            8'h78: rdata_o = result_mat[3][2];  8'h7C: rdata_o = result_mat[3][3];
            default: rdata_o = 32'h0;
        endcase
    end

    sa_top #(
        .DATA_WIDTH (DATA_WIDTH),
        .ACC_WIDTH  (ACC_WIDTH)
    ) u_sa_top (
        .clk           (clk_i),
        .rst_n         (rst_ni),
        .start         (start_pulse),
        .done          (sa_done),
        .busy          (sa_busy),
        .weight_matrix (weight_mat),
        .act_matrix    (act_mat),
        .result_matrix (result_mat)
    );

endmodule

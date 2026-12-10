`timescale 1ns/1ps
//=============================================================================
// dma.v : 2-channel block DMA for riscv_minisa_soc (region 0x4)
//-----------------------------------------------------------------------------
// CPU-stall handoff: while a transfer runs, m_active_o=1, the SoC hands the
// single-cycle bus to the DMA and stalls the core. One transfer at a time;
// channel 0 has priority if two starts ever coincide.
//
// Per-channel register map (ch0 at +0x00, ch1 at +0x20):
//   0x00 SRC    (RW) source byte address (region nibble included)
//   0x04 DST    (RW) destination byte address
//   0x08 LEN    (RW) transfer length in 32-bit words
//   0x0C CTRL   (W)  bit0 = start (self-clearing), bit1 = src_fixed,
//                    bit2 = dst_fixed
//   0x10 STATUS (R)  bit0 = busy (this channel), bit1 = done (sticky)
//
// src_fixed / dst_fixed hold the address constant (stream to/from one port,
// e.g. a peripheral FIFO); otherwise the address post-increments by 4.
// Each word costs 3 cycles (read, capture, write) and honours the 1-cycle
// synchronous read latency of the SRAM-backed data memory.
//=============================================================================
module dma (
    input  wire        clk_i,
    input  wire        rst_ni,
    // config slave (driven from the CPU side; the CPU is stalled while busy)
    input  wire        cfg_req_i,
    input  wire        cfg_we_i,
    input  wire [31:0] cfg_addr_i,
    input  wire [31:0] cfg_wdata_i,
    output reg  [31:0] cfg_rdata_o,
    // bus master (shared single-cycle bus)
    output wire        m_active_o,
    output reg         m_req_o,
    output reg         m_we_o,
    output reg  [3:0]  m_be_o,
    output reg  [31:0] m_addr_o,
    output reg  [31:0] m_wdata_o,
    input  wire [31:0] m_rdata_i
);
    // ---- per-channel descriptor registers ----
    reg [31:0] src_r  [0:1];
    reg [31:0] dst_r  [0:1];
    reg [31:0] len_r  [0:1];
    reg        done_r [0:1];

    wire       ch     = cfg_addr_i[5];      // 0x00..0x1F -> ch0, 0x20..0x3F -> ch1
    wire [2:0] off    = cfg_addr_i[4:2];    // word index within a channel block
    wire       cfg_wr = cfg_req_i & cfg_we_i;

    // ---- transfer engine ----
    localparam S_IDLE = 2'd0, S_RD = 2'd1, S_RDCAP = 2'd2, S_WR = 2'd3;
    reg  [1:0]  state;
    reg         act_ch;                     // channel currently being serviced
    reg  [31:0] cur_src, cur_dst, cur_rem;
    reg         cur_sfix, cur_dfix;
    reg  [31:0] data_buf;

    wire busy = (state != S_IDLE);
    assign m_active_o = busy;

    // start = rising edge of a CTRL write with bit0 set (a stalled store holds
    // its bus outputs high for the whole transfer, so edge-detect avoids a
    // spurious re-trigger on the trailing cycle).
    wire start_wr   = cfg_wr & (off == 3'd3) & cfg_wdata_i[0] & ~busy;
    reg  start_wr_q;
    wire start_edge = start_wr & ~start_wr_q;
    wire start_ch   = ch;

    // ---- master outputs (combinational, state-driven) ----
    always @(*) begin
        m_req_o   = 1'b0;
        m_we_o    = 1'b0;
        m_be_o    = 4'h0;
        m_addr_o  = 32'h0;
        m_wdata_o = 32'h0;
        case (state)
            S_RD, S_RDCAP: begin
                m_req_o  = 1'b1;
                m_we_o   = 1'b0;
                m_addr_o = cur_src;          // hold read address across both cycles
            end
            S_WR: begin
                m_req_o   = 1'b1;
                m_we_o    = 1'b1;
                m_be_o    = 4'hF;
                m_addr_o  = cur_dst;
                m_wdata_o = data_buf;
            end
            default: ;
        endcase
    end

    // ---- config read ----
    always @(*) begin
        case (off)
            3'd0:    cfg_rdata_o = src_r[ch];
            3'd1:    cfg_rdata_o = dst_r[ch];
            3'd2:    cfg_rdata_o = len_r[ch];
            3'd4:    cfg_rdata_o = {30'b0, done_r[ch], (busy & (act_ch == ch))};
            default: cfg_rdata_o = 32'h0;
        endcase
    end

    integer i;
    always @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            state <= S_IDLE; start_wr_q <= 1'b0; act_ch <= 1'b0;
            cur_src <= 0; cur_dst <= 0; cur_rem <= 0;
            cur_sfix <= 0; cur_dfix <= 0; data_buf <= 0;
            for (i = 0; i < 2; i = i + 1) begin
                src_r[i] <= 0; dst_r[i] <= 0; len_r[i] <= 0; done_r[i] <= 0;
            end
        end else begin
            start_wr_q <= start_wr;

            // descriptor writes accepted only while idle (CPU is stalled when busy)
            if (cfg_wr & ~busy) begin
                case (off)
                    3'd0: src_r[ch] <= cfg_wdata_i;
                    3'd1: dst_r[ch] <= cfg_wdata_i;
                    3'd2: len_r[ch] <= cfg_wdata_i;
                    default: ;   // CTRL (off 3): start/modes handled below
                endcase
            end

            case (state)
                S_IDLE: begin
                    if (start_edge & (len_r[start_ch] != 32'd0)) begin
                        act_ch    <= start_ch;
                        cur_src   <= src_r[start_ch];
                        cur_dst   <= dst_r[start_ch];
                        cur_rem   <= len_r[start_ch];
                        cur_sfix  <= cfg_wdata_i[1];   // modes from the CTRL write itself
                        cur_dfix  <= cfg_wdata_i[2];
                        done_r[start_ch] <= 1'b0;      // cleared only at real start
                        state     <= S_RD;
                    end
                end
                S_RD:    state <= S_RDCAP;
                S_RDCAP: begin
                    data_buf <= m_rdata_i;             // read data valid this cycle
                    state    <= S_WR;
                end
                S_WR: begin
                    cur_src <= cur_sfix ? cur_src : (cur_src + 32'd4);
                    cur_dst <= cur_dfix ? cur_dst : (cur_dst + 32'd4);
                    if (cur_rem == 32'd1) begin
                        done_r[act_ch] <= 1'b1;
                        state          <= S_IDLE;
                    end else begin
                        cur_rem <= cur_rem - 32'd1;
                        state   <= S_RD;
                    end
                end
            endcase
        end
    end
endmodule

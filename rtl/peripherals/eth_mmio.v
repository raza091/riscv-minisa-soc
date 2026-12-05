`timescale 1ns/1ps
//=============================================================================
// eth_mmio.v : MMIO front-end for eth_tx. CPU fills a frame buffer on clk_i,
//   then kicks the MAC which drains it on the PHY tx_clk domain (CDC-safe).
//
//   Regs (byte offset, native single-cycle bus on clk_i):
//     0x00 DATA  (W) push one payload byte to buffer[widx]; widx++
//     0x04 CTRL  (W) bit0=CLEAR (widx<-0)   bit1=SEND (latch len=widx, start)
//     0x08 STATUS(R) bit0=busy (frame in flight)   bit1=widx (nonzero)
//
//   tx_clk is the MII TX_CLK from the PHY (25 MHz). Buffer is dual-clock.
//=============================================================================
module eth_mmio #(parameter integer ABW = 6)   // 2^ABW payload bytes (<=64)
(
    input  wire        clk_i, rst_ni,          // CPU domain
    input  wire        req_i, we_i,
    input  wire [31:0] addr_i, wdata_i,
    output reg  [31:0] rdata_o,
    input  wire        tx_clk,  tx_rst_n,       // PHY domain
    output wire [3:0]  mii_txd,
    output wire        mii_tx_en
);
    // ---------------- CPU-domain buffer fill ----------------
    reg [7:0] buf_mem [0:(1<<ABW)-1];
    reg [ABW-1:0] widx;
    reg [ABW:0]   len_c;        // CPU-side latched length
    reg           send_tgl;     // toggles to request a send
    wire          wr = req_i & we_i;

    always @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin widx<=0; len_c<=0; send_tgl<=0; end
        else if (wr) begin
            case (addr_i[7:0])
                8'h00: begin buf_mem[widx] <= wdata_i[7:0]; widx <= widx + 1'b1; end
                8'h04: begin
                    if (wdata_i[0]) widx <= 0;                       // CLEAR
                    if (wdata_i[1]) begin len_c<=widx; send_tgl<=~send_tgl; end // SEND
                end
                default: ;
            endcase
        end
    end

    reg tx_busy;   // declared early: busy-sync below reads it (tx_clk domain writes it)
    // busy (from tx domain) synced back to CPU
    reg b_s1, b_s2;
    always @(posedge clk_i or negedge rst_ni)
        if (!rst_ni) {b_s2,b_s1}<=0; else {b_s2,b_s1}<={b_s1,tx_busy};

    always @(*) begin
        case (addr_i[7:0])
            8'h08:   rdata_o = {30'b0, (widx!=0), b_s2};
            default: rdata_o = 32'h0;
        endcase
    end

    // ---------------- tx_clk domain: send request CDC ----------------
    reg s_s1, s_s2, s_s3;
    always @(posedge tx_clk or negedge tx_rst_n)
        if (!tx_rst_n) {s_s3,s_s2,s_s1}<=0; else {s_s3,s_s2,s_s1}<={s_s2,s_s1,send_tgl};
    wire send_pulse = s_s3 ^ s_s2;          // edge = new send request

    reg [ABW:0]   len_t;
    reg [ABW-1:0] ridx;
    reg           start_r, seen_en;

    wire        mac_ready;
    wire [7:0]  rd_byte = buf_mem[ridx];
    reg         tx_valid_r, tx_last_r;

    eth_tx u_mac (
        .clk(tx_clk), .reset(~tx_rst_n), .start(start_r),
        .tx_data(rd_byte), .tx_valid(tx_valid_r), .tx_last(tx_last_r),
        .tx_ready(mac_ready), .mii_txd(mii_txd), .mii_tx_en(mii_tx_en));

    always @(posedge tx_clk or negedge tx_rst_n) begin
        if (!tx_rst_n) begin
            tx_busy<=0; start_r<=0; ridx<=0; len_t<=0; tx_valid_r<=0; tx_last_r<=0; seen_en<=0;
        end else begin
            start_r <= 1'b0;
            if (!tx_busy) begin
                if (send_pulse) begin
                    len_t  <= len_c;           // len_c stable (CPU set it before toggling)
                    ridx   <= 0;
                    tx_valid_r <= (len_c != 0);
                    tx_last_r  <= (len_c == 1);
                    start_r <= 1'b1;
                    tx_busy <= 1'b1; seen_en <= 1'b0;
                end
            end else begin
                if (mac_ready) begin
                    if (ridx + 1 >= len_t) begin
                        tx_valid_r <= 1'b0; tx_last_r <= 1'b0;   // all handed off
                    end else begin
                        ridx <= ridx + 1'b1;
                        tx_last_r <= (ridx + 2 == len_t);
                    end
                end
                if (mii_tx_en) seen_en <= 1'b1;                 // frame active
                else if (seen_en) begin tx_busy<=1'b0; seen_en<=1'b0; end // tx_en fell => done
            end
        end
    end
endmodule

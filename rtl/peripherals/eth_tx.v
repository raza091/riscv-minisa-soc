`timescale 1ns/1ps
//=============================================================================
// eth_tx.v : 10/100 Mbps Ethernet MAC transmitter, MII interface.
//   Builds an IEEE 802.3 frame: preamble(7x55) + SFD(D5) + DST + SRC +
//   EtherType + payload (zero-padded to 46B min) + CRC-32 FCS, and drives
//   TXD[3:0]/TX_EN nibble-by-nibble (low nibble first) on TX_CLK.
//   Original implementation; interface/framing per the Ethernet chapter.
//=============================================================================
module eth_tx #(
    parameter [47:0] SRC_MAC   = 48'hAA_BB_CC_DD_EE_FF,
    parameter [47:0] DST_MAC   = 48'hFF_FF_FF_FF_FF_FF,
    parameter [15:0] ETHERTYPE = 16'h0800
)(
    input  wire       clk,            // TX_CLK (25 MHz for 100 Mbps)
    input  wire       reset,
    input  wire       start,          // pulse: begin a frame
    input  wire [7:0] tx_data,        // payload byte
    input  wire       tx_valid,       // payload byte valid
    input  wire       tx_last,        // last payload byte
    output reg        tx_ready,       // MAC consumed tx_data this cycle
    output reg  [3:0] mii_txd,
    output reg        mii_tx_en
);
    localparam [3:0] IDLE=0, PRE=1, SFD=2, DST=3, SRC=4, ETYPE=5,
                     PAY=6, PAD=7, FCS=8, IPG=9;
    reg [3:0]  st;
    reg [5:0]  cnt;          // nibble/byte counter within a field
    reg [31:0] crc;
    reg [7:0]  cur;          // byte being emitted
    reg        hi;           // 0 = low nibble, 1 = high nibble
    reg [6:0]  paylen;       // payload bytes sent (for min-frame pad)
    reg [7:0]  padcnt;
    reg        last_r;     // tx_last latched with its byte

    // CRC-32 (LSB-first, reflected poly 0xEDB88320) over one byte
    function [31:0] crc8; input [31:0] c; input [7:0] d; integer i; reg [31:0] x;
    begin x = c ^ {24'h0, d};
          for (i=0;i<8;i=i+1) x = x[0] ? (x>>1)^32'hEDB88320 : (x>>1);
          crc8 = x; end
    endfunction

    // emit one byte as two nibbles (low first); returns 1 when byte finished
    // handled inline via `hi`.
    wire [31:0] fcs = ~crc;     // transmitted value

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            st<=IDLE; cnt<=0; crc<=32'hFFFFFFFF; cur<=0; hi<=0;
            paylen<=0; padcnt<=0; last_r<=0; mii_txd<=0; mii_tx_en<=0; tx_ready<=0;
        end else begin
            tx_ready <= 1'b0;
            case (st)
            IDLE: begin
                mii_tx_en<=0; mii_txd<=0; hi<=0; cnt<=0;
                crc<=32'hFFFFFFFF; paylen<=0; padcnt<=0;
                if (start) begin st<=PRE; cnt<=0; end
            end
            // ---- preamble: 7 bytes 0x55 = 14 nibbles of 0x5 ----
            PRE: begin
                mii_tx_en<=1; mii_txd<=4'h5;
                if (cnt==13) begin st<=SFD; cnt<=0; end else cnt<=cnt+1;
            end
            // ---- SFD 0xD5: low nibble 0x5 then high 0xD ----
            SFD: begin
                mii_tx_en<=1;
                if (cnt==0) begin mii_txd<=4'h5; cnt<=1; end
                else        begin mii_txd<=4'hD; cnt<=0; st<=DST; hi<=0; cur<=DST_MAC[47:40]; end
            end
            // ---- addressing / type / payload emitted via emit_byte path ----
            DST, SRC, ETYPE, PAY, PAD: begin
                mii_tx_en<=1;
                if (!hi) begin
                    mii_txd <= cur[3:0];          // low nibble
                    hi <= 1'b1;
                end else begin
                    mii_txd <= cur[7:4];          // high nibble
                    hi <= 1'b0;
                    crc <= crc8(crc, cur);        // update CRC after full byte
                    // advance to next byte / field
                    case (st)
                      DST: begin
                             cnt<=cnt+1;
                             case (cnt) 0:cur<=DST_MAC[39:32];1:cur<=DST_MAC[31:24];
                               2:cur<=DST_MAC[23:16];3:cur<=DST_MAC[15:8];4:cur<=DST_MAC[7:0];
                               default: begin st<=SRC; cnt<=0; cur<=SRC_MAC[47:40]; end endcase
                           end
                      SRC: begin
                             cnt<=cnt+1;
                             case (cnt) 0:cur<=SRC_MAC[39:32];1:cur<=SRC_MAC[31:24];
                               2:cur<=SRC_MAC[23:16];3:cur<=SRC_MAC[15:8];4:cur<=SRC_MAC[7:0];
                               default: begin st<=ETYPE; cnt<=0; cur<=ETHERTYPE[15:8]; end endcase
                           end
                      ETYPE: begin
                             if (cnt==0) begin cur<=ETHERTYPE[7:0]; cnt<=1; end
                             else begin st<=PAY; cnt<=0;
                                   if (tx_valid) begin cur<=tx_data; last_r<=tx_last; tx_ready<=1'b1; paylen<=1; end
                                   else cur<=8'h00; end
                           end
                      PAY: begin
                             if (last_r) begin
                                 if (paylen<46) begin st<=PAD; cur<=8'h00; padcnt<=46-paylen; end
                                 else begin st<=FCS; cnt<=0; cur<=fcs[7:0]; end
                             end else if (tx_valid) begin
                                 cur<=tx_data; last_r<=tx_last; tx_ready<=1'b1; paylen<=paylen+1;
                             end else cur<=cur;   // wait (hold) -- stays in PAY, re-emit? simplified: assume streaming
                           end
                      PAD: begin
                             if (padcnt<=1) begin st<=FCS; cnt<=0; cur<=fcs[7:0]; end
                             else begin padcnt<=padcnt-1; cur<=8'h00; end
                           end
                    endcase
                end
            end
            // ---- FCS: 4 bytes, LSB byte first, each low-nibble first; NOT CRC'd ----
            FCS: begin
                mii_tx_en<=1;
                if (!hi) begin
                    case (cnt) 0: mii_txd<=fcs[3:0]; 1: mii_txd<=fcs[11:8];
                               2: mii_txd<=fcs[19:16]; 3: mii_txd<=fcs[27:24]; endcase
                    hi<=1'b1;
                end else begin
                    case (cnt) 0: mii_txd<=fcs[7:4]; 1: mii_txd<=fcs[15:12];
                               2: mii_txd<=fcs[23:20]; 3: mii_txd<=fcs[31:28]; endcase
                    hi<=1'b0;
                    if (cnt==3) begin st<=IPG; cnt<=0; end else cnt<=cnt+1;
                end
            end
            // ---- inter-packet gap ----
            IPG: begin
                mii_tx_en<=0; mii_txd<=0;
                if (cnt==23) begin st<=IDLE; end else cnt<=cnt+1;  // 12 byte times
            end
            default: st<=IDLE;
            endcase
        end
    end
endmodule

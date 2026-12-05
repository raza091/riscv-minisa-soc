`timescale 1ns/1ps
//=============================================================================
// spi_mmio.v : SPI master, memory-mapped on the native single-cycle bus.
//   8-bit, MSB-first, full-duplex, all 4 CPOL/CPHA modes, software chip-select.
//   Original implementation; register interface per the SPI chapter.
//
//   Regs (byte offset):
//     0x00 CONFIG (R/W) bit0=CPOL  bit1=CPHA  bit2=CS_n level driven to pin
//     0x04 TXDATA (W)   write a byte -> start a transfer (ignored while busy)
//     0x08 RXDATA (R)   last received byte
//     0x0C STATUS (R)   bit0=busy  bit1=done (sticky; cleared when TXDATA written)
//
//   CLKS_PER_HALF_BIT = sysclk / (2*SCLK)  (e.g. 50MHz / (2*5MHz) = 5)
//=============================================================================
module spi_mmio #(parameter integer CLKS_PER_HALF_BIT = 5) (
    input  wire        clk_i,
    input  wire        rst_ni,
    // native MMIO slave
    input  wire        req_i,
    input  wire        we_i,
    input  wire [31:0] addr_i,
    input  wire [31:0] wdata_i,
    output reg  [31:0] rdata_o,
    // SPI pins
    output reg         sclk_o,
    output reg         cs_no,
    output reg         mosi_o,
    input  wire        miso_i
);
    reg        cpol, cpha, cs_bit;
    reg        busy, done;
    reg  [7:0] txsh, rxsh, rxdata;
    reg  [4:0] edge_cnt;            // 0..15 SCLK edges (16 = 8 bits)
    reg  [15:0] div;

    wire wr = req_i & we_i;
    wire leading = ~edge_cnt[0];   // even edge = leading, odd = trailing
    wire do_sample = (cpha==1'b0) ?  leading : ~leading;
    wire do_shift  = (cpha==1'b0) ? ~leading :  leading;

    // ---- register reads (async) ----
    always @(*) begin
        case (addr_i[7:0])
            8'h00:   rdata_o = {29'b0, cs_bit, cpha, cpol};
            8'h08:   rdata_o = {24'b0, rxdata};
            8'h0c:   rdata_o = {30'b0, done, busy};
            default: rdata_o = 32'h0;
        endcase
    end

    always @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            cpol<=0; cpha<=0; cs_bit<=1'b1;
            busy<=0; done<=0; txsh<=0; rxsh<=0; rxdata<=0;
            edge_cnt<=0; div<=0; sclk_o<=0; cs_no<=1'b1; mosi_o<=0;
        end else begin
            cs_no <= cs_bit;                 // CS pin follows software bit

            if (!busy) begin
                sclk_o <= cpol;              // idle level
                if (wr) begin
                    case (addr_i[7:0])
                        8'h00: begin cpol<=wdata_i[0]; cpha<=wdata_i[1]; cs_bit<=wdata_i[2]; end
                        8'h04: begin
                            rxsh <= 8'h0; busy <= 1'b1; done <= 1'b0;
                            edge_cnt <= 5'd0; div <= 16'd0; sclk_o <= cpol;
                            if (cpha) begin                // CPHA=1: drive on first leading edge
                                txsh   <= wdata_i[7:0];
                            end else begin                // CPHA=0: pre-drive MSB now
                                mosi_o <= wdata_i[7];
                                txsh   <= {wdata_i[6:0], 1'b0};
                            end
                        end
                        default: ;
                    endcase
                end
            end else begin
                // ---- transfer in progress ----
                if (div == CLKS_PER_HALF_BIT-1) begin
                    div    <= 16'd0;
                    sclk_o <= ~sclk_o;        // generate the edge

                    if (do_sample) rxsh <= {rxsh[6:0], miso_i};
                    if (do_shift)  begin mosi_o <= txsh[7]; txsh <= {txsh[6:0], 1'b0}; end

                    if (edge_cnt == 5'd15) begin
                        busy   <= 1'b0;
                        done   <= 1'b1;
                        rxdata <= do_sample ? {rxsh[6:0], miso_i} : rxsh;
                        sclk_o <= cpol;        // return to idle
                    end
                    edge_cnt <= edge_cnt + 5'd1;
                end else begin
                    div <= div + 16'd1;
                end
            end
        end
    end
endmodule

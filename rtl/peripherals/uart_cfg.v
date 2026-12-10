`timescale 1ns/1ps
//=============================================================================
// uart_cfg : 8N1 UART transmitter with a RUNTIME-configurable baud divisor.
//   0x00 TXDATA (W) : write a byte -> transmit (when not busy)
//   0x04 STATUS (R) : bit0 = busy
//   0x08 BAUDDIV(RW): clk_freq/baud divisor; defaults to CLKS_PER_BIT at reset,
//                     software can change it (takes effect on the next byte).
//=============================================================================
module uart_cfg #(parameter integer CLKS_PER_BIT = 434) (
    input  wire        clk_i,
    input  wire        rst_ni,
    input  wire        req_i,
    input  wire        we_i,
    input  wire [31:0] addr_i,
    input  wire [31:0] wdata_i,
    output reg  [31:0] rdata_o,
    output reg         tx_o
);
    localparam [1:0] S_IDLE=2'd0, S_START=2'd1, S_DATA=2'd2, S_STOP=2'd3;
    reg [1:0]  state;
    reg [15:0] clk_cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  shreg;
    reg [15:0] baud_div;                 // runtime divisor
    wire busy = (state != S_IDLE);
    wire wr   = req_i & we_i;
    wire [15:0] top = (baud_div != 16'd0) ? baud_div - 16'd1 : 16'd0;

    always @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            state<=S_IDLE; tx_o<=1'b1; clk_cnt<=16'd0; bit_idx<=3'd0; shreg<=8'd0;
            baud_div <= CLKS_PER_BIT[15:0];      // power-on default
        end else begin
            if (wr && addr_i[7:0]==8'h08) baud_div <= wdata_i[15:0];   // reconfigure
            case (state)
                S_IDLE: begin
                    tx_o <= 1'b1;
                    if (wr && addr_i[7:0]==8'h00) begin
                        shreg <= wdata_i[7:0]; clk_cnt<=16'd0; state<=S_START;
                    end
                end
                S_START: begin
                    tx_o <= 1'b0;
                    if (clk_cnt==top) begin clk_cnt<=16'd0; bit_idx<=3'd0; state<=S_DATA; end
                    else clk_cnt <= clk_cnt+16'd1;
                end
                S_DATA: begin
                    tx_o <= shreg[bit_idx];
                    if (clk_cnt==top) begin
                        clk_cnt<=16'd0;
                        if (bit_idx==3'd7) state<=S_STOP; else bit_idx<=bit_idx+3'd1;
                    end else clk_cnt <= clk_cnt+16'd1;
                end
                S_STOP: begin
                    tx_o <= 1'b1;
                    if (clk_cnt==top) begin clk_cnt<=16'd0; state<=S_IDLE; end
                    else clk_cnt <= clk_cnt+16'd1;
                end
                default: state <= S_IDLE;
            endcase
        end
    end

    always @(*) begin
        case (addr_i[7:0])
            8'h04:   rdata_o = {31'b0, busy};
            8'h08:   rdata_o = {16'b0, baud_div};
            default: rdata_o = 32'h0;
        endcase
    end
endmodule

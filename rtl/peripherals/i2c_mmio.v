`timescale 1ns/1ps
//=============================================================================
// i2c_mmio.v : I2C master, memory-mapped on the native single-cycle bus.
//   Byte-level command engine (START / WRITE / READ / READ+NACK / STOP).
//   True open-drain: lines are pulled low (oe=1) or released (oe=0); the pad
//   pull-up supplies the high level. Exposed as _o(=0)/_oe/_i for SKY130 pads.
//   Original implementation; protocol & interface per the I2C chapter.
//
//   Regs (byte offset):
//     0x00 CMD(W)  one-hot, self-clearing; busy until the op finishes:
//        bit0 START (emit START, shift out ADDR byte, read ACK)
//        bit1 WRITE (shift out TXDATA, read ACK)
//        bit2 READ  (read a byte; master ACKs)
//        bit3 READn (read a byte; master NACKs -- last byte)
//        bit4 STOP  (emit STOP)
//     0x04 ADDR(W)   address byte = {addr[6:0], rw}
//     0x08 TXDATA(W) byte sent by WRITE
//     0x0C RXDATA(R) byte captured by READ/READn
//     0x10 STATUS(R) bit0 busy  bit1 ack_err(NACK)  bit2 rx_valid
//
//   CLKS_PER_PHASE = sysclk/(4*fSCL): 50MHz/(4*100k)=125 for 100 kbps.
//=============================================================================
module i2c_mmio #(parameter integer CLKS_PER_PHASE = 125) (
    input  wire        clk_i, rst_ni,
    input  wire        req_i, we_i,
    input  wire [31:0] addr_i, wdata_i,
    output reg  [31:0] rdata_o,
    output wire        scl_o,  output reg scl_oe,
    output wire        sda_o,  output reg sda_oe,
    input  wire        sda_i
);
    localparam [2:0] OP_START=3'd1, OP_WRITE=3'd2, OP_READ=3'd3,
                     OP_READN=3'd4, OP_STOP=3'd5;
    localparam [1:0] S_IDLE=2'd0, S_RUN=2'd1, S_DONE=2'd2;

    assign scl_o = 1'b0;                 // pads only ever pull low
    assign sda_o = 1'b0;

    reg [2:0]  op;
    reg [1:0]  state;
    reg [7:0]  addr_byte, tx_byte, rx_byte, shifter;
    reg        busy, ack_err, rx_valid, read_nack;
    reg [3:0]  bitcnt;                   // 1..9 within a byte (9=ACK slot)
    reg        started;                  // START prologue done
    reg [1:0]  phase;
    reg [15:0] pdiv;
    wire       ptick = (pdiv == CLKS_PER_PHASE-1);
    wire       wr    = req_i & we_i;

    always @(*) begin
        case (addr_i[7:0])
            8'h0c:   rdata_o = {24'b0, rx_byte};
            8'h10:   rdata_o = {29'b0, rx_valid, ack_err, busy};
            default: rdata_o = 32'h0;
        endcase
    end

    always @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            op<=0; state<=S_IDLE; addr_byte<=0; tx_byte<=0; rx_byte<=0; shifter<=0;
            busy<=0; ack_err<=0; rx_valid<=0; read_nack<=0; bitcnt<=1; started<=0;
            phase<=0; pdiv<=0; scl_oe<=1'b0; sda_oe<=1'b0;   // released = idle high
        end else begin
            case (state)
            //=================================================================
            S_IDLE: if (wr) begin
                case (addr_i[7:0])
                    8'h04: addr_byte <= wdata_i[7:0];
                    8'h08: tx_byte   <= wdata_i[7:0];
                    8'h00: begin
                        pdiv<=0; phase<=0; bitcnt<=1; started<=0;
                        busy<=1'b1; rx_valid<=1'b0; state<=S_RUN;
                        casez (wdata_i[4:0])
                            5'b????1: begin op<=OP_START; shifter<=addr_byte; end
                            5'b???1?: begin op<=OP_WRITE; shifter<=tx_byte;   end
                            5'b??1??: begin op<=OP_READ;  read_nack<=1'b0;     end
                            5'b?1???: begin op<=OP_READN;  read_nack<=1'b1;    end
                            5'b1????:       op<=OP_STOP;
                            default:  begin busy<=1'b0; state<=S_IDLE;         end
                        endcase
                    end
                    default: ;
                endcase
            end
            //=================================================================
            S_RUN: if (!ptick) pdiv <= pdiv + 16'd1;
                   else begin
                pdiv  <= 16'd0;
                phase <= phase + 2'd1;
                case (op)
                //------------------------------------------------- START prologue
                OP_START: if (!started) begin
                        case (phase)
                            2'd0: begin sda_oe<=1'b0; scl_oe<=1'b0; end // release both (idle high)
                            2'd1:       sda_oe<=1'b1;                   // SDA low, SCL high => START
                            2'd2:       scl_oe<=1'b1;                   // SCL low
                            2'd3:       started<=1'b1;                  // now clock the addr byte
                        endcase
                    end else byte_out();
                //------------------------------------------------- WRITE byte
                OP_WRITE: byte_out();
                //------------------------------------------------- READ byte
                OP_READ, OP_READN: byte_in();
                //------------------------------------------------- STOP
                OP_STOP: case (phase)
                            2'd0: begin sda_oe<=1'b1; scl_oe<=1'b1; end // SDA low, SCL low
                            2'd1:       scl_oe<=1'b0;                   // SCL high
                            2'd2:       sda_oe<=1'b0;                   // SDA high (while SCL high)=>STOP
                            2'd3: begin busy<=1'b0; state<=S_DONE;  end
                         endcase
                default: state<=S_DONE;
                endcase
            end
            //=================================================================
            default: begin state<=S_IDLE; op<=0; end   // S_DONE
            endcase
        end
    end

    // ---- shift one byte OUT (bits 1..8 MSB-first), bit 9 = read slave ACK ----
    task byte_out; begin
        case (phase)
            2'd0: begin scl_oe<=1'b1;                       // SCL low: set up line
                        if (bitcnt==9) sda_oe<=1'b0;         // release for ACK
                        else           sda_oe<=~shifter[7];  // 0->pull low, 1->release
                  end
            2'd1: scl_oe<=1'b0;                             // SCL high
            2'd2: if (bitcnt==9) ack_err <= sda_i;          // sample ACK (0=ack)
            2'd3: begin scl_oe<=1'b1;                        // SCL low; advance
                        if (bitcnt==9) begin busy<=1'b0; state<=S_DONE; end
                        else begin shifter<={shifter[6:0],1'b0}; bitcnt<=bitcnt+1; end
                  end
        endcase
    end endtask

    // ---- shift one byte IN (bits 1..8), bit 9 = master drives ACK/NACK ----
    task byte_in; begin
        case (phase)
            2'd0: begin scl_oe<=1'b1;
                        if (bitcnt==9) sda_oe<=~read_nack;   // ACK=pull low, NACK=release
                        else           sda_oe<=1'b0;          // release to read slave
                  end
            2'd1: scl_oe<=1'b0;
            2'd2: if (bitcnt<=8) rx_byte <= {rx_byte[6:0], sda_i};
            2'd3: begin scl_oe<=1'b1;
                        if (bitcnt==9) begin busy<=1'b0; rx_valid<=1'b1; state<=S_DONE; end
                        else bitcnt<=bitcnt+1;
                  end
        endcase
    end endtask
endmodule

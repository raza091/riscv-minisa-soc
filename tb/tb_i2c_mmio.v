`timescale 1ns/1ps
// I2C master test: a behavioral slave at 0x50. Master writes one byte, then
// reads one byte (slave returns preloaded 0xC3). Checks ACKs and read data.
module tb_i2c_mmio;
  reg clk=0, rst_n=0, req=0, we=0; reg [31:0] addr=0, wdata=0; wire [31:0] rdata;
  wire scl_oe, sda_oe_m; wire sda_o, scl_o;
  // open-drain bus with pull-ups
  wire slv_pull;
  wire scl = scl_oe ? 1'b0 : 1'b1;
  wire sda = (sda_oe_m | slv_pull) ? 1'b0 : 1'b1;

  i2c_mmio #(.CLKS_PER_PHASE(4)) dut(.clk_i(clk),.rst_ni(rst_n),.req_i(req),.we_i(we),
    .addr_i(addr),.wdata_i(wdata),.rdata_o(rdata),
    .scl_o(scl_o),.scl_oe(scl_oe),.sda_o(sda_o),.sda_oe(sda_oe_m),.sda_i(sda));

  always #5 clk=~clk;

  // ---------------- behavioral I2C slave (addr 0x50) ----------------
  localparam SADDR=7'h50;
  reg s_pull=0; assign slv_pull=s_pull;
  reg [3:0] bit_i; reg [7:0] shin, shout; reg rw; reg [7:0] mem=8'hC3;
  integer st; // 0 idle,1 addr,2 ackaddr,3 wdata,4 ackw,5 rdata,6 ackr
  reg [7:0] got_write;

  // START / STOP detection (master drives sda while scl high)
  always @(negedge sda) if (scl && !s_pull) begin st<=1; bit_i<=0; end         // START
  always @(posedge sda) if (scl && !s_pull && st!=0) begin st<=0; s_pull<=0; end// STOP

  // sample on SCL rising; drive on SCL falling
  always @(posedge scl) begin
    case (st)
      1: begin shin<={shin[6:0],sda}; bit_i<=bit_i+1; end   // addr+rw
      3: begin shin<={shin[6:0],sda}; bit_i<=bit_i+1; end   // write data
    endcase
  end
  always @(negedge scl) begin
    case (st)
      1: if (bit_i==8) begin
            rw<=shin[0];
            if (shin[7:1]==SADDR) begin s_pull<=1; st<=2; end  // ACK address
            else st<=0;
         end
      2: begin s_pull<=0;                                   // release after ACK
            if (rw) begin st<=5; shout<=mem; bit_i<=0; s_pull<=~mem[7]; end
            else    begin st<=3; bit_i<=0; end
         end
      3: if (bit_i==8) begin got_write<=shin; s_pull<=1; st<=4; end // ACK write
      4: begin s_pull<=0; st<=3; bit_i<=0; end
      5: begin // output next bit
            bit_i<=bit_i+1;
            if (bit_i<7) begin shout<={shout[6:0],1'b0}; s_pull<=~shout[6]; end
            else begin s_pull<=0; st<=6; end                // release for master ACK
         end
      6: begin st<=0; end                                   // after master ACK/NACK
    endcase
  end

  // ---------------- master bus-funcs ----------------
  task wr(input [31:0] a, input [31:0] d);
    begin @(posedge clk); req<=1; we<=1; addr<=a; wdata<=d; @(posedge clk); req<=0; we<=0; end
  endtask
  task rd(input [31:0] a, output [31:0] d);
    begin @(posedge clk); req<=1; we<=0; addr<=a; @(posedge clk); d=rdata; req<=0; end
  endtask
  reg [31:0] s;
  task cmd(input [31:0] bits); begin   // issue CMD, wait !busy
    wr(32'h00, bits); rd(32'h10,s); while(s[0]) rd(32'h10,s); end
  endtask

  integer errors=0; reg [31:0] rxv, stv;
  initial begin
    repeat(4)@(posedge clk); rst_n<=1; repeat(2)@(posedge clk);
    // ---- WRITE 0xA7 to slave 0x50 ----
    wr(32'h04, {25'b0, SADDR, 1'b0});   // addr byte, rw=0 (write)
    cmd(32'h01);                        // START + addr
    rd(32'h10,stv); if(stv[1]) begin $display("addr NACK (write)"); errors=errors+1; end
    wr(32'h08, 32'hA7);                 // txdata
    cmd(32'h02);                        // WRITE
    rd(32'h10,stv); if(stv[1]) begin $display("data NACK"); errors=errors+1; end
    cmd(32'h10);                        // STOP
    #1 if (got_write!==8'hA7) begin $display("slave stored %02h want A7",got_write); errors=errors+1; end
       else $display("WRITE ok: slave got %02h", got_write);
    // ---- READ from slave 0x50 (expect 0xC3) ----
    wr(32'h04, {25'b0, SADDR, 1'b1});   // addr byte, rw=1 (read)
    cmd(32'h01);                        // START + addr
    rd(32'h10,stv); if(stv[1]) begin $display("addr NACK (read)"); errors=errors+1; end
    cmd(32'h08);                        // READn (read + NACK, last byte)
    rd(32'h0c,rxv);
    if (rxv[7:0]!==8'hC3) begin $display("READ got %02h want C3",rxv[7:0]); errors=errors+1; end
    else $display("READ ok: master got %02h", rxv[7:0]);
    cmd(32'h10);                        // STOP
    $display("");
    if (errors==0) $display("I2C TEST PASS"); else $display("I2C TEST FAIL: %0d err",errors);
    $finish;
  end
  initial begin #500000; $display("TIMEOUT"); $finish; end
endmodule

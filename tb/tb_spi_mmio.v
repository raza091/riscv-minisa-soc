`timescale 1ns/1ps
// Loopback self-test for spi_mmio: miso tied to mosi, so rx must equal tx.
// Exercises all four CPOL/CPHA modes over several bytes.
module tb_spi_mmio;
  reg clk=0, rst_n=0;
  reg req=0, we=0; reg [31:0] addr=0, wdata=0; wire [31:0] rdata;
  wire sclk, cs_n, mosi; wire miso = mosi;   // loopback

  spi_mmio #(.CLKS_PER_HALF_BIT(4)) dut (
    .clk_i(clk), .rst_ni(rst_n), .req_i(req), .we_i(we),
    .addr_i(addr), .wdata_i(wdata), .rdata_o(rdata),
    .sclk_o(sclk), .cs_no(cs_n), .mosi_o(mosi), .miso_i(miso));

  always #5 clk = ~clk;   // 100 MHz

  integer errors = 0;

  task wr(input [31:0] a, input [31:0] d);
    begin @(posedge clk); req<=1; we<=1; addr<=a; wdata<=d;
          @(posedge clk); req<=0; we<=0; end
  endtask

  task rd(input [31:0] a, output [31:0] d);
    begin @(posedge clk); req<=1; we<=0; addr<=a;
          @(posedge clk); d = rdata; req<=0; end
  endtask

  reg [31:0] st, rx;
  integer m, i;
  reg [7:0] test [0:4];

  initial begin
    test[0]=8'hA5; test[1]=8'h3C; test[2]=8'hFF; test[3]=8'h00; test[4]=8'h5A;
    repeat(4) @(posedge clk); rst_n<=1; repeat(2) @(posedge clk);

    for (m=0; m<4; m=m+1) begin         // CPOL/CPHA modes 0..3
      wr(32'h00, {29'b0, 1'b0, m[1], m[0]});  // config: cpol=m[0], cpha=m[1], cs=0
      for (i=0; i<5; i=i+1) begin
        wr(32'h04, test[i]);                  // start transfer
        rd(32'h0c, st);
        while (st[0]) rd(32'h0c, st);         // wait !busy
        rd(32'h08, rx);
        if (rx[7:0] !== test[i]) begin
          $display("  MODE %0d byte %0d: tx=%02h rx=%02h  MISMATCH", m, i, test[i], rx[7:0]);
          errors = errors + 1;
        end else
          $display("  MODE %0d byte %0d: tx=%02h rx=%02h  ok", m, i, test[i], rx[7:0]);
      end
    end

    $display("");
    if (errors==0) $display("SPI LOOPBACK PASS (20/20)");
    else           $display("SPI LOOPBACK FAIL: %0d error(s)", errors);
    $finish;
  end

  initial begin #200000; $display("TIMEOUT"); $finish; end
endmodule

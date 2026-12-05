`timescale 1ns/1ps
module tb_eth_mmio;
  reg clk=0, rst_n=0, req=0, we=0; reg [31:0] addr=0, wdata=0; wire [31:0] rdata;
  reg txclk=0, txrst_n=0; wire [3:0] txd; wire tx_en;

  eth_mmio #(.ABW(6)) dut(.clk_i(clk),.rst_ni(rst_n),.req_i(req),.we_i(we),
    .addr_i(addr),.wdata_i(wdata),.rdata_o(rdata),
    .tx_clk(txclk),.tx_rst_n(txrst_n),.mii_txd(txd),.mii_tx_en(tx_en));

  always #10 clk=~clk;      // 50 MHz CPU
  always #20 txclk=~txclk;  // 25 MHz PHY

  task wr(input [31:0] a, input [31:0] d);
    begin @(posedge clk); req<=1; we<=1; addr<=a; wdata<=d; @(posedge clk); req<=0; we<=0; end
  endtask
  task rd(input [31:0] a, output [31:0] d);
    begin @(posedge clk); req<=1; we<=0; addr<=a; @(posedge clk); d=rdata; req<=0; end
  endtask

  // capture MII on tx_clk
  integer fcnt=0; reg nhi=0; reg [3:0] lob; reg [7:0] frame [0:255];
  always @(posedge txclk) if (tx_en) begin
    if (!nhi) begin lob<=txd; nhi<=1; end
    else begin frame[fcnt]={txd,lob}; fcnt<=fcnt+1; nhi<=0; end
  end

  reg [31:0] s; integer i,fd;
  initial begin
    repeat(3)@(posedge clk); rst_n<=1; txrst_n<=1; repeat(2)@(posedge clk);
    wr(32'h04,32'h1);                 // CLEAR
    wr(32'h00,32'h11); wr(32'h00,32'h22); wr(32'h00,32'h33);
    wr(32'h00,32'h44); wr(32'h00,32'h55);   // 5 payload bytes
    wr(32'h04,32'h2);                 // SEND
    rd(32'h08,s); while(!s[0]) rd(32'h08,s);   // wait busy asserted
    rd(32'h08,s); while(s[0])  rd(32'h08,s);   // wait done
    repeat(4)@(posedge txclk);
    fd=$fopen("/tmp/ethframe2.txt","w");
    for (i=0;i<fcnt;i=i+1) $fwrite(fd,"%02x\n",frame[i]);
    $fclose(fd);
    $display("captured %0d bytes via MMIO", fcnt);
    $finish;
  end
  initial begin #500000; $display("TIMEOUT"); $finish; end
endmodule

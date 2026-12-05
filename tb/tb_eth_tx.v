`timescale 1ns/1ps
module tb_eth_tx;
  reg clk=0, reset=1, start=0, tx_valid=0, tx_last=0; reg [7:0] tx_data;
  wire tx_ready; wire [3:0] txd; wire tx_en;

  eth_tx #(.SRC_MAC(48'h02_00_00_00_00_01), .DST_MAC(48'hFF_FF_FF_FF_FF_FF),
           .ETHERTYPE(16'h0800)) dut(
    .clk(clk), .reset(reset), .start(start), .tx_data(tx_data), .tx_valid(tx_valid),
    .tx_last(tx_last), .tx_ready(tx_ready), .mii_txd(txd), .mii_tx_en(tx_en));

  always #20 clk=~clk;   // 25 MHz

  // payload
  localparam N=4;
  reg [7:0] pay [0:N-1];
  integer p=0;
  initial begin pay[0]=8'hDE; pay[1]=8'hAD; pay[2]=8'hBE; pay[3]=8'hEF; end
  always @(*) begin tx_data=pay[p]; tx_valid=(p<N); tx_last=(p==N-1); end
  always @(posedge clk) if (!reset && tx_ready && p<N) p<=p+1;

  // capture nibbles -> bytes (low nibble first)
  integer fcnt=0; reg nhi=0; reg [3:0] lob; reg [7:0] frame [0:255];
  always @(posedge clk) if (tx_en) begin
    if (!nhi) begin lob<=txd; nhi<=1; end
    else begin frame[fcnt]={txd,lob}; fcnt<=fcnt+1; nhi<=0; end
  end

  integer fd,i;
  initial begin
    repeat(3)@(posedge clk); reset<=0; repeat(2)@(posedge clk);
    @(posedge clk) start<=1; @(posedge clk) start<=0;
    wait(tx_en);                      // frame started
    @(negedge tx_en);                 // frame finished
    repeat(2)@(posedge clk);
    fd=$fopen("/tmp/ethframe.txt","w");
    for (i=0;i<fcnt;i=i+1) $fwrite(fd,"%02x\n",frame[i]);
    $fclose(fd);
    $display("captured %0d frame bytes", fcnt);
    $finish;
  end
  initial begin #200000; $display("TIMEOUT"); $finish; end
endmodule

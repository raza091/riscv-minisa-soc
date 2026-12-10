`timescale 1ns/1ps
module tb_uart_cfg;
  reg clk=0, rst_n=0, req=0, we=0; reg [31:0] addr=0, wdata=0; wire [31:0] rdata; wire tx;
  uart_cfg #(.CLKS_PER_BIT(434)) dut(.clk_i(clk),.rst_ni(rst_n),.req_i(req),.we_i(we),
    .addr_i(addr),.wdata_i(wdata),.rdata_o(rdata),.tx_o(tx));
  always #5 clk=~clk;
  task wr(input [31:0] a,input [31:0] d); begin @(posedge clk);req<=1;we<=1;addr<=a;wdata<=d;@(posedge clk);req<=0;we<=0;end endtask
  integer b; reg [7:0] rx; integer CPB=5;
  initial begin
    repeat(4)@(posedge clk); rst_n<=1; repeat(2)@(posedge clk);
    wr(32'h08, 32'd5);                 // BAUDDIV = 5 (reconfigure baud)
    if (dut.baud_div!==16'd5) $display("FAIL: baud_div not set");
    wr(32'h00, 32'hB7);                // transmit 0xB7
    // decode tx at 5 clks/bit: wait start bit
    @(negedge tx);
    repeat(CPB+CPB/2) @(posedge clk);  // mid of bit0
    for (b=0;b<8;b=b+1) begin rx[b]=tx; repeat(CPB)@(posedge clk); end
    if (rx===8'hB7) $display("UART_CFG PASS: tx=0xB7 at BAUDDIV=5, readback div=%0d", dut.baud_div);
    else            $display("UART_CFG FAIL: got 0x%02h want B7", rx);
    $finish;
  end
  initial begin #20000; $display("TIMEOUT"); $finish; end
endmodule

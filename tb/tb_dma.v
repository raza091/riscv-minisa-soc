`timescale 1ns/1ps
module tb_dma;
  reg clk=0, rst_n=0;
  always #5 clk=~clk;

  // cfg slave drive
  reg        cfg_req=0, cfg_we=0;
  reg [31:0] cfg_addr=0, cfg_wdata=0;
  wire [31:0] cfg_rdata;
  // master
  wire m_active, m_req, m_we; wire [3:0] m_be;
  wire [31:0] m_addr, m_wdata; wire [31:0] m_rdata;

  dma u_dma(.clk_i(clk),.rst_ni(rst_n),
    .cfg_req_i(cfg_req),.cfg_we_i(cfg_we),.cfg_addr_i(cfg_addr),
    .cfg_wdata_i(cfg_wdata),.cfg_rdata_o(cfg_rdata),
    .m_active_o(m_active),.m_req_o(m_req),.m_we_o(m_we),.m_be_o(m_be),
    .m_addr_o(m_addr),.m_wdata_o(m_wdata),.m_rdata_i(m_rdata));

  // 1-cycle sync RAM (mimics posedge dmem); index = addr[11:2]
  reg [31:0] mem [0:1023];
  reg [31:0] rdata_r;
  wire [9:0] idx = m_addr[11:2];
  always @(posedge clk) begin
    if (m_req & ~m_we) rdata_r <= mem[idx];
    if (m_req &  m_we) mem[idx] <= m_wdata;
  end
  assign m_rdata = rdata_r;

  integer i, errs=0;
  task cfg_write(input [31:0] a, input [31:0] d);
    begin @(posedge clk); cfg_req<=1; cfg_we<=1; cfg_addr<=a; cfg_wdata<=d;
          @(posedge clk); cfg_req<=0; cfg_we<=0; end
  endtask
  task run_wait; begin
    @(posedge clk); while (m_active) @(posedge clk); @(posedge clk);
  end endtask

  initial begin
    for (i=0;i<1024;i=i+1) mem[i]=32'h0;
    for (i=0;i<8;i=i+1) mem[i]=32'hA0000000 + i;  // src pattern at idx 0..7
    repeat(3) @(posedge clk); rst_n<=1; @(posedge clk);

    // ---- Test1: ch0 block copy 8 words idx0->idx16 ----
    cfg_write(32'h00,32'h00000000); // SRC
    cfg_write(32'h04,32'h00000040); // DST = idx16
    cfg_write(32'h08,32'd8);        // LEN
    cfg_write(32'h0C,32'h1);        // CTRL start, incr/incr
    run_wait;
    for (i=0;i<8;i=i+1) if (mem[16+i]!==mem[i]) begin
      errs=errs+1; $display("T1 FAIL idx%0d exp %h got %h",i,mem[i],mem[16+i]); end
    $display("T1 block copy done (0x%h..) ", mem[16]);

    // ---- Test2: ch0 fixed-dst stream 4 words -> idx64 ----
    cfg_write(32'h00,32'h00000000); // SRC idx0
    cfg_write(32'h04,32'h00000100); // DST idx64
    cfg_write(32'h08,32'd4);
    cfg_write(32'h0C,32'h5);        // start | dst_fixed(bit2)
    run_wait;
    if (mem[64]!==mem[3]) begin errs=errs+1; $display("T2 FAIL dst=%h exp %h",mem[64],mem[3]); end
    if (mem[65]!==32'h0)  begin errs=errs+1; $display("T2 FAIL idx65 touched %h",mem[65]); end
    $display("T2 fixed-dst stream: mem[64]=%h (expect %h)",mem[64],mem[3]);

    // ---- Test3: ch1 fixed-src 4 words idx5 -> idx80.. ----
    cfg_write(32'h20,32'h00000014); // ch1 SRC = idx5 (0x14)
    cfg_write(32'h24,32'h00000140); // ch1 DST = idx80
    cfg_write(32'h28,32'd4);
    cfg_write(32'h2C,32'h3);        // start | src_fixed(bit1)
    run_wait;
    for (i=0;i<4;i=i+1) if (mem[80+i]!==mem[5]) begin
      errs=errs+1; $display("T3 FAIL idx%0d got %h exp %h",80+i,mem[80+i],mem[5]); end
    $display("T3 fixed-src stream: mem[80..83]=%h %h %h %h (expect %h)",
             mem[80],mem[81],mem[82],mem[83],mem[5]);

    if (errs==0) $display("\n*** DMA ENGINE: ALL PASS ***");
    else         $display("\n*** DMA ENGINE: %0d ERRORS ***",errs);
    $finish;
  end
endmodule

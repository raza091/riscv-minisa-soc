`timescale 1ns/1ps
// Integration: scripted CPU + DMA + real sky130 DMEM + real sa_mmio (MiniSA),
// replicating riscv_minisa_soc's bus arbitration & region decode exactly.
module tb_dma_integ;
  reg clk=0, rst_n=0; always #5 clk=~clk;

  // scripted CPU master
  reg        cpu_req=0, cpu_we=0; reg [3:0] cpu_be=4'hF;
  reg [31:0] cpu_addr=0, cpu_wdata=0;
  // DMA master + cfg
  wire dma_active, dma_req, dma_we; wire [3:0] dma_be;
  wire [31:0] dma_addr, dma_wdata, dma_cfg_rdata;

  // shared bus (identical expressions to the SoC top)
  wire        bus_req   = dma_active ? dma_req   : cpu_req;
  wire        bus_we    = dma_active ? dma_we    : cpu_we;
  wire [3:0]  bus_be    = dma_active ? dma_be    : cpu_be;
  wire [31:0] bus_addr  = dma_active ? dma_addr  : cpu_addr;
  wire [31:0] bus_wdata = dma_active ? dma_wdata : cpu_wdata;
  wire [3:0]  region    = bus_addr[31:28];
  wire sel_ram = (region==4'h0), sel_sa = (region==4'h3), sel_dma=(region==4'h4);
  wire cpu_sel_dma = (cpu_addr[31:28]==4'h4);

  wire [31:0] ram_rdata, sa_rdata;
  wire [31:0] bus_rdata = sel_sa ? sa_rdata : sel_dma ? dma_cfg_rdata : ram_rdata;

  dmem #(.AW(13)) u_dmem(.clk_i(clk),.req_i(bus_req & sel_ram),.we_i(bus_we),
     .be_i(bus_be),.addr_i(bus_addr),.wdata_i(bus_wdata),.rdata_o(ram_rdata));
  sa_mmio u_sa(.clk_i(clk),.rst_ni(rst_n),.req_i(bus_req & sel_sa),.we_i(bus_we),
     .be_i(bus_be),.addr_i(bus_addr),.wdata_i(bus_wdata),.gnt_o(),.rdata_o(sa_rdata));
  dma u_dma(.clk_i(clk),.rst_ni(rst_n),
     .cfg_req_i(cpu_req & cpu_sel_dma),.cfg_we_i(cpu_we),
     .cfg_addr_i(cpu_addr),.cfg_wdata_i(cpu_wdata),.cfg_rdata_o(dma_cfg_rdata),
     .m_active_o(dma_active),.m_req_o(dma_req),.m_we_o(dma_we),.m_be_o(dma_be),
     .m_addr_o(dma_addr),.m_wdata_o(dma_wdata),.m_rdata_i(bus_rdata));

  integer i,errs=0;
  reg [31:0] ref_c [0:15]; reg [31:0] dma_c [0:15];
  reg [31:0] wW [0:3]; reg [31:0] aW [0:3];

  task cpu_write(input [31:0] a,input [31:0] d); begin
    @(posedge clk); cpu_req<=1;cpu_we<=1;cpu_addr<=a;cpu_wdata<=d;
    @(posedge clk); cpu_req<=0;cpu_we<=0; end endtask
  task wait_dma; begin @(posedge clk); while(dma_active) @(posedge clk); @(posedge clk); end endtask
  task rd_sa(input [31:0] a, output [31:0] d); begin cpu_addr=a; #1 d=sa_rdata; end endtask
  task sa_run_wait; integer g; begin
    g=0; cpu_write(32'h30000000,32'h1);  // CTRL start
    for(g=0; g<200; g=g+1) begin cpu_addr=32'h30000004; #1;
      if (sa_rdata[1]) g=1000; @(posedge clk); end
  end endtask

  initial begin
    wW[0]=32'h04030201; wW[1]=32'h08070605; wW[2]=32'h0C0B0A09; wW[3]=32'h100F0E0D;
    aW[0]=32'h14131211; aW[1]=32'h18171615; aW[2]=32'h1C1B1A19; aW[3]=32'h201F1E1D;
    repeat(3) @(posedge clk); rst_n<=1; @(posedge clk);

    // ---- GOLDEN: direct-feed MiniSA (known-good path) ----
    for(i=0;i<4;i=i+1) begin
      cpu_write(32'h30000010+i*4, wW[i]);
      cpu_write(32'h30000020+i*4, aW[i]);
    end
    sa_run_wait;
    for(i=0;i<16;i=i+1) rd_sa(32'h30000040+i*4, ref_c[i]);
    $display("GOLDEN C[0..3] = %0d %0d %0d %0d",
             $signed(ref_c[0]),$signed(ref_c[1]),$signed(ref_c[2]),$signed(ref_c[3]));

    // ---- DMA-FED: stage matrices in DMEM, DMA them into MiniSA ----
    for(i=0;i<4;i=i+1) begin
      cpu_write(32'h00000000+i*4, wW[i]);  // weights buffer in DMEM
      cpu_write(32'h00000020+i*4, aW[i]);  // acts buffer in DMEM
    end
    // DMA ch0: DMEM weights -> MiniSA weight regs
    cpu_write(32'h40000000,32'h00000000); // SRC
    cpu_write(32'h40000004,32'h30000010); // DST = sa weights
    cpu_write(32'h40000008,32'd4);        // LEN
    cpu_write(32'h4000000C,32'h1);        // start
    wait_dma;
    // DMA ch0: DMEM acts -> MiniSA act regs
    cpu_write(32'h40000000,32'h00000020);
    cpu_write(32'h40000004,32'h30000020);
    cpu_write(32'h40000008,32'd4);
    cpu_write(32'h4000000C,32'h1);
    wait_dma;
    sa_run_wait;
    for(i=0;i<16;i=i+1) rd_sa(32'h30000040+i*4, dma_c[i]);
    $display("DMA    C[0..3] = %0d %0d %0d %0d",
             $signed(dma_c[0]),$signed(dma_c[1]),$signed(dma_c[2]),$signed(dma_c[3]));

    for(i=0;i<16;i=i+1) if (dma_c[i]!==ref_c[i]) begin
      errs=errs+1; $display("MISMATCH k%0d golden %0d dma %0d",i,$signed(ref_c[i]),$signed(dma_c[i])); end

    if (errs==0) $display("\n*** DMA->MiniSA INTEGRATION: ALL 16 MATCH GOLDEN ***");
    else         $display("\n*** INTEGRATION: %0d MISMATCHES ***",errs);
    $finish;
  end
endmodule

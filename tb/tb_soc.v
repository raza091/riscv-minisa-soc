`timescale 1ns/1ps
// Full SoC: CPU runs firmware that drives MiniSA, writes C to RAM + flag, then
// streams the 16 results over UART. TB golden-checks the RAM copy (PASS
// criterion) and also decodes + prints the UART byte stream.
module tb_soc;
    localparam integer CPB = 4;          // UART clks-per-bit for fast sim
    reg clk = 1'b0, rst_n = 1'b0;
    wire uart_tx;
    always #5 clk = ~clk;

    // new-peripheral hookups: SPI loopback, I2C idle-high, Ethernet PHY clk
    wire spi_sclk, spi_cs_n, spi_mosi; wire spi_miso = spi_mosi;   // loopback
    wire i2c_scl_o,i2c_scl_oe,i2c_sda_o,i2c_sda_oe;
    wire i2c_scl = i2c_scl_oe ? 1'b0 : 1'b1;
    wire slv_pull;
    wire i2c_sda = (i2c_sda_oe | slv_pull) ? 1'b0 : 1'b1;
    wire i2c_sda_i = i2c_sda;
    reg  eth_tx_clk = 1'b0; always #10 eth_tx_clk = ~eth_tx_clk;      // 50 MHz vs 100 MHz CPU
    wire [3:0] eth_txd; wire eth_tx_en;
    wire uart1_tx;   // UART1 (configurable) output

    riscv_minisa_soc #(.UART_CLKS_PER_BIT(CPB), .SPI_CLKS_PER_HALF(2), .I2C_CLKS_PER_PHASE(2)) dut (
        .clk_i(clk), .rst_ni(rst_n),
        .prog_en_i(1'b0), .prog_we_i(1'b0), .prog_addr_i(32'b0), .prog_data_i(32'b0),
        .uart_tx_o(uart_tx), .uart1_tx_o(uart1_tx),
        .spi_sclk_o(spi_sclk), .spi_cs_no(spi_cs_n), .spi_mosi_o(spi_mosi), .spi_miso_i(spi_miso),
        .i2c_scl_o(i2c_scl_o), .i2c_scl_oe(i2c_scl_oe),
        .i2c_sda_o(i2c_sda_o), .i2c_sda_oe(i2c_sda_oe), .i2c_sda_i(i2c_sda_i),
        .eth_tx_clk_i(eth_tx_clk), .eth_tx_rst_ni(rst_n),
        .eth_mii_txd_o(eth_txd), .eth_mii_tx_en_o(eth_tx_en)
    );

    initial $readmemh("imem.hex", dut.u_imem.u_macro.mem);

    // ---- behavioral I2C slave @0x50: ACK, store write, return 0xC3 ----
    localparam [6:0] SADDR = 7'h50;
    reg s_pull=0; assign slv_pull=s_pull;
    reg [3:0] bit_i; reg [7:0] shin, shout; reg srw; reg [7:0] smem=8'hC3; reg [7:0] s_got;
    integer sst;
    always @(negedge i2c_sda) if (i2c_scl && !s_pull) begin sst<=1; bit_i<=0; end
    always @(posedge i2c_sda) if (i2c_scl && !s_pull && sst!=0) begin sst<=0; s_pull<=0; end
    always @(posedge i2c_scl)
        if (sst==1 || sst==3) begin shin<={shin[6:0],i2c_sda}; bit_i<=bit_i+1; end
    always @(negedge i2c_scl) case (sst)
        1: if (bit_i==8) begin srw<=shin[0];
               if (shin[7:1]==SADDR) begin s_pull<=1; sst<=2; end else sst<=0; end
        2: begin s_pull<=0;
               if (srw) begin sst<=5; shout<=smem; bit_i<=0; s_pull<=~smem[7]; end
               else     begin sst<=3; bit_i<=0; end end
        3: if (bit_i==8) begin s_got<=shin; s_pull<=1; sst<=4; end
        4: begin s_pull<=0; sst<=3; bit_i<=0; end
        5: begin bit_i<=bit_i+1;
               if (bit_i<7) begin shout<={shout[6:0],1'b0}; s_pull<=~shout[6]; end
               else begin s_pull<=0; sst<=6; end end
        6: sst<=0;
    endcase

    // ---- Ethernet frame capture (tx_clk) + CRC recompute ----
    integer fcnt=0; reg encap_hi=0; reg [3:0] enlob; reg [7:0] eframe [0:255];
    always @(posedge eth_tx_clk) if (eth_tx_en) begin
        if (!encap_hi) begin enlob<=eth_txd; encap_hi<=1; end
        else begin eframe[fcnt]={eth_txd,enlob}; fcnt<=fcnt+1; encap_hi<=0; end
    end
    function [31:0] crc8f; input [31:0] c; input [7:0] d; integer n; reg [31:0] x;
      begin x=c^{24'h0,d}; for(n=0;n<8;n=n+1) x=x[0]?(x>>1)^32'hEDB88320:(x>>1); crc8f=x; end
    endfunction

    integer i, j, k, cyc, errors;
    reg signed [7:0]  A [0:3][0:3];
    reg signed [7:0]  B [0:3][0:3];
    reg signed [31:0] C_gold [0:3][0:3];
    reg [31:0] flag, cval;

    // ---- UART RX monitor: decode tx_o, print each byte ----
    integer bcnt;
    reg [7:0] rxb;
    integer b;
    initial begin
        bcnt = 0;
        forever begin
            @(negedge uart_tx);                         // start bit
            repeat (CPB + CPB/2) @(posedge clk);        // to middle of bit0
            for (b = 0; b < 8; b = b + 1) begin
                rxb[b] = uart_tx;
                repeat (CPB) @(posedge clk);
            end
            $display("  [UART] byte %0d = 0x%02h", bcnt, rxb);
            bcnt = bcnt + 1;
        end
    end

    // ---- main check ----
    initial begin
        for (i=0;i<4;i=i+1) for (j=0;j<4;j=j+1) A[i][j] = i*4 + j + 1;
        B[0][0]=1;B[0][1]=1;B[0][2]=0;B[0][3]=0;
        B[1][0]=0;B[1][1]=1;B[1][2]=1;B[1][3]=0;
        B[2][0]=0;B[2][1]=0;B[2][2]=1;B[2][3]=1;
        B[3][0]=1;B[3][1]=0;B[3][2]=0;B[3][3]=1;
        for (i=0;i<4;i=i+1) for (j=0;j<4;j=j+1) begin
            C_gold[i][j]=0;
            for (k=0;k<4;k=k+1) C_gold[i][j]=C_gold[i][j]+A[i][k]*B[k][j];
        end

        rst_n = 1'b0; repeat (5) @(posedge clk); rst_n = 1'b1;

        flag = 32'h0; cyc = 0;
        while (flag !== 32'h00C0FFEE && cyc < 8000) begin
            @(posedge clk);
            flag = dut.u_dmem.u_macro.mem[(32'h0500>>2)];
            cyc = cyc + 1;
        end
        if (flag !== 32'h00C0FFEE) begin
            $display("\n[TB] FAIL: firmware never signalled done (flag=%h, %0d cyc)", flag, cyc);
            $finish;
        end

        errors = 0;
        for (i=0;i<4;i=i+1) for (j=0;j<4;j=j+1) begin
            cval = dut.u_dmem.u_macro.mem[(32'h0400>>2) + (i*4+j)];
            if ($signed(cval) !== C_gold[i][j]) begin
                errors=errors+1;
                $display("  MISMATCH C[%0d][%0d]: soc=%0d golden=%0d", i, j, $signed(cval), C_gold[i][j]);
            end else
                $display("  OK C[%0d][%0d] = %0d", i, j, $signed(cval));
        end
        if (errors==0)
            $display("\n[TB] PASS: CPU drove MiniSA, 16/16 match golden (%0d cycles)", cyc);
        else
            $display("\n[TB] FAIL: %0d mismatch(es)", errors);

        $display("[TB] waiting for UART to stream the 64 result bytes...");
        while (bcnt < 64) @(posedge clk);
        $display("[TB] UART sent all %0d bytes.", bcnt);

        // ---- peripheral through-CPU checks ----
        begin : pcheck
          reg [31:0] p0,p1,crc; integer n2,blen;
          p0 = dut.u_dmem.u_macro.mem[(32'h0540>>2)];
          p1 = dut.u_dmem.u_macro.mem[(32'h0544>>2)];
          if (p0[7:0]===8'hA5) $display("[TB] SPI  PASS (loopback rx=0x%02h)",p0[7:0]);
          else begin $display("[TB] SPI  FAIL rx=0x%02h want A5",p0[7:0]); errors=errors+1; end
          if (p1[7:0]===8'hC3 && p1[8]===1'b0 && s_got===8'h37)
            $display("[TB] I2C  PASS (wrote 0x%02h, read 0x%02h)",s_got,p1[7:0]);
          else begin $display("[TB] I2C  FAIL rd=0x%02h ack=%b slv_got=0x%02h",p1[7:0],p1[8],s_got); errors=errors+1; end
          if (fcnt>=64 && eframe[7]==8'hD5) begin
            crc=32'hFFFFFFFF; blen=fcnt-8-4;
            for(n2=0;n2<blen;n2=n2+1) crc=crc8f(crc,eframe[8+n2]);
            crc=~crc;
            if (crc[7:0]==eframe[fcnt-4] && crc[15:8]==eframe[fcnt-3] &&
                crc[23:16]==eframe[fcnt-2] && crc[31:24]==eframe[fcnt-1] &&
                eframe[22]==8'hDE && (fcnt-8)>=64)
              $display("[TB] ETH  PASS (%0d-byte frame, FCS ok, payload starts DE)",fcnt-8);
            else begin $display("[TB] ETH  FAIL frame=%0dB fcs=%08h",fcnt-8,crc); errors=errors+1; end
          end else begin $display("[TB] ETH  FAIL no frame (fcnt=%0d)",fcnt); errors=errors+1; end
          $display("\n[TB] %s", (errors==0)?"ALL PASS: MiniSA + UART + SPI + I2C + Ethernet":"SOME CHECKS FAILED");
        end
        $finish;
    end
endmodule

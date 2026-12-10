`timescale 1ns/1ps
//=============================================================================
// riscv_minisa_soc : riscv_2s_core + async IMEM/DMEM + MiniSA + UART
// dmem map: 0x0 RAM | 0x1 UART | 0x3 MiniSA | 0x5 SPI | 0x6 I2C | 0x7 Ethernet
//=============================================================================
module riscv_minisa_soc #(
    parameter integer UART_CLKS_PER_BIT  = 434, // dedicated UART0: 50MHz/115200
    parameter integer UART1_CLKS_PER_BIT = 434, // configurable UART1 power-on default
    parameter integer SPI_CLKS_PER_HALF = 5,    // 5 MHz SCLK on 50 MHz
    parameter integer I2C_CLKS_PER_PHASE = 125  // 100 kbps on 50 MHz
)(
    input  wire clk_i,
    input  wire rst_ni,
    // firmware load port (drive from a bootloader/debug port; held 0 in normal run)
    input  wire        prog_en_i,
    input  wire        prog_we_i,
    input  wire [31:0] prog_addr_i,
    input  wire [31:0] prog_data_i,
    output wire uart_tx_o,      // UART0 (dedicated)
    output wire uart1_tx_o,     // UART1 (runtime-configurable baud)
    // SPI master pins
    output wire spi_sclk_o,
    output wire spi_cs_no,
    output wire spi_mosi_o,
    input  wire spi_miso_i,
    // I2C master pins (open-drain: *_o always 0, pad pulls low when *_oe=1)
    output wire i2c_scl_o,  output wire i2c_scl_oe,
    output wire i2c_sda_o,  output wire i2c_sda_oe,
    input  wire i2c_sda_i,
    // Ethernet MII transmit (PHY clock domain)
    input  wire eth_tx_clk_i,
    input  wire eth_tx_rst_ni,
    output wire [3:0] eth_mii_txd_o,
    output wire       eth_mii_tx_en_o
);
    wire        imem_req;
    wire [31:0] imem_addr, imem_rdata;
    // CPU bus-master outputs (pre-arbitration)
    wire        cpu_req, cpu_we;
    wire [3:0]  cpu_be;
    wire [31:0] cpu_addr, cpu_wdata;
    // shared data bus (driven by CPU, or by DMA while it owns the bus)
    wire        dmem_req, dmem_we;
    wire [3:0]  dmem_be;
    wire [31:0] dmem_addr, dmem_wdata, dmem_rdata;
    // DMA master outputs + handoff
    wire        dma_active, dma_req, dma_we;
    wire [3:0]  dma_be;
    wire [31:0] dma_addr, dma_wdata, dma_cfg_rdata;

    riscv_2s_top u_cpu (
        .clk_i(clk_i), .rst_ni(rst_ni),
        .imem_req_o(imem_req), .imem_addr_o(imem_addr),
        .imem_gnt_i(1'b1),     .imem_rdata_i(imem_rdata),
        .dmem_req_o(cpu_req), .dmem_we_o(cpu_we), .dmem_be_o(cpu_be),
        .dmem_addr_o(cpu_addr), .dmem_wdata_o(cpu_wdata),
        .dmem_gnt_i(1'b1),     .dmem_rdata_i(dmem_rdata),
        .dma_stall_i(dma_active)
    );

    // Bus arbitration: DMA owns the bus while active; the core is stalled.
    assign dmem_req   = dma_active ? dma_req   : cpu_req;
    assign dmem_we    = dma_active ? dma_we    : cpu_we;
    assign dmem_be    = dma_active ? dma_be    : cpu_be;
    assign dmem_addr  = dma_active ? dma_addr  : cpu_addr;
    assign dmem_wdata = dma_active ? dma_wdata : cpu_wdata;

    imem #(.AW(12)) u_imem (
        .clk_i(clk_i),
        .prog_en_i(prog_en_i), .prog_we_i(prog_we_i),
        .prog_addr_i(prog_addr_i), .prog_data_i(prog_data_i),
        .addr_i(imem_addr), .rdata_o(imem_rdata));

    wire [3:0] region = dmem_addr[31:28];
    wire sel_ram  = (region == 4'h0);
    wire sel_uart = (region == 4'h1);
    wire sel_uart1= (region == 4'h2);
    wire sel_sa   = (region == 4'h3);
    wire sel_dma  = (region == 4'h4);
    wire cpu_sel_dma = (cpu_addr[31:28] == 4'h4);  // CPU-side config access
    wire sel_spi  = (region == 4'h5);
    wire sel_i2c  = (region == 4'h6);
    wire sel_eth  = (region == 4'h7);

    wire [31:0] ram_rdata;
    dmem #(.AW(13)) u_dmem (
        .clk_i(clk_i), .req_i(dmem_req & sel_ram), .we_i(dmem_we), .be_i(dmem_be),
        .addr_i(dmem_addr), .wdata_i(dmem_wdata), .rdata_o(ram_rdata)
    );

    wire [31:0] uart_rdata;
    uart_tx #(.CLKS_PER_BIT(UART_CLKS_PER_BIT)) u_uart (
        .clk_i(clk_i), .rst_ni(rst_ni),
        .req_i(dmem_req & sel_uart), .we_i(dmem_we),
        .addr_i(dmem_addr), .wdata_i(dmem_wdata),
        .rdata_o(uart_rdata), .tx_o(uart_tx_o)
    );

    wire [31:0] uart1_rdata;
    uart_cfg #(.CLKS_PER_BIT(UART1_CLKS_PER_BIT)) u_uart1 (
        .clk_i(clk_i), .rst_ni(rst_ni),
        .req_i(dmem_req & sel_uart1), .we_i(dmem_we),
        .addr_i(dmem_addr), .wdata_i(dmem_wdata),
        .rdata_o(uart1_rdata), .tx_o(uart1_tx_o)
    );

    wire [31:0] sa_rdata;
    sa_mmio u_sa (
        .clk_i(clk_i), .rst_ni(rst_ni),
        .req_i(dmem_req & sel_sa), .we_i(dmem_we), .be_i(dmem_be),
        .addr_i(dmem_addr), .wdata_i(dmem_wdata),
        .gnt_o(), .rdata_o(sa_rdata)
    );

    wire [31:0] spi_rdata;
    spi_mmio #(.CLKS_PER_HALF_BIT(SPI_CLKS_PER_HALF)) u_spi (
        .clk_i(clk_i), .rst_ni(rst_ni),
        .req_i(dmem_req & sel_spi), .we_i(dmem_we),
        .addr_i(dmem_addr), .wdata_i(dmem_wdata), .rdata_o(spi_rdata),
        .sclk_o(spi_sclk_o), .cs_no(spi_cs_no), .mosi_o(spi_mosi_o), .miso_i(spi_miso_i)
    );

    wire [31:0] i2c_rdata;
    i2c_mmio #(.CLKS_PER_PHASE(I2C_CLKS_PER_PHASE)) u_i2c (
        .clk_i(clk_i), .rst_ni(rst_ni),
        .req_i(dmem_req & sel_i2c), .we_i(dmem_we),
        .addr_i(dmem_addr), .wdata_i(dmem_wdata), .rdata_o(i2c_rdata),
        .scl_o(i2c_scl_o), .scl_oe(i2c_scl_oe),
        .sda_o(i2c_sda_o), .sda_oe(i2c_sda_oe), .sda_i(i2c_sda_i)
    );

    wire [31:0] eth_rdata;
    eth_mmio #(.ABW(6)) u_eth (
        .clk_i(clk_i), .rst_ni(rst_ni),
        .req_i(dmem_req & sel_eth), .we_i(dmem_we),
        .addr_i(dmem_addr), .wdata_i(dmem_wdata), .rdata_o(eth_rdata),
        .tx_clk(eth_tx_clk_i), .tx_rst_n(eth_tx_rst_ni),
        .mii_txd(eth_mii_txd_o), .mii_tx_en(eth_mii_tx_en_o)
    );

    // DMA: config slave on the CPU side, bus master onto the shared bus.
    dma u_dma (
        .clk_i(clk_i), .rst_ni(rst_ni),
        .cfg_req_i(cpu_req & cpu_sel_dma), .cfg_we_i(cpu_we),
        .cfg_addr_i(cpu_addr), .cfg_wdata_i(cpu_wdata),
        .cfg_rdata_o(dma_cfg_rdata),
        .m_active_o(dma_active),
        .m_req_o(dma_req), .m_we_o(dma_we), .m_be_o(dma_be),
        .m_addr_o(dma_addr), .m_wdata_o(dma_wdata),
        .m_rdata_i(dmem_rdata)
    );

    assign dmem_rdata = sel_sa   ? sa_rdata   :
                        sel_uart ? uart_rdata :
                        sel_uart1? uart1_rdata:
                        sel_dma  ? dma_cfg_rdata :
                        sel_spi  ? spi_rdata  :
                        sel_i2c  ? i2c_rdata  :
                        sel_eth  ? eth_rdata  :
                                   ram_rdata;
endmodule

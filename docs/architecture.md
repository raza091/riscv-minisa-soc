# Architecture

## Overview
`riscv_minisa_soc` is a small SoC that pairs a 2-stage RV32I core with an INT8
systolic-array matrix accelerator (MiniSA) and a set of memory-mapped
peripherals, targeting the open-source SkyWater **SKY130** PDK.

## Block diagram

```mermaid
flowchart LR
    subgraph SoC[riscv_minisa_soc]
        CPU[riscv_2s_core<br/>RV32I, 2-stage]
        IMEM[(IMEM<br/>1 KB SRAM macro)]
        DMEM[(DMEM<br/>2 KB SRAM macro)]
        BUS{{native single-cycle bus<br/>region = addr 31:28}}
        MiniSA[MiniSA<br/>4x4 INT8 systolic array]
        UART0[UART0 TX<br/>fixed baud]
        UART1[UART1 TX<br/>runtime baud]
        SPI[SPI master]
        I2C[I2C master]
        ETH[Ethernet MII TX MAC<br/>+ CRC-32]
        DMA[DMA engine<br/>planned]
        CPU --- IMEM
        CPU --- BUS
        BUS --- DMEM
        BUS --- MiniSA
        BUS --- UART0
        BUS --- UART1
        BUS --- SPI
        BUS --- I2C
        BUS --- ETH
        DMA -. master via CPU/DMA arbiter .-> BUS
        BUS -. "ctrl/status @0x4" .-> DMA
    end
    ETH -. tx_clk .- PHY[(Ethernet PHY)]
    classDef planned stroke-dasharray:5 5,fill:#f6f6f6,color:#555;
    class DMA planned;
```

> Solid blocks are implemented today; the dashed **DMA engine** is the next
> stage. Adding a DMA master means inserting a small CPU/DMA arbiter in front
> of the single-cycle bus (the core currently drives the bus directly).

## Memory map (region = top nibble of the data address)
| Region | Base         | Block                      |
|--------|--------------|----------------------------|
| 0x0    | 0x0000_0000  | Data RAM                   |
| 0x1    | 0x1000_0000  | UART0 TX (fixed baud)      |
| 0x2    | 0x2000_0000  | UART1 TX (runtime baud)    |
| 0x3    | 0x3000_0000  | MiniSA                     |
| 0x4    | 0x4000_0000  | DMA engine (planned)       |
| 0x5    | 0x5000_0000  | SPI master                 |
| 0x6    | 0x6000_0000  | I2C master                 |
| 0x7    | 0x7000_0000  | Ethernet MAC               |

Instruction memory is a separate Harvard-style fetch port (own 1 KB SRAM macro).

## Memories
Both memories use sky130 OpenRAM SRAM macros (`sky130_sram_1kbyte_1rw1r_32x256_8`
for IMEM, `sky130_sram_2kbyte_1rw1r_32x512_8` for DMEM). Both macros are
synchronous. IMEM is clocked on the inverted system clock (`~clk`) so a fetch
resolves within the half-cycle and presents as an async read to the core. DMEM
is clocked on the normal edge (full-cycle write); the core absorbs the one-cycle
read latency with a single load stall. This moved the critical path off the
memory write and lifted the achievable frequency (see Clocking).
`rtl/mem/sky130_sram_models.v` is a behavioral model for simulation only;
synthesis binds the real macro `.lib`.

## Clocking
- `clk_i` — system clock (50 MHz first target; meets timing to ~91 MHz in
  synthesis at the SS corner with 0 violations after the full-cycle DMEM change).
- `eth_tx_clk_i` — MII TX_CLK sourced by the external PHY (25 MHz for 100 Mbps),
  a separate asynchronous domain; the Ethernet block has a dual-clock frame
  buffer with CDC between the CPU clock and TX_CLK.

## Peripheral register maps
See each peripheral header in `rtl/peripherals/`. All are native single-cycle
MMIO slaves (gnt = req, registered writes, combinational reads). The SPI and I2C
bit rates are set by integer dividers from the system clock (no PLL needed).

# Architecture

## Overview
`riscv_minisa_soc` is a small SoC that pairs a 2-stage RV32I core with an INT8
systolic-array matrix accelerator (MiniSA) and a set of memory-mapped
peripherals, targeting the open-source SkyWater **SKY130** PDK.

## Block diagram

```mermaid
flowchart LR
    subgraph SoC[riscv_minisa_soc]
        CPU[riscv_2s_core\nRV32I, 2-stage]
        IMEM[(IMEM\n1 KB SRAM macro)]
        DMEM[(DMEM\n2 KB SRAM macro)]
        BUS{{native single-cycle bus\nregion = addr[31:28]}}
        MiniSA[MiniSA\n4x4 INT8 systolic array]
        UART[UART TX]
        SPI[SPI master]
        I2C[I2C master]
        ETH[Ethernet MII TX MAC\n+ CRC-32]
        CPU --- IMEM
        CPU --- BUS
        BUS --- DMEM
        BUS --- MiniSA
        BUS --- UART
        BUS --- SPI
        BUS --- I2C
        BUS --- ETH
    end
    ETH -. tx_clk .- PHY[(Ethernet PHY)]
```

## Memory map (region = top nibble of the data address)
| Region | Base         | Block        |
|--------|--------------|--------------|
| 0x0    | 0x0000_0000  | Data RAM     |
| 0x1    | 0x1000_0000  | UART TX      |
| 0x3    | 0x3000_0000  | MiniSA       |
| 0x5    | 0x5000_0000  | SPI master   |
| 0x6    | 0x6000_0000  | I2C master   |
| 0x7    | 0x7000_0000  | Ethernet MAC |

Instruction memory is a separate Harvard-style fetch port (own 1 KB SRAM macro).

## Memories
Both memories use sky130 OpenRAM SRAM macros (`sky130_sram_1kbyte_1rw1r_32x256_8`
for IMEM, `sky130_sram_2kbyte_1rw1r_32x512_8` for DMEM). The macros are
synchronous; they are clocked on the inverted system clock (`~clk`) so the read
resolves within the half-cycle and presents as an async read to the core — no
pipeline changes. `rtl/mem/sky130_sram_models.v` is a behavioral model for
simulation only; synthesis binds the real macro `.lib`.

## Clocking
- `clk_i` — system clock (50 MHz first target).
- `eth_tx_clk_i` — MII TX_CLK sourced by the external PHY (25 MHz for 100 Mbps),
  a separate asynchronous domain; the Ethernet block has a dual-clock frame
  buffer with CDC between the CPU clock and TX_CLK.

## Peripheral register maps
See each peripheral header in `rtl/peripherals/`. All are native single-cycle
MMIO slaves (gnt = req, registered writes, combinational reads). The SPI and I2C
bit rates are set by integer dividers from the system clock (no PLL needed).

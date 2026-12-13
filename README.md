# riscv-minisa-soc

An open-source **RISC-V SoC with an INT8 systolic-array AI accelerator**, taken
from RTL through logic synthesis and gate-level verification on the open
**SkyWater SKY130** process.

A custom RV32I core hosts **MiniSA** - a 4×4 INT8 weight-stationary systolic
array for GEMM/matmul - alongside UART (×2), SPI, I²C and an Ethernet MII
transmit MAC, integrated on a memory-mapped bus with SKY130 SRAM macros for
instruction/data memory.

![status](https://img.shields.io/badge/flow-RTL--to--GDS%20(P%26R%20complete)-brightgreen)
![pdk](https://img.shields.io/badge/PDK-SkyWater%20SKY130-blue)
![fmax](https://img.shields.io/badge/fmax-~91%20MHz%20(SS)-orange)
![timing](https://img.shields.io/badge/setup%20%26%20hold-met-success)
![drc](https://img.shields.io/badge/route%20DRC-0-success)
![license](https://img.shields.io/badge/license-MIT-lightgrey)

## Highlights
- **RV32I 2-stage core** (own design) as the control host.
- **MiniSA** - 4×4 INT8 weight-stationary systolic array, INT8→INT32 GEMM, start/busy/done handshake.
- **Peripherals (original RTL):** dedicated UART, a second **runtime-baud-configurable UART**, SPI master (4 CPOL/CPHA modes), I²C master (byte-level command engine), Ethernet 10/100 MII transmit MAC with hardware CRC-32 and a dual-clock CDC frame buffer.
- **SKY130 SRAM macros** for IMEM/DMEM, with a **full-cycle synchronous memory interface** (1-cycle load stall) — closes timing with margin.
- **DMA engine** - 2-channel, descriptor-programmed block mover (memory↔memory, memory↔peripheral stream, and MiniSA feed/result), with a CPU-stall bus handoff so the core yields the single-cycle bus during a transfer.
- **Verified:** full-SoC RTL sim (CPU drives MiniSA, result checked vs a golden model; every peripheral exercised through the CPU), a **DMA→MiniSA** check (DMA feeds the array from DMEM and the result matches the golden), and **post-synthesis gate-level sim** on the mapped netlist.

## Block diagram
```mermaid
flowchart LR
    CPU[RV32I core<br/>2-stage] --- IMEM[(IMEM 1KB<br/>SRAM macro)]
    CPU --- BUS{{MMIO bus}}
    BUS --- DMEM[(DMEM 2KB<br/>SRAM macro)]
    BUS --- MiniSA[MiniSA<br/>4x4 INT8 array]
    BUS --- UART0[UART0<br/>dedicated]
    BUS --- UART1[UART1<br/>configurable]
    BUS --- SPI[SPI]
    BUS --- I2C[I2C]
    BUS --- ETH[Ethernet<br/>MII TX + CRC32]
    DMA[DMA<br/>2-ch block + feed] -. master .- BUS
    ETH -. tx_clk .- PHY[(PHY)]
```

## Memory map (region = top nibble of the data address)
| Region | Block | | Region | Block |
|--------|-------|-|--------|-------|
| 0x0 | Data RAM | | 0x5 | SPI master |
| 0x1 | UART0 (dedicated) | | 0x6 | I2C master |
| 0x2 | UART1 (configurable baud) | | 0x7 | Ethernet MAC |
| 0x3 | MiniSA | | 0x4 | DMA (2-channel) |

## Results (SKY130, Genus, SS 100 °C / 1.60 V corner)
| Metric | Value |
|---|---|
| Functional (RTL) | MiniSA 16/16 vs golden; DMA→MiniSA matches golden; UART×2 / SPI / I²C / Ethernet all pass |
| Post-synthesis gate sim | passes on the mapped netlist |
| Timing (with DMA, full-cycle memory) | **meets at 91 MHz, 0 violations** |
| Flip-flops | ~3,408 (logic, incl. DMA; memories are SRAM macros) |
| Std-cell area | ~0.67 mm² (+ two SRAM macros) |

> Moving memory from flip-flops to SRAM macros cut area ~3.5 mm² → ~0.65 mm².
> Switching the data memory from a half-cycle (negedge) to a full-cycle
> synchronous interface lifted fmax from ~50 MHz to ~91 MHz. The limiter at
> 91 MHz is the decode/dispatch path (reg2reg), not the memory.
>
> Adding the 2-channel DMA cost zero frequency — still ~91 MHz at 0 violations,
> for +328 flops and ~+2.7% area. The DMA is not on the critical path.

## Physical design (Innovus, SKY130 — RTL-to-GDS)

Block-level place & route in Cadence Innovus: floorplan → macro placement →
power plan → placement → CTS → detailed route → post-route optimization →
fillers, under a two-corner MMMC setup (**SS 100 °C / 1.60 V** for setup,
**FF −40 °C / 1.95 V** for hold).

| | |
|---|---|
| ![routed SoC](docs/images/layout_full.png) | ![routing detail](docs/images/layout_detail.png) |
| **Fully routed SoC** — two SRAM macros (IMEM top, DMEM bottom), logic + power grid | **Detail** — std-cell rows, signal routing and power stripes over the macros |

| Metric | Value |
|---|---|
| Core size | 900 × 1300 µm |
| Instances | ~19.8k std cells + 2 SRAM macros, ~20.6k nets |
| Clock domains | 2 — `sys_clk` (core/MiniSA) and `eth_clk` (Ethernet) |
| **Setup** (post-route, SS, reg2reg) | **met** (WNS ≈ +0.006 ns @ 11 ns) |
| **Hold** (post-route, FF, reg2reg) | **met** (WNS ≈ +0.141 ns) |
| CTS skew | `sys_clk` ≈ 0.32 ns (target 0.346), `eth_clk` ≈ 0.02 ns |
| Power grid | met4 core ring + met5 stripes — **0 PG shorts** |
| Routing | detailed route, **0 DRC** (all layers), ~0.83 m total wirelength |

> Power/ground routed on **met5** stripes above the macros' top metal so the
> grid never shorts the SRAM pins. Setup was recovered from the floorplan's
> long interconnect by post-route optimization; hold was clean throughout.
> Parasitics are LEF-estimated (no commercial QRC/cap table for SKY130 in this
> flow), so post-route timing is extraction-estimate-grade, not silicon signoff.

## Repository layout
```
rtl/  core/ minisa/ peripherals/ mem/ + riscv_minisa_soc.sv
fw/   bare-metal firmware (crt0.S, main.c, link.ld, build.sh) -> imem.hex
tb/   full-SoC + per-peripheral testbenches, gate-sim helpers
syn/  Cadence Genus flow (variables/constraints/reports/SDC)
innovus/ Cadence Innovus block-level P&R flow — staged tcl (import → floorplan →
         power → place → CTS → route → post-route opt → fillers → signoff), MMMC
sim/  RTL and gate-level run scripts
docs/ architecture notes + layout images
```

## Quick start
```bash
cd fw && ./build.sh && cd ..          # firmware -> fw/imem.hex
./sim/run_rtl.sh                       # full-SoC RTL simulation

export SKY130_LIBS_REF=/path/to/sky130A/libs.ref
cd syn && CLK_NS=11 ./run_genus.bash   # synthesize (sweep fmax via CLK_NS)
```

## Requirements
- RISC-V bare-metal toolchain (`riscv64-unknown-elf-gcc`).
- Simulator: Icarus Verilog (RTL) and/or Cadence Xcelium.
- Synthesis: Cadence Genus. PDK: SkyWater SKY130 (`sky130_fd_sc_hd` + `sky130_sram_macros`).

## Status & roadmap
- [x] RTL + full-SoC functional verification (golden-model checked)
- [x] Logic synthesis on SKY130 (SS corner, SRAM macros)
- [x] Post-synthesis gate-level simulation
- [x] Full-cycle synchronous memory — fmax ~50 → ~91 MHz
- [x] DMA engine — 2-channel block mover + MiniSA feed (CPU-stall handoff)
- [x] **Physical design (Innovus)** — floorplan, macro placement, power grid (0 PG shorts), CTS (2 clock domains), detailed route (0 DRC), post-route opt (setup & hold met)
- [ ] Signoff — GDS stream-out, LVS, QRC-accurate extraction, I/O pad ring
- [ ] UVM verification environment & coverage closure

## Notes
- SPI/I²C/Ethernet/UART peripherals are **original RTL**, free to reuse under MIT.
- No PDK files or proprietary tool scripts are included; the flow reads the PDK
  from `$SKY130_LIBS_REF` at runtime. SKY130 is referenced by name only.

## License
MIT — © 2026 Ali Raza Tariq.

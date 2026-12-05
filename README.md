# riscv-minisa-soc

A small open-source **RISC-V SoC with an INT8 systolic-array AI accelerator**,
taken from RTL through logic synthesis and gate-level verification on the
open **SkyWater SKY130** process.

A custom RV32I core hosts **MiniSA**, a 4×4 INT8 weight-stationary systolic
array for GEMM/matmul, alongside UART, SPI, I²C and an Ethernet MII transmit MAC
- all integrated on a simple memory-mapped bus and verified end to end.

![status](https://img.shields.io/badge/stage-synthesis%20%2B%20gate%20sim-green)
![pdk](https://img.shields.io/badge/PDK-SkyWater%20SKY130-blue)
![license](https://img.shields.io/badge/license-MIT-lightgrey)

## Highlights
- **RV32I 2-stage core** (own design) as the control host.
- **MiniSA** - 4×4 INT8 weight-stationary systolic array, INT8→INT32 GEMM, with a start/busy/done handshake.
- **Peripherals (original RTL):** UART TX, SPI master (4 CPOL/CPHA modes), I²C master (byte-level command engine), Ethernet 10/100 MII transmit MAC with hardware CRC-32 FCS and a dual-clock CDC frame buffer.
- **sky130 SRAM macros** for instruction/data memory (synchronous macro made to look async via inverted-clock access - no pipeline changes).
- **Verified:** full-SoC RTL sim (CPU drives MiniSA, result checked against a golden model; every peripheral exercised through the CPU) and **post-synthesis gate-level sim** on the mapped netlist.

## Block diagram
```mermaid
flowchart LR
    CPU[RV32I core\n2-stage] --- IMEM[(IMEM 1KB\nSRAM macro)]
    CPU --- BUS{{MMIO bus}}
    BUS --- DMEM[(DMEM 2KB\nSRAM macro)]
    BUS --- MiniSA[MiniSA\n4x4 INT8 array]
    BUS --- UART[UART]
    BUS --- SPI[SPI]
    BUS --- I2C[I2C]
    BUS --- ETH[Ethernet\nMII TX + CRC32]
    ETH -. tx_clk .- PHY[(PHY)]
```

## Results
| Metric | Value |
|---|---|
| Functional (RTL) | MiniSA 16/16 vs golden model + SPI / I²C / Ethernet / UART all pass |
| Synthesis corner | sky130_fd_sc_hd SS (100 °C, 1.60 V) |
| Timing @ 50 MHz | all paths met, 0 violations |
| Flip-flops | ~3,000 (logic; memories are SRAM macros) |
| Std-cell area | ~0.64 mm² (+ two SRAM macros) |
| Post-synthesis gate sim | passes on the mapped netlist |

> Earlier flop-based memory synthesized to ~101k flops / 3.5 mm²; moving to SRAM
> macros cut that to ~3k flops / 0.64 mm².

## Repository layout
```
rtl/
  core/          RV32I 2-stage core
  minisa/        4x4 INT8 systolic array accelerator
  peripherals/   uart_tx, spi_mmio, i2c_mmio, eth_tx, eth_mmio
  mem/           imem/dmem SRAM-macro wrappers + behavioral macro model (sim)
  riscv_minisa_soc.sv   top level
fw/              bare-metal firmware (crt0.S, main.c, link.ld, build.sh) -> imem.hex
tb/              testbenches (full SoC + per-peripheral) and gate-sim helpers
syn/             Cadence Genus synthesis flow (variables / constraints / reports / SDC)
sim/             run scripts (RTL and gate-level)
docs/            architecture notes
```

## Quick start

### 1. Simulate (RTL)
Icarus Verilog or Cadence xrun:
```bash
cd fw && ./build.sh && cd ..      # build firmware -> fw/imem.hex
./sim/run_rtl.sh                   # full-SoC RTL simulation
```

### 2. Synthesize (Cadence Genus + SKY130)
Requires the SKY130 PDK (e.g. via the `ciel`/`volare` package manager) and sets
`SKY130_LIBS_REF` to its `libs.ref`:
```bash
export SKY130_LIBS_REF=/path/to/sky130A/libs.ref
cd syn && ./run_genus.bash          # outputs in syn/verN/outputs/
```

### 3. Gate-level sim (post-synthesis)
```bash
export SKY130_LIBS_REF=/path/to/sky130A/libs.ref
NETLIST=syn/verN/outputs/riscv_minisa_soc_final.v ./sim/run_gate.sh
```

## Requirements
- RISC-V bare-metal toolchain (`riscv64-unknown-elf-gcc`) for the firmware.
- Simulator: Icarus Verilog (RTL) and/or Cadence Xcelium (`xrun`).
- Synthesis: Cadence Genus. P&R (not in this repo yet): Cadence Innovus.
- PDK: SkyWater **SKY130** (`sky130_fd_sc_hd` standard cells + `sky130_sram_macros`), open-source.

## Status & roadmap
- [x] RTL + full-SoC functional verification (golden-model checked)
- [x] Logic synthesis on SKY130 (SS corner, SRAM macros, timing met @ 50 MHz)
- [x] Post-synthesis gate-level simulation
- [ ] Physical design - I/O pad ring, floorplan/macro placement, CTS, route (Innovus)
- [ ] Signoff - post-route STA (SDF), LVS/DRC, GDS
- [ ] UVM verification environment & coverage closure

## Notes
- The SPI/I²C/Ethernet peripherals are **original RTL** implementing the standard
  protocols - not copied from any textbook — and are free to reuse under MIT.
- No PDK files, vendor libraries, or proprietary tool scripts are included; the
  flow reads the PDK from `$SKY130_LIBS_REF` at runtime. SKY130 is referenced by
  name only.

## License
MIT — see [LICENSE](LICENSE). © 2026 Ali Raza Tariq.

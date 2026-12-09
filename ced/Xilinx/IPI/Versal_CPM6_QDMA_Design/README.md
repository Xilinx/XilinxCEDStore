# Versal_CPM6_QDMA_Design

## Introduction

| Item | Summary |
|---|---|
| **Primary Purpose** | Demonstrates the CPM6 QDMA IP core (`cpm6_qdma_v1_0`) -- a multi-queue, context-based DMA IP built in PL fabric on top of the CPM6 hard IP's DMA Bridge interface -- with H2C/C2H descriptor-ring traffic |
| **Configurations** | CPM6 Controller 1, Memory Mapped (`ctrl1/`) or Streaming (`ctrl1_st/`) DMA |
| **Example Type** | IP Example Design (CED) |
| **Target Audience** | Verification/FPGA engineers validating the CPM6 QDMA IP core's multi-queue DMA datapath |
| **Devices Supported** | Versal devices with CPM6 hard IP (`vsvc3340` package family) -- `xc2vp3602-vsvc3340-2MHP-e-S` |
| **Tools Required** | Vivado 2026.2, VCS/Verdi Y-2026.03-SP1 or Questa 2026.2, with UVM 1.1, Avery PLI/apci-xactor 2025.3_1, CPM6 Secure IP package |
| **Simulators Validated** | VCS (waveform viewing via Verdi), Questa |
| **Board Part** | None selected in the Vivado project -- the design targets the supported part directly. The CPM6 configuration is set up for the VPK360 board (`CPM6_BOARD=VPK360`), so GT lanes and PERST are allocated as per the VPK360 schematic -- see [Board Configuration](#board-configuration) |
| **Key Features Shown** | Multi-queue H2C/C2H MM or stream DMA via `cpm6_qdma_v1_0`'s descriptor-ring engine, SR-IOV (8 VFs behind 1 PF), PCIe Gen6 X2 or X8 link, POLL or MSI-X interrupt completion |
| **Not Intended For** | Production deployment, performance benchmarking |
| **Time to First Success** | ~20-30 minutes (compile + optimize + simulate) |

---

## Overview

This example design demonstrates the CPM6 QDMA IP core (`cpm6_qdma_v1_0`) -- a full multi-queue, context-based DMA IP implemented in PL fabric -- layered on top of CPM6 Controller 1's hard-IP DMA Bridge interface as a PCIe Gen6 Endpoint. The `cpm6_qdma_0` cell here provides real QDMA semantics: per-queue descriptor rings, SW/HW contexts, and a writeback/completion path, all driven by a UVM testbench issuing real PCIe traffic.

By working through this example design, you will learn how to:
- Configure CPM6 Controller 1 in DMA Bridge mode (PCIe Gen6, link width X2 or X8) with SR-IOV (1 PF + 8 VFs)
- Program QDMA queue contexts, descriptor rings, and function-map registers over the PCIe link
- Drive multi-queue H2C/C2H DMA traffic and observe per-queue completion via byte-count tracking and writeback
- Build and run the simulation using VCS (with optional Verdi/FSDB waveform viewing) or Questa

### Included Features

- **Multi-queue H2C/C2H MM DMA** -- descriptor-ring-based host-to-card and card-to-host transfers, one test class covering both directions across an arbitrary number of queues/PFs
- **SR-IOV** -- 1 PF, 8 VFs (`CPM6_CTRL1_SRIOV_CAP_EN=1`, `CPM6_CTRL1_VFG0_TOTAL_VFS=8`)
- **MSI-X interrupt generation** -- 8 vectors/function (`CPM6_CTRL1_PF0_MSIX_VECTORS 8`); POLL (`+IRQ_EN=0`) is the default completion mode; INTERRUPT (`+IRQ_EN=1`) is supported on the PF and the VFs
- **PCIe Gen6 link** -- lane rate (16.0/32.0/64.0 GT/s) and link width (X2/X8) selectable via the CED GUI
- **Streaming DMA option** -- H2C/C2H AXI4-Stream with a register-driven C2H packet generator; see [Streaming Design](#streaming-design)

## Features

- CPM6 hard IP, Controller 1, configured as a **DMA Bridge** endpoint (`CPM6_CTRL1_MODE=DMA_BRIDGE`, `CPM6_CTRL1_PROTOCOL=PCIE_6_1`) -- the QDMA-specific behavior (rings, contexts) is NOT a CPM6 hard-IP mode; it comes entirely from the `cpm6_qdma_v1_0` PL IP core layered on top (see [Design Architecture](#design-architecture)).
- SR-IOV: 1 PF, 8 VFs, `VFG0_FIRST_VF_OFFSET=1` (VF0 is PCIe function 1).
- Board-aware CPM6 configuration: `CPM6_BOARD=VPK360`, so lane and PERST allocation follow the VPK360 schematic -- see [Board Configuration](#board-configuration).
- 3 DMA apertures (2 real BRAM-backed PL ports + 1 NoC-routed descriptor (DSC) memory access path) -- see [DMA Subsystem](#dma-subsystem).
- MSI-X: 8 vectors/function, table/PBA offsets `0x14000`/`0x15000`.
- UVM + Avery PCIe VIP simulation environment for VCS or Questa. The Memory Mapped design ships a parameterized multi-queue H2C/C2H DMA test, an IDE test and a register-access test -- see [Available Tests](#available-tests).

## Board Configuration

The CPM6 hard IP is currently configured to allocate PCIe lanes and PERST as per the **VPK360** board schematic. In `ctrl1/design_1_bd.tcl`, `ps_wizard_0` sets:

```
CONFIG.CPM6_CONFIG(CPM6_BOARD) {VPK360}
```

With the board selected in the CPM6 configuration, the GT lane assignment and the PERST pin follow the VPK360 board connections for whichever link width is configured -- including widths narrower than the board's full lane count, such as an X2 link. Only the CPM6 configuration is board-aware: no Vivado board part is selected for the project, and the design targets the supported part directly.

## Choosing a Configuration

These are the only options presented at generation time; everything else in the block design is set by the CED.

| CED GUI option | Parameter | Values | Default |
|---|---|---|---|
| Controller selection | `CTRL_CONFIG.VALUE` | `Controller_1` | `Controller_1` |
| Link Speed | `CTRL_LANE_RATE.VALUE` | `64.0_GT/s`, `32.0_GT/s`, `16.0_GT/s` | `64.0_GT/s` |
| DMA mode | `DMA_MODE.VALUE` | `Memory_Mapped`, `Streaming` | `Memory_Mapped` |
| Link width | `CTRL_LINK_WIDTH.VALUE` | `X2`, `X8` | `X2` |
| IDE (Integrity and Data Encryption) | `IDE.VALUE` | `true`, `false` | `false` |
| Use DDR | `DDR_EN.VALUE` | `true`, `false` | `false` |

`IDE` and `DDR_EN` are available on the VPK360 part (`vsvc3340`) with the `Memory_Mapped` DMA mode only (they are greyed out and ignored for `Streaming`).

### IDE and DDR

`IDE` enables the CPM6 IDE capability and the Link and Selective IDE streams on Controller 1 (`CPM6_CTRL1_IDE_CAP_EN`,
`CPM6_CTRL1_LINK_IDE_STREAM_EN`, `CPM6_CTRL1_SELECTIVE_IDE_STREAM_EN`; all 0 in a Memory_Mapped design without `IDE`) and
turns `DDR_EN` on.
The IDE firmware (SEC firmware) on RPU R5_0 programs the IDE keys and reaches DDR through the NoC at 0x0.

`DDR_EN` adds an LPDDR5 memory controller to the design's NoC, the LPDDR5 / `sys_clk0` ports and the DDR constraints
(`platform/constrs`), and the SoC platform (`platform/run.tcl`) PS peripherals and PS ports. Without `IDE`/`DDR_EN` the generated
design is unchanged except that the three CPM6 IDE properties are 0.

`fw/` is a placeholder for the IDE firmware; the CED flow does not build it or include it in the PDI.

IDE is verified in simulation with `test_qdma_ide_basic`. On hardware an `IDE` design needs the IDE firmware, which will be
provided at a later date. The design starts with configuration request retry (CRS) enabled
and the firmware clears it, so without the firmware the host does not enumerate the endpoint. See
[Running the IDE firmware](#running-the-ide-firmware-ide-option).


The generated DUT top-level module is `ctrl1_qdma_ep` (Memory Mapped) or `ctrl1_qdma_st_ep` (Streaming).

## Design Architecture

At a high level, `cpm6_qdma_0` (the QDMA IP core) sits between CPM6 Controller 1's DMA Bridge (accessed via the MMIO aperture) and the PL-side destinations. The host programs QDMA queue contexts and descriptor rings over PCIe; `cpm6_qdma_0` autonomously fetches descriptors, schedules per-queue transfers, moves data to/from two dedicated BRAM-backed AXI-PL ports (or a third, NoC-routed descriptor-memory access path), and reports completion via writeback and/or MSI-X.

![QDMA design architecture](design_architecture.png)

### Host-to-Card (H2C) Path

1. Host driver programs the H2C queue context and descriptor ring for a given queue, then rings the PIDX doorbell over PCIe.
2. `cpm6_qdma_0` fetches the descriptor and issues AXI write transactions toward the destination aperture (`CPM_AXI_PL0`/`PL1`, per the queue's port assignment).
3. The AXI write lands in the aperture's backing BRAM (`axi_bram_ctrl_0`/`_1`).
4. On completion, the writeback engine updates the descriptor ring's CIDX and, if `+IRQ_EN=1`, asserts an MSI-X interrupt for the function.

### Card-to-Host (C2H) Path

1. PL-side BRAM content (pre-staged by the test, port=1/`CPM_AXI_PL1` by convention) is read by `cpm6_qdma_0` per a C2H descriptor.
2. Data is packaged into PCIe TLPs and transferred to host memory.
3. Completion is reported the same way as H2C (writeback CIDX update, optional MSI-X).

## Block Diagram

![Versal CPM6 QDMA block diagram](cpm6_qdma_g6x2_mm.png)

## Files & Infrastructure Diagram

This diagram shows the full UVM testbench stack and how it connects to the DUT boundary.

```mermaid
%%{init: {'flowchart': {'curve': 'linear'}}}%%
flowchart TB
    subgraph TBENV["UVM Testbench (tb_top / tb_env)"]
        AVERY["Avery PCIe VIP<br/>(shim_layer)<br/>Link Training, TLP Generation,<br/>Enumeration, Config Space Access"]
        AMBA["AXI monitor agents<br/>(aximon_agent on CPM PL-AXI and NoC ports)"]
        ELBIAgt["ELBI Agent<br/>(x2, one per controller)"]
        RESET["Reset Agents<br/>(PERST#, ARESETN)"]
        CLK["Clock Generation<br/>(emulates PS PLL)"]
        TESTS["Tests & Sequences"]
    end

    subgraph IF["Interfaces"]
        PIPE["PIPE (Gen1-Gen6)"]
        AXIIF["aximon_if"]
        ELBIIF["elbi_if"]
        RSTIF["reset_if"]
    end

    subgraph DUT["DUT: ctrl1_qdma_ep"]
        CPM6SEC["CPM6 Secure IP"]
        QDMAB["CPM6-QDMA"]
    end

    TESTS -.-> AVERY
    TESTS -.-> AMBA

    AVERY <--> PIPE
    PIPE <--> CPM6SEC
    AMBA <--> AXIIF
    AXIIF <--> QDMAB
    ELBIAgt <--> ELBIIF
    ELBIIF <--> CPM6SEC
    RESET <--> RSTIF
    RSTIF <--> CPM6SEC
    CLK -.-> DUT
    CPM6SEC <--> QDMAB
```

The Avery PCIe VIP drives link training/enumeration/TLP generation over the PIPE interface
into CPM6's PCIe core; the CIPS PS VIP drives the PS-side AXI (no real PS is present in this
testbench) and aximon agents observe the CPM6 AXI-PL and NoC ports under VCS; ELBI, reset, and
clock-generation agents provide the remaining sideband connections into CPM6 Secure IP. This
CED ships the DMA test `test_qdma_h2c_c2h_mm_Mfnc_MQ.sv`, the IDE test `test_qdma_ide_basic` and a register-access test (see
[Available Tests](#available-tests)), built on the generic `test_base`/`test_init`/`test_enum`/
`base_ep_test` framework chain (`sim/tb/test/`).

## Design Components

| Block design cell | IP | Role |
|---|---|---|
| `cpm6_qdma_0` | CPM6 QDMA (`cpm6_qdma_v1_0`) | The QDMA engine itself -- queue contexts, descriptor fetch, writeback, MSI-X generation. |
| `ps_wizard_0` | Processing System Wizard (CIPS) | Hosts the CPM6 hard-IP configuration (`CPM6_CONFIG`) for Controller 1 (PCIe Gen6 DMA-Bridge endpoint) plus PMC/PS configuration. |
| `axi_noc2_0` | AXI NoC | Routes `DMA_APERTURE2` (`PCIE_AXI_NOC0` destination) -- descriptor (DSC) memory access, not a BRAM data path. `PSW_NOC_*` monitor traffic on this path is descriptor traffic, not H2C/C2H data movement. |
| `smartconnect_0` | SmartConnect | Connects `CPM_AXI_PL3` (host register access through MMIO aperture 0) to the QDMA register interface `S_AXI_REG`. |
| `axi_bram_ctrl_0` / `_1` | AXI BRAM Controller (v4.1) | Single-port AXI-to-BRAM bridge behind `CPM_AXI_PL0`/`PL1` respectively -- the two real DMA data-path apertures. |
| `axi_bram_ctrl_0_bram` / `_1_bram` | Embedded Memory Generator | Backing block-RAM storage for each `axi_bram_ctrl` instance. |
| `proc_sys_reset_0` | Processor System Reset | Synchronizes PS/PL resets. |
| `axis_ila_1` | Integrated Logic Analyzer | Hardware debug ILA. |
| `constant_1` | Constant | Tie-off logic. |

## DMA Subsystem

`cpm6_qdma_0` implements a descriptor-ring-based, multi-queue H2C/C2H DMA IP (QDMA mode) built in PL fabric. Each configured DMA aperture is an independent address window `cpm6_qdma_0` routes to a PL-AXI or NoC destination.

### DMA Apertures

Each aperture is an independent address window routed to a PL-AXI or NoC destination. Only apertures 0 and 1 are BRAM-backed data paths; aperture 2 is descriptor-memory access:

| Aperture | BaseAddr | LimitAddr | Destination |
|---|---|---|---|
| 0 | `0x0000_0000_0000_0000` | `0x0000_0000_0000_FFFF` | `CPM_AXI_PL0` (implicit default) -> `axi_bram_ctrl_0` |
| 1 | `0x0000_0000_0000_0000` | `0x0000_0000_0000_FFFF` | `CPM_AXI_PL1` -> `axi_bram_ctrl_1` |
| 2 | `0x0000_0201_0000_0000` | `0x0000_0201_003F_FFFF` | `PCIE_AXI_NOC0` -> `axi_noc2_0` -> `cpm6_qdma_0/S_AXI_MEM` (descriptor (DSC) memory access, not a BRAM data path) |

Both PL0 and PL1 apertures are based at `0x0`, 64 KB window each (matches the testbench's `PL_BRAM_APERTURE_SIZE=65536`). **Both apertures share the identical `0x0-0xFFFF` address range** -- the disambiguator between PL0 vs PL1 is a separate address bit convention, not the aperture range itself.

### DMA data flow diagram

```mermaid
sequenceDiagram
    participant Host as PCIe Host
    participant Q as cpm6_qdma_0
    participant PL as CPM_AXI_PL0/PL1 (BRAM-backed)
    participant WB as Writeback Engine
    participant SB as Scoreboard (dma_req_processor.sv)

    Note over Host,SB: Host-to-Card (H2C)
    Host->>Q: program H2C queue context + descriptor ring
    Host->>Q: ring PIDX doorbell (PCIe)
    Q->>PL: fetch descriptor, issue AXI write
    PL->>PL: write lands in backing BRAM
    Q->>WB: descriptor complete
    WB->>WB: update ring's CIDX (writeback slot)
    WB-->>SB: writeback TLP
    Host->>Host: poll CIDX via BAR read

    Note over Host,SB: Card-to-Host (C2H)
    Host->>Q: program C2H queue context + descriptor ring
    Host->>Q: ring PIDX doorbell (PCIe)
    Q->>PL: fetch descriptor, issue AXI read
    PL-->>Q: BRAM content (pre-staged, PL1 by convention)
    Q->>Host: package into PCIe TLPs, transfer to host memory
    Q->>WB: descriptor complete
    WB->>WB: update ring's CIDX (writeback slot)
    WB-->>SB: writeback TLP
    Host->>Host: poll CIDX via BAR read
```

Completion is reported through two independent mechanisms, selectable per test run: **writeback** (always active, tracked by the testbench scoreboard independent of interrupt mode) and **MSI-X** (`+IRQ_EN=1`, one interrupt per completing queue/function, 8 vectors/function).

## Memory Architecture

```mermaid
flowchart TB
    A0["Aperture 0 (BaseAddr 0x0)<br/>CPM_AXI_PL0"] --> B0[axi_bram_ctrl_0 / _0_bram]
    A1["Aperture 1 (BaseAddr 0x0)<br/>CPM_AXI_PL1"] --> B1[axi_bram_ctrl_1 / _1_bram]
    A2["Aperture 2 (BaseAddr 0x0201_0000_0000)<br/>PCIE_AXI_NOC0"] --> N1[axi_noc2_0] --> DSC["Descriptor (DSC) memory access -- not a BRAM data path"]
```

### PL-AXI Local Memory (H2C/C2H data path)

Two `axi_bram_ctrl` (v4.1, single-port) + embedded-memory-generator pairs back `CPM_AXI_PL0`/`PL1`, each decoding a 64 KB window (`0x0-0xFFFF`) -- see [DMA Apertures](#dma-apertures). These are the only two real DMA data-path apertures in this CED.

### NoC-Routed Descriptor Memory Access

Aperture 2 (`PCIE_AXI_NOC0` destination) routes through `axi_noc2_0` to the QDMA `S_AXI_MEM` port for descriptor (DSC) memory access, not a 3rd BRAM data port.

The QDMA core's `dsc_ram_base_addr` (`0x201_0000_0000`) must match this aperture's `BaseAddr`. Vivado's Address Editor assigns it for the `CPM_PCIE_AXI_NOC0` -> descriptor-memory path rather than it being set independently, so changing one without the other breaks descriptor fetch.

## Getting Started

### Prerequisites

- Vivado 2026.2.
- VCS / Verdi -- Y-2026.03-SP1 (Verdi optional, waveforms), or Siemens Questa Advanced
  Simulator 2026.2 (see [Simulating with Questa](#simulating-with-questa)).
- UVM Library -- 1.1.
- Avery PLI -- 2025.3_1.
- Avery apci-xactor (PCIe VIP) -- 2025.3_1.
- CPM6 Secure IP package (obtained separately: https://account.amd.com/en/member/cpm6-simulation.html).

### Generating the Example

1. Download and unzip the CPM6 Secure IP package (provided separately) from https://account.amd.com/en/member/cpm6-simulation.html
   Use the package built for the Vivado version in [Prerequisites](#prerequisites) -- the directory layout differs between releases and the generated `cpm6_sip.f` expects the layout of its own release, so mixing versions fails at elaboration with `Error-[SFCOR] Source file cannot be opened` on the secure-IP sources.
2. Set the following environment variables (tcsh or bash shell):
   - `AVERY_PLI` -- Avery PLI binary location
     ```
     tcsh: setenv AVERY_PLI <path to avery pli install>
     bash: export AVERY_PLI=<path to avery pli install>
     ```
     Use the `avery_pli-<ver>` that ships alongside `apcievip-<ver>` in the same bundle as `AVERY_PCIE`/`AVERY_SIM`, not a standalone install of a different version. A mismatched PLI -- or a dead entry in `SALT_LICENSE_SERVER`/`MGLS_LICENSE_FILE` -- stops the Avery license client completing feature checkout, and the run then stalls silently: `tracker_*.log` files stay at 0 bytes, no avypcie banner is printed, and no error is issued.
   - `AVERY_PCIE` -- Avery PCIe source libraries
     ```
     tcsh: setenv AVERY_PCIE <path to avery apci xactor install>
     bash: export AVERY_PCIE=<path to avery apci xactor install>
     ```
   - `AVERY_SIM` -- Avery simulation sources (`avery_sim-<ver>`, from the same bundle)
     ```
     tcsh: setenv AVERY_SIM <path to avery sim install>
     bash: export AVERY_SIM=<path to avery sim install>
     ```
   - `CPM6_SECUREIP` -- directory where the CPM6 Secure IP package was extracted
     ```
     tcsh: setenv CPM6_SECUREIP <path to extracted cpm6 secureip>
     bash: export CPM6_SECUREIP=<path to extracted cpm6 secureip>
     ```
   - `VIVADO_CLIBS` -- directory containing your precompiled VCS simulation libraries for the selected Vivado/VCS version
     ```
     tcsh: setenv VIVADO_CLIBS <path to compiled simlibs>
     bash: export VIVADO_CLIBS=<path to compiled simlibs>
     ```
   Verify:
   ```
   echo $VCS_HOME       # should show Y-2026.03-SP1 path
   echo $AVERY_PLI      # should show avery_pli-2025.3_1 path
   echo $AVERY_PCIE     # should show apcievip-2025.3_1 path
   echo $AVERY_SIM      # should show avery_sim-2025.3_1 path
   echo $CPM6_SECUREIP  # should show your extracted path
   echo $VIVADO_CLIBS   # should show your compiled simlib path
   ```
3. Via the GUI: File -> Project -> New (or IP Catalog -> Example Designs) and select "Versal CPM6 QDMA Design", then set the options on the **CPM6 QDMA Configuration** page -- see [Choosing a Configuration](#choosing-a-configuration).

   Alternately, users can use command line options in the Vivado Tcl console -- substitute the desired `DMA_MODE`, `CTRL_LANE_RATE` and `CTRL_LINK_WIDTH`:
   ```
   create_project <project_name> <output_dir>/<project_name> -part xc2vp3602-vsvc3340-2MHP-e-S
   create_bd_design "cpm6_qdma" -mode batch
   instantiate_example_design -template xilinx.com:design:cpm6_qdma:1.0 \
       -design cpm6_qdma -options { CTRL_CONFIG.VALUE Controller_1 DMA_MODE.VALUE Memory_Mapped \
       CTRL_LANE_RATE.VALUE 64.0_GT/s CTRL_LINK_WIDTH.VALUE X2 }
   ```
4. This single step also generates the VCS simulation scripts and copies the `sim/` directory alongside the Vivado project -- no separate `launch_simulation` step is needed.

**Expected outcome:**
The Vivado project is created, and `<project_name>/sim/` contains the `Makefile`, `test/`, `tb/`, and `verif/` directories ready to build.

### Simulating the Example

1. `cd <project_name>/sim`
2. `make cos` -- compile + optimize + simulate
3. `make cos DUMP=1 DEBUG=1 VERDI=1` -- same, with FSDB waveform dump (the dump start is delayed past CDO load; see `DUMP_START_TIME`, default `362us`)
4. `make s PARG_EXTRA="<plusargs>"` -- re-simulate with different plusargs, no rebuild. Plusargs **must** be passed inside `PARG_EXTRA="..."`; a bare `+ARG=VAL` on the `make` command line is silently dropped and the run falls back to the Makefile defaults. How `PARG_EXTRA` combines with the defaults depends on the DMA mode:
   - **Memory_Mapped:** `PARG_EXTRA` replaces the default test plusargs (`+NUM_PF_TEST=1 +NUM_VF_TEST=8 +NUM_Q_TEST=1 +PIDX=7 +DMA_BYTE_CNT=512 +DIRECTION=BOTH`), so pass the complete set. An omitted `+NUM_VF_TEST` runs no VFs, and an omitted `+NUM_PF_TEST`, `+NUM_Q_TEST`, `+PIDX` or `+DMA_BYTE_CNT` is randomized. For example, the default configuration in interrupt mode: `make s PARG_EXTRA="+NUM_PF_TEST=1 +NUM_VF_TEST=8 +NUM_Q_TEST=1 +PIDX=7 +DMA_BYTE_CNT=512 +DIRECTION=BOTH +IRQ_EN=1"`.
   - **Streaming:** `PARG_EXTRA` comes after the fixed plusargs and the `CONFIG` preset, and the test uses the first occurrence of each plusarg, so it can only add plusargs those do not set (for example `+DRV_STEP_NS=400000`). To change a preset value such as `+PIDX` or `+NUM_Q_TEST`, edit `CFG_COMMON` / `CFG_PARG` in `sim/Makefile`.
5. `make s SEED=<n>` -- reproduce an exact prior run bit-for-bit (the seed used is printed in `vcs.sim.log`)
6. `make distclean` -- wipe all compiled libraries and start fresh
7. `make h` -- show all Makefile options

**Expected outcome:**
Simulation completes with `UVM_ERROR : 0` and `UVM_FATAL : 0` in the report summary at the end of `vcs.sim.log`.

### Simulating with Questa

The `sim/Makefile` of both configurations (`Memory_Mapped` and `Streaming`) also supports Siemens
Questa Advanced Simulator, selected with `SIM=questa` on every `make` invocation (default `SIM=vcs`
if omitted).

1. Generate the project as in step 3 of [Generating the Example](#generating-the-example); this
   produces the VCS scripts. Then, in the Vivado Tcl console, switch the project to Questa and
   generate the Questa scripts:
   ```
   set_property target_simulator Questa [current_project]
   set_property compxlib.questa_compiled_library_dir <path to Questa-compiled Xilinx simulation libraries> [current_project]
   launch_simulation -scripts_only
   ```
2. Set up Questa instead of VCS: `QUESTA_HOME` (Questa install root) in place of `VCS_HOME`.
   `AVERY_PLI`/`AVERY_PCIE`/`CPM6_SECUREIP` are the same variables either way. Also set
   `QUESTA_COMPILED_LIBS` to the same directory used for `compxlib.questa_compiled_library_dir`
   above:
   ```
   tcsh: setenv QUESTA_COMPILED_LIBS <path to Questa-compiled Xilinx simulation libraries>
   bash: export QUESTA_COMPILED_LIBS=<path to Questa-compiled Xilinx simulation libraries>
   ```
3. `cd <project_name>/sim`
4. `make cos SIM=questa` -- compile + optimize + simulate
5. `make s SIM=questa PARG_EXTRA="<plusargs>"` -- re-simulate with different
   plusargs, no rebuild (same `PARG_EXTRA` rules as the VCS path)
6. `make distclean SIM=questa` -- wipe all compiled libraries and start fresh
7. `make h SIM=questa` -- show all Makefile options with Questa-specific defaults

**Expected outcome:**
Simulation completes with `UVM_ERROR : 0` and `UVM_FATAL : 0` in the report summary at the end of
`questa.vsim.log`.

#### Available Tests

This Memory_Mapped CED ships three test classes. `test_qdma_ide_basic` (the default with `IDE`) establishes a Link IDE stream and then runs the DMA test below over it with the same plusargs. `test_qdma_h2c_c2h_mm_Mfnc_MQ` -- multi-queue, H2C+C2H MM DMA across PF and/or VF functions. It is configured entirely via plusargs (`NUM_PF_TEST`/`NUM_VF_TEST`/`NUM_Q_TEST`/`PIDX`/`DMA_BYTE_CNT`/`IRQ_EN`/`DIRECTION`/`NUM_DMA_PORTS`) -- see the header of `test_qdma_h2c_c2h_mm_Mfnc_MQ.sv` for the full list. With no plusargs the test randomizes within a bounded range so a default run stays short; explicit plusargs override that range.

On a design generated with `IDE`, run `test_qdma_ide_basic`. Such a design starts with configuration request retry (CRS) enabled and has a DOE capability in its IDE capability chain; on hardware the IDE firmware clears CRS and answers DOE, and in simulation `test_qdma_ide_basic` does both before enumeration. `test_qdma_h2c_c2h_mm_Mfnc_MQ` on its own does not, so on an `IDE` design it stops at bus enumeration.

`make smoke` runs this test with the default configuration.

`test_qdma_mem_tlps` -- writes five data patterns to the QDMA global scratch register (PF0 BAR1 + 0x244) with PCIe memory-write TLPs, reads each back with a memory-read TLP and compares. No DMA is run. Run it with `make s TEST=test_qdma_mem_tlps`.

### Running the Example in Hardware

On hardware the QDMA IP core is driven by the QDMA Linux driver (`dma_ip_drivers`), which supplies the kernel modules and the `dma-ctl` user-space tool used to create queues, program descriptor rings, and run H2C/C2H transfers. Driver sources, build instructions, and usage documentation:

https://xilinx.github.io/dma_ip_drivers/

The programming model the driver implements is the same one this CED's UVM test exercises in simulation -- queue context setup, descriptor ring population, PIDX doorbell, then CIDX writeback or MSI-X for completion.

For the Streaming design, C2H data comes from the C2H generator; see [Running the Streaming Design in Hardware](#running-the-streaming-design-in-hardware).

#### Running the IDE firmware (IDE option)

The IDE firmware runs on RPU core R5_0 from DDR (the `IDE` option adds the DDR). The IDE firmware and the host
software that sets up Link IDE will be provided at a later date; the steps below apply once you have both.
Placeholders in `<>` are yours to fill in; `<fw_elf>` is the path to your firmware ELF (the `fw/` directory contains
only a README).

1. Generate the Memory_Mapped design with `IDE` selected and run the implementation through PDI generation. The
   implementation run directory (`<project>.runs/impl_1`) contains `ctrl1_qdma_ep_boot.pdi` and `ctrl1_qdma_ep_pld.pdi`.
2. Power-cycle the VPK360 and connect to it with `hw_server`.
3. Program both PDIs and start the firmware on R5_0 with xsdb:
   ```tcl
   connect -url <hw_server_url>
   targets -set -filter {name =~ "Versal*"}
   rst -sys
   after 2000
   device program {<path>/ctrl1_qdma_ep_boot.pdi}
   after 2000
   device program {<path>/ctrl1_qdma_ep_pld.pdi}
   after 2000
   targets                                          ;# note the target id of "Cortex-R5 #0"
   targets -set -filter {name =~ "Cortex-R5 #0"}    ;# or: targets <id>
   rst -proc
   dow {<fw_elf>}
   con
   ```
4. Check that `targets` shows R5 #0 as Running. The firmware console is UART0 (PS_MIO_16:17).
5. Reboot the host so that it enumerates the endpoint after the firmware is running, then check it with `lspci -d 10ee:`.
6. Establish Link IDE from the host with your host IDE software.

## Streaming Design

With `DMA_MODE` set to `Streaming`, the CED builds `ctrl1_st/`. The QDMA IP core runs its H2C and C2H stream interfaces:

- **H2C**: stream data from the host is received by H2C sinks in the PL.
- **C2H**: a C2H generator (`c2h_source_cfg.sv`, `c2h_source.sv`) produces packets on request. Software posts C2H descriptors on the queue, then programs the generator, which sends the packets and their completions.

![Versal CPM6 QDMA streaming block diagram](cpm6_qdma_g6x2_st.png)

The generator registers are in PF BAR2, offset 0 (BAR2 -> MMIO aperture 3 -> `CPM_AXI_PL3`). Port 0 uses the qdma_v5.1 example design's register offsets:

| Offset | Register | Use |
|---|---|---|
| `0x00` | QID | Absolute queue ID of the next burst |
| `0x04` | LEN | Packet length in bytes (non-zero multiple of 64) |
| `0x08` | CONTROL | Write `0x2` (bit 1) to START a burst |
| `0x20` | NUM_PKT | Packets per burst |
| `0x100` | EXT_CONTROL | Read: bit 0 BUSY, bit 1 STOPPED; write bit 0 to STOP |
| `0x1C0` | ID | Reads `0x43324843` |

The full map, including ports 1-3, is in the header of `c2h_source_cfg.sv`.

To simulate it, generate the project with `DMA_MODE.VALUE Streaming`; `<project_name>/sim/README.txt` describes the streaming presets (`CONFIG=st_pfch_both_pidx7`, `CONFIG=st_pfch_both_8k_1q`) and the expected `DRV_SEQ SUMMARY` result.

### Running the Streaming Design in Hardware

Load the QDMA driver, add a stream queue in both directions and start it, then program the generator through the PF's BAR2. The PF programs the generator for its own queues and for VF queues; QID is the absolute queue ID.

```
dma-ctl qdma01000 q add idx 0 mode st dir bi
dma-ctl qdma01000 q start idx 0 dir h2c
dma-ctl qdma01000 q start idx 0 dir c2h

# H2C: 7 packets of 512 B to the H2C sink
dma-to-device -d /dev/qdma01000-ST-0 -s 512 -c 7

# C2H: 7 packets of 512 B from the generator
dma-ctl qdma01000 reg write bar 2 0x00 <qid>
dma-ctl qdma01000 reg write bar 2 0x04 512
dma-ctl qdma01000 reg write bar 2 0x20 7
dma-ctl qdma01000 reg write bar 2 0x08 0x2
dma-from-device -d /dev/qdma01000-ST-0 -s 512 -c 7 -f c2h.bin
```

## Performance Considerations

- **Link bandwidth**: default configuration is PCIe Gen6 X2 (`64.0_GT/s` x 2 lanes) -- the theoretical maximum raw link bandwidth for this CED's default settings; lower lane rates (`16.0`/`32.0_GT/s`) and link width `X8` are selectable via the CED GUI.
- **Aperture window size caps single-transfer addressability**: `CPM_AXI_PL0`/`PL1` apertures each decode only a 64 KB window (`0x0-0xFFFF`); transfers must stay within that decoded window, not any larger BAR/address space.
- **MSI-X vector sharing under SR-IOV**: 8 MSI-X vectors are available per function; SR-IOV enables 8 VFs behind the 1 PF, each with its own 8 MSI-X vectors.
- The bounds above are structural limits derived from the link and aperture configuration, not measured throughput.

## Generated Logs

Each simulation run writes the following files into its run directory under `<project_name>/sim`:

| File | Produced by | Contents |
|---|---|---|
| `vcs.sim.log` | VCS | Full simulation transcript -- the UVM report summary, the seed used for the run, and the `[TEST_DONE]` line. Check the `UVM_ERROR`/`UVM_FATAL` counts here first. |
| `cpm6_qdma_dbg.log` | UVM monitors | Per-event QDMA log -- descriptor fetch, queue arbitration, writeback, MSI-X, and the `DMA_SCOREBOARD` byte-count verdict. |
| `tracker_phy_vip<n>.log` | Avery PCIe VIP | Physical layer -- LTSSM state transitions, link training, lane status. |
| `tracker_phy_flit_vip<n>.log` | Avery PCIe VIP | Flit-mode physical layer (Gen6 operates in flit mode). |
| `tracker_dll_vip<n>.log` | Avery PCIe VIP | Data link layer -- DLLP exchange, ACK/NAK, flow-control credits. |
| `tracker_dll_flit_vip<n>.log` | Avery PCIe VIP | Flit-mode data link layer. |
| `tracker_tl_vip<n>.log` | Avery PCIe VIP | Transaction layer -- every TLP sent and received. |
| `tracker_cfg_vip<n>.log` | Avery PCIe VIP | Configuration-space accesses during enumeration, including SR-IOV VF setup. |
| `tracker_trans_vip<n>.log` | Avery PCIe VIP | VIP transaction-level view, correlating each request with its completion. |
| `waves.fsdb` | VCS (`make cos DUMP=1 DEBUG=1 VERDI=1`) | Waveform database for Verdi. The dump start is delayed past CDO load -- see `DUMP_START_TIME`. |

The `<n>` in `tracker_*_vip<n>.log` is the VIP port index. When the link or enumeration misbehaves, the
`tracker_*` files are the place to start: `tracker_phy_vip<n>.log` for link training,
`tracker_cfg_vip<n>.log` for enumeration, and `tracker_tl_vip<n>.log` for the DMA TLPs themselves.

Portions of this file consist of AI-generated content.

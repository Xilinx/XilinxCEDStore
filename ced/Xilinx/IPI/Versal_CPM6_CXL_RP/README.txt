================================================================================
 Versal CPM6 CXL Root Port (Versal_CPM6_CXL_RP) - Configurable Example Design
================================================================================

WHAT THIS IS
------------
This CED configures the Versal Premium Gen2 CPM6 hard-IP's Controller 1 as a
Compute Express Link (CXL) Root Port, paired with the license-locked CXL RP
Transaction Layer (TL) IP, and generates a Vivado block diagram from it.
Attach a real CXL Type 3 device to the board, and this design brings the link
up, drives traffic across it, and measures it - on actual silicon.

DESIGN OVERVIEW
----------------
  * CPM6 Ctrl1 is configured as a Gen5x8 (CXL2.0) or Gen6x8 (CXL3.1) CXL
    Root Port.
  * NUM_CPI selects how many CXL protocol-interface (CPI) datapaths are
    instantiated (default 4). Each datapath is a hierarchy
    (cxl_datapath_<N>) containing:
      - pl_axi_cpi_bridge_<N>  - bridges CPI f2a_req/f2a_dat and a2f_dat/
                                 a2f_rsp to a standard AXI interface
      - custom_axi_tg_<N>      - an AXI traffic generator driving that
                                 bridge, with its own AXI-Lite slave port 
                                 for CSR and instruction RAM access
  * A shared perf_measurement hierarchy taps all 4 CPI signal groups
    (f2a_req, f2a_data, a2f_data, a2f_rsp) on every active datapath and
    snapshots a {counter,tag} pair into a per-(datapath,interface) URAM on
    every transaction, for post-processed latency/bandwidth reporting.
  * cxl1_clk clocks every datapath's AXI side and the perf-measurement
    block; its frequency is auto-discovered from the generated .hwh (no
    fixed value - depends on the CXL_REV selection; it is PL2). PL0 (100 MHz)
    clocks the PS-to-PL AXI-Lite path and every CSR side, PL1 (200 MHz) is
    the pcie1_clk.
  * RST_PL (PMC CRP register, fixed address 0xF1260330) carries two fabric
    resets wired into this design: bit 0 (periph_rstn, PL0) resets the AXI-Lite
    interconnect, every custom_axi_tg's CSR side, the shared GPIO block used
    for synchronized multi-datapath triggering and the external GPIO block
    (gpio_ext_axil_0); bit 2 (cxl1_rstn, PL2) resets every datapath's
    CXL/AXI-side logic plus the PM/viral block.

ADDRESS MAP
------------
CPM6 Ctrl1 outbound regions expose two PCIe/CXL configuration-space
windows (Local/APU-accessible, independent of other windows used for JTAG 
bring-up). The xsdb ecam:: package reads them from the generated .hwh
(design::discover) rather than hardcoding them:
  RP (PCIe/CXL config space, local access) ......... 0x6_0000_0000
  EP (PCIe/CXL config space, remote access) ........ 0x6_0010_0000
The host memory windows for EP BARs are 0x6_1000_0000-0x6_FFFF_FFFF,
0x7_0000_0000-0x7_FFFF_FFFF and 0x80_0000_0000-0x8F_FFFF_FFFF (64-bit), and
0xE000_0000-0xEFFF_FFFF (32-bit).

The PS reaches every PL register block below through its FPD_AXI_PL port (no
NoC), through the window 0xA400_0000-0xAFFF_FFFF.

CXL Host-managed Device Memory (HDM) on the attached EP is programmed at a
fixed base of 8 TB (0x800_0000_0000) - safely above the 1 TB an EP typically
advertises, so the assigned range never overlaps host memory below that mark.
EP BARs are assigned from the host memory windows that design::discover
builds from the generated design's CPM6 outbound regions (32-bit and 64-bit
windows), not from fixed addresses.

Per-CPI PL register windows (systematically assigned, base + index*stride):
  custom_axi_tg_<N>/s_axil   ... 0xA800_0000 + N*0x10_0000, 64 KB each
  perf uram_sdp_4Kx44_<idx>  ... 0xAA00_0000 + (idx/4)*0x10_0000 + (idx%4)*0x1_0000,
                                 32 KB each (idx = cpi*4 + iface, iface in
                                 f2a_req=0, f2a_data=1, a2f_data=2, a2f_rsp=3)
axil_gpio4_0 (shared multi-datapath trigger GPIO) has its own single base
address (0xA900_0000, 4 KB).
gpio_ext_axil_0 (board LEDs, 5 pushbuttons, 4 DIP switches; register map in
src/gpio_ext_axil_slave.sv) is at 0xAC00_0000, 4 KB. The CXL PM/viral block
(axil_cxl_pm_viral_0; src/axil_cxl_pm_viral.sv) is at 0xAB00_0000, 4 KB. An 8 KB scratch BRAM (axi_bram_ctrl_0, same as the
AMD EDF base's) is at 0xA400_0000; it is not used by the xsdb packages. All of the above are read out of the generated project's .hwh, not
hardcoded - see the address-map discovery pass described below.

CONTROLLING THE GENERATED HARDWARE: THE xsdb_scripts TCL PACKAGES
--------------------------------------------------------------------
Once the block diagram above has been generated into a project, xsdb_scripts/
(copied alongside it) gives an interactive xsdb session full control over JTAG
- no processor/software needs to be running on the board:

  design::  - board bring-up (PDI programming, PERSTN toggling, link-status
              check) and the one-time .hwh address-map/clock discovery every
              other package relies on.
  control:: - the raw 32-bit register read/write primitives, plus control of
              the RST_PL bits described above.
  hwtg::    - loads and runs traffic-generator command mnemonics (WRITE/READ/
              WAIT) on each CPI's custom_axi_tg, decodes errors.
  perf::    - reads the per-CPI performance URAMs and reports latency (ns)
              and bandwidth (GB/s), to stdout or to a file.
  ecam::    - reads/decodes PCIe config space and CXL DVSECs at the RP/EP
              windows above; sets up EP BARs and CXL HDM memory ranges.
  gpio::    - controls LEDs 3:0 (static/blink/PWM/breath), reads the 5
              pushbuttons and 4 DIP switches, and their input events.
              LEDs 7:4 are hardware only: each press of pushbutton 4
              steps them ON -> OFF -> BLINK -> BREATH (state is
              readable with gpio::led_status).

QUICK START (from an xsdb prompt connected to the JTAG port after generating the design)
------------------------------------------------------------------------------
  xsdb% source xsdb_scripts/all.tcl
  xsdb% design::discover [pwd]
  xsdb% design::connect
  xsdb% design::program  ;# programs boot.pdi/pld.pdi, brings up link
  xsdb% ecam::connect
  xsdb% ecam::setup_ep_bars ;# required to access CXL.$mem Component Registers
  xsdb% ecam::setup_hdm decoder ;# set up HDM range(s) via HDM Decoder Cap. structure
  xsdb% hwtg::connect
  xsdb% hwtg::load_append 0 "WRITE addr=0x800_0000_0000 repeat=7 addr_k=12 addr_stride=64" ;# 8 CL writes
  xsdb% hwtg::load_append 0 "READ  addr=0x800_0000_0000 repeat=7 addr_k=12 addr_stride=64" ;# 8 CL reads
  xsdb% hwtg::start 0
  xsdb% hwtg::wait_done 0
  xsdb% if {[hwtg::has_errors 0]} {hwtg::parse_errors 0}  ;# details only if an error was flagged
  xsdb% perf::connect
  xsdb% perf::report    ;# real latency/bandwidth numbers from hardware CPI interfaces
  xsdb% gpio::connect
  xsdb% gpio::led_blink 2 500ms   ;# LED 2 blinks with a 500 ms period
  xsdb% gpio::read                ;# pushbuttons, DIP switches, input events

Every package documents itself: run "<pkg>::help" for a command list, or
"<pkg>::help <command>" for detailed usage. Full command reference:
xsdb_scripts/README.md. There are several TCL scripts inside xsdb_scripts/hwtg_ref 
that can be sourced for common data pattern loading.

REQUIREMENTS
------------
  * Vivado (matching this CED's supported release) with CPM6 + CXL RP TL IP license.
    Contact IP marketing for a time-limited evaluation license.
  * A Versal Premium Gen2 board (VPK360) with CPM6, JTAG-accessible via hw_server/xsdb.
  * A downstream CXL Type 3 device attached to the link for full hardware
    exercise (traffic generation, performance measurement, HDM setup).

VPK360-SPECIFIC BOARD REQUIREMENTS
---------------------------
  * Jumper J157 must be OFF.
    * This selects the board's 100 MHz generated clock as the reference
      clock for Quad 104 and Quad 105 (CPM6 Controller 1).
  * External cabling and/or adapter card(s) to connect the VPK360's J130
    (Amphenol: G03V41322HR) to a physical form factor that a CXL device
    can be inserted such as CEM or EDSFF


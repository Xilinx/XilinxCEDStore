// ===========================================================================
// board.sv - Path 2: Avery-VIP-free simulation harness for the CXL Bridge
// design's EP side.
//
// Reusing bind_ps_vip/ps_vip_api_if pulls in UVM, which ships with VCS. Not
// needed: Avery VIP ($AVERY_PCIE/$AVERY_SIM), the uvma_agents packages and
// the Makefile flow of sim/standalone/. $CPM6_SECUREIP is still required.
//
// SCOPE: instantiates only the EP (design_1_wrapper), waits for the PS-VIP
// reset/clock sequence, then exercises ctrl_reg_ep's AXI-Lite CSR map (SCRATCH
// loopback, EP_CTRL_STS read) - see csr_sanity_test.vh. No CXL.mem traffic, no
// link training.
// ===========================================================================

`timescale 1ps/1ps
`define SIMULATION
`define XIL_TIMING

// Order matters: the package must be compiled before anything imports it.
`include "../tb/ps_vip_api_pkg.svh"   // package ps_vip_api_pkg (defines R5_API, PS_CPM_CFG, etc.)
`include "../tb/bind.ps_vip.sv"       // interface ps_vip_api_if + module bind_ps_vip (self-contained: imports uvm_pkg/ps_vip_api_pkg in its own headers)

// Same binds as ../tb/cpm6_vivado_binds.sv; its other binds need uvma_agents
// interfaces, which are not compiled here.
`ifndef QEMU_PS
bind versal_cips_ps_vip_0 bind_ps_vip bind_ps_vip();
`endif

module board;

  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import ps_vip_api_pkg::*;

  // CTRL1 (default) build - matches ../verif/dut_inst.sv's default branch.
  // Build the CTRL0 variant by swapping the port names below to match
  // ctrl0_cpi/design_1_bd.tcl.
  wire gt_refclk_p, gt_refclk_n;

  sys_clk_gen_ds #(.halfcycle(5000), .offset(0)) CLK_GEN_CTRL1 (
    .sys_clk_p (gt_refclk_p),
    .sys_clk_n (gt_refclk_n)
  );

  // GT lanes tied to a static level - no link partner in this harness (see
  // SCOPE above); this exercises PS-VIP + CSR access only, not link
  // training/CXL.mem. LTSSM will simply never train, which is expected.
  wire [7:0] ep_grx_n = 8'h00, ep_grx_p = 8'h00;
  wire [7:0] ep_gtx_n, ep_gtx_p;

  design_1_wrapper EP (
    .CTRL1_GT_0_grx_n        ( ep_grx_n ),
    .CTRL1_GT_0_grx_p        ( ep_grx_p ),
    .CTRL1_GT_0_gtx_n        ( ep_gtx_n ),
    .CTRL1_GT_0_gtx_p        ( ep_gtx_p ),
    .ctrl1_gt_refclk_0_clk_n ( gt_refclk_n ),
    .ctrl1_gt_refclk_0_clk_p ( gt_refclk_p )
    // cxl1_pm_0, C{0,1,4,5}_CH0_LPDDR5_0, sys_clk{0,4}_0 unconnected.
  );

  // ------------------------------------------------------------------
  // bind_ps_vip (pulled in above) runs its OWN full reset/clock sequence
  // in its own `initial` blocks the instant it binds: one block publishes
  // `ps_vip_api` into config_db immediately (time 0, no delay); two other
  // blocks separately drive pl_gen_reset(0)->#1us->pl_gen_reset(1) and
  // set_debug_level_info/por_reset(0)->#1us->por_reset(1)/clock-gen calls
  // (see ../tb/bind.ps_vip.sv lines ~140-174). So the vif is available
  // almost immediately, but the PS side isn't actually usable until those
  // ~1us reset sequences complete. We therefore (a) poll for the vif with
  // a timeout, then (b) wait an additional settling margin before issuing
  // any CSR transaction - this two-step ordering is the fix for an
  // earlier draft that read/wrote CSRs before deassertion completed.
  // ------------------------------------------------------------------
  virtual ps_vip_api_if ps_vip_api;

  initial begin
    fork
      begin
        while (!uvm_config_db#(virtual ps_vip_api_if)::get(null, "", "ps_vip_api", ps_vip_api))
          #100ns;
      end
      begin
        #10us;
        `uvm_fatal("BOARD", "Timed out waiting for 'ps_vip_api' in config_db - bind_ps_vip did not run, or module name 'versal_cips_ps_vip_0' did not resolve for this design's ps_wizard-based hierarchy (see UNRESOLVED item 1 above)")
      end
    join_any
    disable fork;
    `uvm_info("BOARD", "ps_vip_api acquired from config_db", UVM_NONE)

    // Settling margin past bind_ps_vip's own ~1-2us internal reset/clock
    // sequence (2 x #1us delays plus clock-gen calls) before touching CSRs.
    #3us;

    `uvm_info("BOARD", "Running CSR sanity check", UVM_NONE)
    // csr_sanity_test.vh declares locals, so it gets its own block scope.
    begin
      `include "csr_sanity_test.vh"
    end

    `uvm_info("BOARD", "CSR sanity check complete", UVM_NONE)
    $finish;
  end

  initial begin
    if ($test$plusargs("dump_all")) begin
`ifdef VCS
      $vcdplusfile("board.vpd"); $vcdpluson; $vcdplusflush;
`else
      $dumpfile("board.vcd"); $dumpvars(0, board);
`endif
    end
  end

endmodule

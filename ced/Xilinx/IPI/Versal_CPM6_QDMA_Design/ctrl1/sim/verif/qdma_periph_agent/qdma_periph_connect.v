////////////////////////////////////////////////////////////////////////
// Copyright (C) 2026, Advanced Micro Devices, Inc. All rights reserved
// Portions of this file consist of AI-generated content.
//
// Licensed under the Apache License, Version 2.0 (the "License"). You may
// not use this file except in compliance with the License. A copy of the
// License is located at
//
//  http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS, WITHOUT
// WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the
// License for the specific language governing permissions and limitations
// under the License.
////////////////////////////////////////////////////////////////////////

// qdma_periph_connect.v -- instantiates bind_qdma_periph (defined in
// bind.qdma_periph.sv) with explicit hierarchical port connections.
// Elaborated as its own additional -top target, no SV bind -- same pattern as
// the generated xlnoc_connect_gen.v.
module qdma_periph_connect ();
  bind_qdma_periph bind_qdma_periph_inst (
    .ps_wizard_0_pl0_ref_clk(`XLNOC_DUT_INST.ctrl1_ep_i.ps_wizard_0_pl0_ref_clk),
    .proc_sys_reset_0_peripheral_aresetn(`XLNOC_DUT_INST.ctrl1_ep_i.proc_sys_reset_0_peripheral_aresetn),
    .qdma_s_axi_mem_AWADDR(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_AWADDR),
    .qdma_s_axi_mem_AWBURST(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_AWBURST),
    .qdma_s_axi_mem_AWCACHE(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_AWCACHE),
    .qdma_s_axi_mem_AWID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_AWID),
    .qdma_s_axi_mem_AWLEN(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_AWLEN),
    .qdma_s_axi_mem_AWLOCK(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_AWLOCK),
    .qdma_s_axi_mem_AWPROT(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_AWPROT),
    .qdma_s_axi_mem_AWQOS(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_AWQOS),
    .qdma_s_axi_mem_AWREADY(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_AWREADY),
    .qdma_s_axi_mem_AWSIZE(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_AWSIZE),
    .qdma_s_axi_mem_AWUSER(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_AWUSER),
    .qdma_s_axi_mem_AWVALID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_AWVALID),
    .qdma_s_axi_mem_WDATA(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_WDATA),
    .qdma_s_axi_mem_WLAST(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_WLAST),
    .qdma_s_axi_mem_WREADY(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_WREADY),
    .qdma_s_axi_mem_WSTRB(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_WSTRB),
    .qdma_s_axi_mem_WVALID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_WVALID),
    .qdma_s_axi_mem_BID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_BID),
    .qdma_s_axi_mem_BREADY(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_BREADY),
    .qdma_s_axi_mem_BRESP(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_BRESP),
    .qdma_s_axi_mem_BVALID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_BVALID),
    .qdma_s_axi_mem_ARADDR(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_ARADDR),
    .qdma_s_axi_mem_ARBURST(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_ARBURST),
    .qdma_s_axi_mem_ARCACHE(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_ARCACHE),
    .qdma_s_axi_mem_ARID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_ARID),
    .qdma_s_axi_mem_ARLEN(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_ARLEN),
    .qdma_s_axi_mem_ARLOCK(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_ARLOCK),
    .qdma_s_axi_mem_ARPROT(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_ARPROT),
    .qdma_s_axi_mem_ARQOS(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_ARQOS),
    .qdma_s_axi_mem_ARREADY(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_ARREADY),
    .qdma_s_axi_mem_ARSIZE(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_ARSIZE),
    .qdma_s_axi_mem_ARUSER(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_ARUSER),
    .qdma_s_axi_mem_ARVALID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_ARVALID),
    .qdma_s_axi_mem_RDATA(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_RDATA),
    .qdma_s_axi_mem_RID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_RID),
    .qdma_s_axi_mem_RLAST(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_RLAST),
    .qdma_s_axi_mem_RREADY(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_RREADY),
    .qdma_s_axi_mem_RRESP(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_RRESP),
    .qdma_s_axi_mem_RVALID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_mem_RVALID),
    .qdma_s_axi_reg_AWADDR(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_AWADDR),
    .qdma_s_axi_reg_AWBURST(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_AWBURST),
    .qdma_s_axi_reg_AWCACHE(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_AWCACHE),
    .qdma_s_axi_reg_AWLEN(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_AWLEN),
    .qdma_s_axi_reg_AWLOCK(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_AWLOCK),
    .qdma_s_axi_reg_AWPROT(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_AWPROT),
    .qdma_s_axi_reg_AWQOS(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_AWQOS),
    .qdma_s_axi_reg_AWREADY(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_AWREADY),
    .qdma_s_axi_reg_AWSIZE(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_AWSIZE),
    .qdma_s_axi_reg_AWUSER(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_AWUSER),
    .qdma_s_axi_reg_AWVALID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_AWVALID),
    .qdma_s_axi_reg_WDATA(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_WDATA),
    .qdma_s_axi_reg_WLAST(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_WLAST),
    .qdma_s_axi_reg_WREADY(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_WREADY),
    .qdma_s_axi_reg_WSTRB(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_WSTRB),
    .qdma_s_axi_reg_WVALID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_WVALID),
    .qdma_s_axi_reg_BREADY(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_BREADY),
    .qdma_s_axi_reg_BRESP(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_BRESP),
    .qdma_s_axi_reg_BVALID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_BVALID),
    .qdma_s_axi_reg_ARADDR(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_ARADDR),
    .qdma_s_axi_reg_ARBURST(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_ARBURST),
    .qdma_s_axi_reg_ARCACHE(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_ARCACHE),
    .qdma_s_axi_reg_ARLEN(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_ARLEN),
    .qdma_s_axi_reg_ARLOCK(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_ARLOCK),
    .qdma_s_axi_reg_ARPROT(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_ARPROT),
    .qdma_s_axi_reg_ARQOS(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_ARQOS),
    .qdma_s_axi_reg_ARREADY(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_ARREADY),
    .qdma_s_axi_reg_ARSIZE(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_ARSIZE),
    .qdma_s_axi_reg_ARUSER(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_ARUSER),
    .qdma_s_axi_reg_ARVALID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_ARVALID),
    .qdma_s_axi_reg_RDATA(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_RDATA),
    .qdma_s_axi_reg_RLAST(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_RLAST),
    .qdma_s_axi_reg_RREADY(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_RREADY),
    .qdma_s_axi_reg_RRESP(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_RRESP),
    .qdma_s_axi_reg_RVALID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_s_axi_reg_RVALID),
    .qdma_M_AXIL_DBI_AWADDR(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_AWADDR),
    .qdma_M_AXIL_DBI_AWPROT(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_AWPROT),
    .qdma_M_AXIL_DBI_AWREADY(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_AWREADY),
    .qdma_M_AXIL_DBI_AWUSER(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_AWUSER),
    .qdma_M_AXIL_DBI_AWVALID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_AWVALID),
    .qdma_M_AXIL_DBI_WDATA(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_WDATA),
    .qdma_M_AXIL_DBI_WREADY(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_WREADY),
    .qdma_M_AXIL_DBI_WSTRB(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_WSTRB),
    .qdma_M_AXIL_DBI_WUSER(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_WUSER),
    .qdma_M_AXIL_DBI_WVALID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_WVALID),
    .qdma_M_AXIL_DBI_BREADY(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_BREADY),
    .qdma_M_AXIL_DBI_BRESP(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_BRESP),
    .qdma_M_AXIL_DBI_BVALID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_BVALID),
    .qdma_M_AXIL_DBI_ARADDR(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_ARADDR),
    .qdma_M_AXIL_DBI_ARPROT(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_ARPROT),
    .qdma_M_AXIL_DBI_ARREADY(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_ARREADY),
    .qdma_M_AXIL_DBI_ARUSER(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_ARUSER),
    .qdma_M_AXIL_DBI_ARVALID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_ARVALID),
    .qdma_M_AXIL_DBI_RDATA(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_RDATA),
    .qdma_M_AXIL_DBI_RREADY(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_RREADY),
    .qdma_M_AXIL_DBI_RRESP(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_RRESP),
    .qdma_M_AXIL_DBI_RUSER(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_RUSER),
    .qdma_M_AXIL_DBI_RVALID(`XLNOC_DUT_INST.ctrl1_ep_i.qdma_M_AXIL_DBI_RVALID),
    .cpm6_qdma_0_PCIE_MSIX_error(`XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0_PCIE_MSIX_error),
    .cpm6_qdma_0_PCIE_MSIX_func_num(`XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0_PCIE_MSIX_func_num),
    .cpm6_qdma_0_PCIE_MSIX_grant(`XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0_PCIE_MSIX_grant),
    .cpm6_qdma_0_PCIE_MSIX_operation(`XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0_PCIE_MSIX_operation),
    .cpm6_qdma_0_PCIE_MSIX_req(`XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0_PCIE_MSIX_req),
    .cpm6_qdma_0_PCIE_MSIX_vector_num(`XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0_PCIE_MSIX_vector_num),
    .cpm6_qdma_0_PCIE_MSIX_vfunc_active(`XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0_PCIE_MSIX_vfunc_active),
    .cpm6_qdma_0_PCIE_MSIX_vfunc_num(`XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0_PCIE_MSIX_vfunc_num)
  );

  // Descriptor status (tm_dsc_sts) for the periphery monitor. These signals are
  // internal to the cpm6_qdma instance (the block design does not bring them
  // out), so they are taken from it hierarchically, as qdma_boundary_probe_connect.v
  // does. This IP revision has no tm_dsc_sts_vio_* outputs; they read as 0.
  qdma_periph_tm_dsc_if tm_dsc_if ();
  assign tm_dsc_if.clk                     = `XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0.inst.cpm6_qdma_inst.axi_aclk;
  assign tm_dsc_if.rst_n                   = `XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0.inst.cpm6_qdma_inst.axi_aresetn;
  assign tm_dsc_if.tm_dsc_sts_vld          = `XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0.inst.cpm6_qdma_inst.tm_dsc_sts_vld;
  assign tm_dsc_if.tm_dsc_sts_byp          = `XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0.inst.cpm6_qdma_inst.tm_dsc_sts_byp;
  assign tm_dsc_if.tm_dsc_sts_qen          = `XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0.inst.cpm6_qdma_inst.tm_dsc_sts_qen;
  assign tm_dsc_if.tm_dsc_sts_dir          = `XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0.inst.cpm6_qdma_inst.tm_dsc_sts_dir;
  assign tm_dsc_if.tm_dsc_sts_mm           = `XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0.inst.cpm6_qdma_inst.tm_dsc_sts_mm;
  assign tm_dsc_if.tm_dsc_sts_error        = `XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0.inst.cpm6_qdma_inst.tm_dsc_sts_error;
  assign tm_dsc_if.tm_dsc_sts_qid          = `XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0.inst.cpm6_qdma_inst.tm_dsc_sts_qid;
  assign tm_dsc_if.tm_dsc_sts_avl          = `XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0.inst.cpm6_qdma_inst.tm_dsc_sts_avl;
  assign tm_dsc_if.tm_dsc_sts_port_id      = `XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0.inst.cpm6_qdma_inst.tm_dsc_sts_port_id;
  assign tm_dsc_if.tm_dsc_sts_qinv         = `XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0.inst.cpm6_qdma_inst.tm_dsc_sts_qinv;
  assign tm_dsc_if.tm_dsc_sts_irq_arm      = `XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0.inst.cpm6_qdma_inst.tm_dsc_sts_irq_arm;
  assign tm_dsc_if.tm_dsc_sts_func         = `XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0.inst.cpm6_qdma_inst.tm_dsc_sts_func;
  assign tm_dsc_if.tm_dsc_sts_pidx         = `XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0.inst.cpm6_qdma_inst.tm_dsc_sts_pidx;
  assign tm_dsc_if.tm_dsc_sts_rdy          = `XLNOC_DUT_INST.ctrl1_ep_i.cpm6_qdma_0.inst.cpm6_qdma_inst.tm_dsc_sts_rdy;
  assign tm_dsc_if.tm_dsc_sts_vio_dsc_crdt = 1'b0;
  assign tm_dsc_if.tm_dsc_sts_vio_en       = 1'b0;
  assign tm_dsc_if.tm_dsc_sts_vio_hw_db    = 1'b0;
  assign tm_dsc_if.tm_dsc_sts_vio_sw_db    = 1'b0;
  assign tm_dsc_if.tm_dsc_sts_vio_avl_flg  = 1'b0;
  initial uvm_pkg::uvm_config_db#(virtual qdma_periph_tm_dsc_if)::set(null, "*", "vif_tm_dsc_sts", tm_dsc_if);
endmodule

//Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
//Copyright 2022-2026 Advanced Micro Devices, Inc. All Rights Reserved.
//--------------------------------------------------------------------------------
//Design : xlnoc_connect
//Purpose: Connects the Vivado-generated 'xlnoc' NoC-switch sim model (the
//         secondary BD, compiled by compile.sh into xil_defaultlib) into this
//         CED's own testbench hierarchy via explicit hierarchical assigns,
//         through the XLNOC_DUT_INST macro (tb_top.ctrl_inst.dut_inst) rather
//         than a bare 'ctrl1_qdma_ep' prefix -- the original xlnoc_top.v's paths
//         assumed ctrl1_qdma_ep is elaborated as its own independent top-level
//         unit (Vivado's own stock elaborate.sh pattern), which does not match
//         this testbench's nested tb_top.ctrl_inst.dut_inst instantiation.
//         Elaborated as an additional -top alongside work.tb_top -- no SV bind.
//--------------------------------------------------------------------------------
`timescale 1 ps / 1 ps

module xlnoc_connect
   ();

  wire [0:0]nps_2_mnpp_w_credit_rdy_net;
  wire [7:0]nps_2_mnpp_w_credit_return_net;
  wire [181:0]nps_2_mnpp_w_flit_net;
  wire [7:0]nps_2_mnpp_w_valid_net;
  wire [0:0]nps_2_snpp_w_credit_rdy_net;
  wire [7:0]nps_2_snpp_w_credit_return_net;
  wire [181:0]nps_2_snpp_w_flit_net;
  wire [7:0]nps_2_snpp_w_valid_net;
  wire [0:0]nps_3_mnpp_s_credit_rdy_net;
  wire [7:0]nps_3_mnpp_s_credit_return_net;
  wire [181:0]nps_3_mnpp_s_flit_net;
  wire [7:0]nps_3_mnpp_s_valid_net;
  wire [0:0]nps_3_snpp_s_credit_rdy_net;
  wire [7:0]nps_3_snpp_s_credit_return_net;
  wire [181:0]nps_3_snpp_s_flit_net;
  wire [7:0]nps_3_snpp_s_valid_net;
  wire [0:0]nps_7_mnpp_n_credit_rdy_net;
  wire [7:0]nps_7_mnpp_n_credit_return_net;
  wire [181:0]nps_7_mnpp_n_flit_net;
  wire [7:0]nps_7_mnpp_n_valid_net;
  wire [0:0]nps_7_mnpp_w_credit_rdy_net;
  wire [7:0]nps_7_mnpp_w_credit_return_net;
  wire [181:0]nps_7_mnpp_w_flit_net;
  wire [7:0]nps_7_mnpp_w_valid_net;
  wire [0:0]nps_7_snpp_n_credit_rdy_net;
  wire [7:0]nps_7_snpp_n_credit_return_net;
  wire [181:0]nps_7_snpp_n_flit_net;
  wire [7:0]nps_7_snpp_n_valid_net;
  wire [0:0]nps_7_snpp_w_credit_rdy_net;
  wire [7:0]nps_7_snpp_w_credit_return_net;
  wire [181:0]nps_7_snpp_w_flit_net;
  wire [7:0]nps_7_snpp_w_valid_net;

  xlnoc xlnoc_i
       (.nps_2_MNPP_W_credit_rdy(nps_2_mnpp_w_credit_rdy_net),
        .nps_2_MNPP_W_credit_return(nps_2_mnpp_w_credit_return_net),
        .nps_2_MNPP_W_flit(nps_2_mnpp_w_flit_net),
        .nps_2_MNPP_W_valid(nps_2_mnpp_w_valid_net),
        .nps_2_SNPP_W_credit_rdy(nps_2_snpp_w_credit_rdy_net),
        .nps_2_SNPP_W_credit_return(nps_2_snpp_w_credit_return_net),
        .nps_2_SNPP_W_flit(nps_2_snpp_w_flit_net),
        .nps_2_SNPP_W_valid(nps_2_snpp_w_valid_net),
        .nps_3_MNPP_S_credit_rdy(nps_3_mnpp_s_credit_rdy_net),
        .nps_3_MNPP_S_credit_return(nps_3_mnpp_s_credit_return_net),
        .nps_3_MNPP_S_flit(nps_3_mnpp_s_flit_net),
        .nps_3_MNPP_S_valid(nps_3_mnpp_s_valid_net),
        .nps_3_SNPP_S_credit_rdy(nps_3_snpp_s_credit_rdy_net),
        .nps_3_SNPP_S_credit_return(nps_3_snpp_s_credit_return_net),
        .nps_3_SNPP_S_flit(nps_3_snpp_s_flit_net),
        .nps_3_SNPP_S_valid(nps_3_snpp_s_valid_net),
        .nps_7_MNPP_N_credit_rdy(nps_7_mnpp_n_credit_rdy_net),
        .nps_7_MNPP_N_credit_return(nps_7_mnpp_n_credit_return_net),
        .nps_7_MNPP_N_flit(nps_7_mnpp_n_flit_net),
        .nps_7_MNPP_N_valid(nps_7_mnpp_n_valid_net),
        .nps_7_MNPP_W_credit_rdy(nps_7_mnpp_w_credit_rdy_net),
        .nps_7_MNPP_W_credit_return(nps_7_mnpp_w_credit_return_net),
        .nps_7_MNPP_W_flit(nps_7_mnpp_w_flit_net),
        .nps_7_MNPP_W_valid(nps_7_mnpp_w_valid_net),
        .nps_7_SNPP_N_credit_rdy(nps_7_snpp_n_credit_rdy_net),
        .nps_7_SNPP_N_credit_return(nps_7_snpp_n_credit_return_net),
        .nps_7_SNPP_N_flit(nps_7_snpp_n_flit_net),
        .nps_7_SNPP_N_valid(nps_7_snpp_n_valid_net),
        .nps_7_SNPP_W_credit_rdy(nps_7_snpp_w_credit_rdy_net),
        .nps_7_SNPP_W_credit_return(nps_7_snpp_w_credit_return_net),
        .nps_7_SNPP_W_flit(nps_7_snpp_w_flit_net),
        .nps_7_SNPP_W_valid(nps_7_snpp_w_valid_net));

assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m00_axi_nsu_if_noc_npp_in_noc_credit_rdy = nps_2_mnpp_w_credit_rdy_net;
assign nps_2_mnpp_w_credit_return_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m00_axi_nsu_if_noc_npp_in_noc_credit_return;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m00_axi_nsu_if_noc_npp_in_noc_flit = nps_2_mnpp_w_flit_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m00_axi_nsu_if_noc_npp_in_noc_valid = nps_2_mnpp_w_valid_net;
assign nps_2_snpp_w_credit_rdy_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m00_axi_nsu_if_noc_npp_out_noc_credit_rdy;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m00_axi_nsu_if_noc_npp_out_noc_credit_return = nps_2_snpp_w_credit_return_net;
assign nps_2_snpp_w_flit_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m00_axi_nsu_if_noc_npp_out_noc_flit;
assign nps_2_snpp_w_valid_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m00_axi_nsu_if_noc_npp_out_noc_valid;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m01_axi_nsu_if_noc_npp_in_noc_credit_rdy = nps_3_mnpp_s_credit_rdy_net;
assign nps_3_mnpp_s_credit_return_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m01_axi_nsu_if_noc_npp_in_noc_credit_return;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m01_axi_nsu_if_noc_npp_in_noc_flit = nps_3_mnpp_s_flit_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m01_axi_nsu_if_noc_npp_in_noc_valid = nps_3_mnpp_s_valid_net;
assign nps_3_snpp_s_credit_rdy_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m01_axi_nsu_if_noc_npp_out_noc_credit_rdy;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m01_axi_nsu_if_noc_npp_out_noc_credit_return = nps_3_snpp_s_credit_return_net;
assign nps_3_snpp_s_flit_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m01_axi_nsu_if_noc_npp_out_noc_flit;
assign nps_3_snpp_s_valid_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m01_axi_nsu_if_noc_npp_out_noc_valid;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s01_axi_nmu_if_noc_npp_in_noc_credit_rdy = nps_7_mnpp_n_credit_rdy_net;
assign nps_7_mnpp_n_credit_return_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s01_axi_nmu_if_noc_npp_in_noc_credit_return;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s01_axi_nmu_if_noc_npp_in_noc_flit = nps_7_mnpp_n_flit_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s01_axi_nmu_if_noc_npp_in_noc_valid = nps_7_mnpp_n_valid_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s00_axi_nmu_if_noc_npp_in_noc_credit_rdy = nps_7_mnpp_w_credit_rdy_net;
assign nps_7_mnpp_w_credit_return_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s00_axi_nmu_if_noc_npp_in_noc_credit_return;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s00_axi_nmu_if_noc_npp_in_noc_flit = nps_7_mnpp_w_flit_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s00_axi_nmu_if_noc_npp_in_noc_valid = nps_7_mnpp_w_valid_net;
assign nps_7_snpp_n_credit_rdy_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s01_axi_nmu_if_noc_npp_out_noc_credit_rdy;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s01_axi_nmu_if_noc_npp_out_noc_credit_return = nps_7_snpp_n_credit_return_net;
assign nps_7_snpp_n_flit_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s01_axi_nmu_if_noc_npp_out_noc_flit;
assign nps_7_snpp_n_valid_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s01_axi_nmu_if_noc_npp_out_noc_valid;
assign nps_7_snpp_w_credit_rdy_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s00_axi_nmu_if_noc_npp_out_noc_credit_rdy;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s00_axi_nmu_if_noc_npp_out_noc_credit_return = nps_7_snpp_w_credit_return_net;
assign nps_7_snpp_w_flit_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s00_axi_nmu_if_noc_npp_out_noc_flit;
assign nps_7_snpp_w_valid_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s00_axi_nmu_if_noc_npp_out_noc_valid;

endmodule

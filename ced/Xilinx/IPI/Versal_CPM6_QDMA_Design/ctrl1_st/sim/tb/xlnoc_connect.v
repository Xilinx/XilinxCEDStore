//Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
//Copyright 2022-2026 Advanced Micro Devices, Inc. All Rights Reserved.
//--------------------------------------------------------------------------------
//Design : xlnoc_connect
//Purpose: Connects the Vivado-generated 'xlnoc' NoC-switch sim model (the
//         secondary BD, compiled by compile.sh into xil_defaultlib) into this
//         CED's own testbench hierarchy via explicit hierarchical assigns,
//         through the XLNOC_DUT_INST macro (tb_top.ctrl_inst.dut_inst) rather
//         than a bare 'ctrl1_qdma_st_ep' prefix -- the original xlnoc_top.v's
//         paths assumed ctrl1_qdma_st_ep is elaborated as its own independent
//         top-level unit (Vivado's own stock elaborate.sh pattern), which does
//         not match this testbench's nested tb_top.ctrl_inst.dut_inst
//         instantiation. Elaborated as an additional -top alongside work.tb_top
//         -- no SV bind.
//--------------------------------------------------------------------------------
`timescale 1 ps / 1 ps

module xlnoc_connect
   ();

  wire [0:0]nps_0_mnpp_s_credit_rdy_net;
  wire [7:0]nps_0_mnpp_s_credit_return_net;
  wire [181:0]nps_0_mnpp_s_flit_net;
  wire [7:0]nps_0_mnpp_s_valid_net;
  wire [0:0]nps_0_snpp_s_credit_rdy_net;
  wire [7:0]nps_0_snpp_s_credit_return_net;
  wire [181:0]nps_0_snpp_s_flit_net;
  wire [7:0]nps_0_snpp_s_valid_net;
  wire [0:0]nps_10_mnpp_n_credit_rdy_net;
  wire [7:0]nps_10_mnpp_n_credit_return_net;
  wire [181:0]nps_10_mnpp_n_flit_net;
  wire [7:0]nps_10_mnpp_n_valid_net;
  wire [0:0]nps_10_snpp_n_credit_rdy_net;
  wire [7:0]nps_10_snpp_n_credit_return_net;
  wire [181:0]nps_10_snpp_n_flit_net;
  wire [7:0]nps_10_snpp_n_valid_net;
  wire [0:0]nps_11_mnpp_s_credit_rdy_net;
  wire [7:0]nps_11_mnpp_s_credit_return_net;
  wire [181:0]nps_11_mnpp_s_flit_net;
  wire [7:0]nps_11_mnpp_s_valid_net;
  wire [0:0]nps_11_snpp_s_credit_rdy_net;
  wire [7:0]nps_11_snpp_s_credit_return_net;
  wire [181:0]nps_11_snpp_s_flit_net;
  wire [7:0]nps_11_snpp_s_valid_net;
  wire [0:0]nps_12_mnpp_n_credit_rdy_net;
  wire [7:0]nps_12_mnpp_n_credit_return_net;
  wire [181:0]nps_12_mnpp_n_flit_net;
  wire [7:0]nps_12_mnpp_n_valid_net;
  wire [0:0]nps_12_mnpp_w_credit_rdy_net;
  wire [7:0]nps_12_mnpp_w_credit_return_net;
  wire [181:0]nps_12_mnpp_w_flit_net;
  wire [7:0]nps_12_mnpp_w_valid_net;
  wire [0:0]nps_12_snpp_n_credit_rdy_net;
  wire [7:0]nps_12_snpp_n_credit_return_net;
  wire [181:0]nps_12_snpp_n_flit_net;
  wire [7:0]nps_12_snpp_n_valid_net;
  wire [0:0]nps_12_snpp_w_credit_rdy_net;
  wire [7:0]nps_12_snpp_w_credit_return_net;
  wire [181:0]nps_12_snpp_w_flit_net;
  wire [7:0]nps_12_snpp_w_valid_net;
  wire [0:0]nps_14_mnpp_n_credit_rdy_net;
  wire [7:0]nps_14_mnpp_n_credit_return_net;
  wire [181:0]nps_14_mnpp_n_flit_net;
  wire [7:0]nps_14_mnpp_n_valid_net;
  wire [0:0]nps_14_snpp_n_credit_rdy_net;
  wire [7:0]nps_14_snpp_n_credit_return_net;
  wire [181:0]nps_14_snpp_n_flit_net;
  wire [7:0]nps_14_snpp_n_valid_net;
  wire [0:0]nps_1_mnpp_s_credit_rdy_net;
  wire [7:0]nps_1_mnpp_s_credit_return_net;
  wire [181:0]nps_1_mnpp_s_flit_net;
  wire [7:0]nps_1_mnpp_s_valid_net;
  wire [0:0]nps_1_snpp_s_credit_rdy_net;
  wire [7:0]nps_1_snpp_s_credit_return_net;
  wire [181:0]nps_1_snpp_s_flit_net;
  wire [7:0]nps_1_snpp_s_valid_net;
  wire [0:0]nps_2_mnpp_n_credit_rdy_net;
  wire [7:0]nps_2_mnpp_n_credit_return_net;
  wire [181:0]nps_2_mnpp_n_flit_net;
  wire [7:0]nps_2_mnpp_n_valid_net;
  wire [0:0]nps_2_mnpp_w_credit_rdy_net;
  wire [7:0]nps_2_mnpp_w_credit_return_net;
  wire [181:0]nps_2_mnpp_w_flit_net;
  wire [7:0]nps_2_mnpp_w_valid_net;
  wire [0:0]nps_2_snpp_n_credit_rdy_net;
  wire [7:0]nps_2_snpp_n_credit_return_net;
  wire [181:0]nps_2_snpp_n_flit_net;
  wire [7:0]nps_2_snpp_n_valid_net;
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
  wire [0:0]nps_5_mnpp_s_credit_rdy_net;
  wire [7:0]nps_5_mnpp_s_credit_return_net;
  wire [181:0]nps_5_mnpp_s_flit_net;
  wire [7:0]nps_5_mnpp_s_valid_net;
  wire [0:0]nps_5_snpp_s_credit_rdy_net;
  wire [7:0]nps_5_snpp_s_credit_return_net;
  wire [181:0]nps_5_snpp_s_flit_net;
  wire [7:0]nps_5_snpp_s_valid_net;
  wire [0:0]nps_8_mnpp_n_credit_rdy_net;
  wire [7:0]nps_8_mnpp_n_credit_return_net;
  wire [181:0]nps_8_mnpp_n_flit_net;
  wire [7:0]nps_8_mnpp_n_valid_net;
  wire [0:0]nps_8_snpp_n_credit_rdy_net;
  wire [7:0]nps_8_snpp_n_credit_return_net;
  wire [181:0]nps_8_snpp_n_flit_net;
  wire [7:0]nps_8_snpp_n_valid_net;

  xlnoc xlnoc_i
       (.nps_0_MNPP_S_credit_rdy(nps_0_mnpp_s_credit_rdy_net),
        .nps_0_MNPP_S_credit_return(nps_0_mnpp_s_credit_return_net),
        .nps_0_MNPP_S_flit(nps_0_mnpp_s_flit_net),
        .nps_0_MNPP_S_valid(nps_0_mnpp_s_valid_net),
        .nps_0_SNPP_S_credit_rdy(nps_0_snpp_s_credit_rdy_net),
        .nps_0_SNPP_S_credit_return(nps_0_snpp_s_credit_return_net),
        .nps_0_SNPP_S_flit(nps_0_snpp_s_flit_net),
        .nps_0_SNPP_S_valid(nps_0_snpp_s_valid_net),
        .nps_10_MNPP_N_credit_rdy(nps_10_mnpp_n_credit_rdy_net),
        .nps_10_MNPP_N_credit_return(nps_10_mnpp_n_credit_return_net),
        .nps_10_MNPP_N_flit(nps_10_mnpp_n_flit_net),
        .nps_10_MNPP_N_valid(nps_10_mnpp_n_valid_net),
        .nps_10_SNPP_N_credit_rdy(nps_10_snpp_n_credit_rdy_net),
        .nps_10_SNPP_N_credit_return(nps_10_snpp_n_credit_return_net),
        .nps_10_SNPP_N_flit(nps_10_snpp_n_flit_net),
        .nps_10_SNPP_N_valid(nps_10_snpp_n_valid_net),
        .nps_11_MNPP_S_credit_rdy(nps_11_mnpp_s_credit_rdy_net),
        .nps_11_MNPP_S_credit_return(nps_11_mnpp_s_credit_return_net),
        .nps_11_MNPP_S_flit(nps_11_mnpp_s_flit_net),
        .nps_11_MNPP_S_valid(nps_11_mnpp_s_valid_net),
        .nps_11_SNPP_S_credit_rdy(nps_11_snpp_s_credit_rdy_net),
        .nps_11_SNPP_S_credit_return(nps_11_snpp_s_credit_return_net),
        .nps_11_SNPP_S_flit(nps_11_snpp_s_flit_net),
        .nps_11_SNPP_S_valid(nps_11_snpp_s_valid_net),
        .nps_12_MNPP_N_credit_rdy(nps_12_mnpp_n_credit_rdy_net),
        .nps_12_MNPP_N_credit_return(nps_12_mnpp_n_credit_return_net),
        .nps_12_MNPP_N_flit(nps_12_mnpp_n_flit_net),
        .nps_12_MNPP_N_valid(nps_12_mnpp_n_valid_net),
        .nps_12_MNPP_W_credit_rdy(nps_12_mnpp_w_credit_rdy_net),
        .nps_12_MNPP_W_credit_return(nps_12_mnpp_w_credit_return_net),
        .nps_12_MNPP_W_flit(nps_12_mnpp_w_flit_net),
        .nps_12_MNPP_W_valid(nps_12_mnpp_w_valid_net),
        .nps_12_SNPP_N_credit_rdy(nps_12_snpp_n_credit_rdy_net),
        .nps_12_SNPP_N_credit_return(nps_12_snpp_n_credit_return_net),
        .nps_12_SNPP_N_flit(nps_12_snpp_n_flit_net),
        .nps_12_SNPP_N_valid(nps_12_snpp_n_valid_net),
        .nps_12_SNPP_W_credit_rdy(nps_12_snpp_w_credit_rdy_net),
        .nps_12_SNPP_W_credit_return(nps_12_snpp_w_credit_return_net),
        .nps_12_SNPP_W_flit(nps_12_snpp_w_flit_net),
        .nps_12_SNPP_W_valid(nps_12_snpp_w_valid_net),
        .nps_14_MNPP_N_credit_rdy(nps_14_mnpp_n_credit_rdy_net),
        .nps_14_MNPP_N_credit_return(nps_14_mnpp_n_credit_return_net),
        .nps_14_MNPP_N_flit(nps_14_mnpp_n_flit_net),
        .nps_14_MNPP_N_valid(nps_14_mnpp_n_valid_net),
        .nps_14_SNPP_N_credit_rdy(nps_14_snpp_n_credit_rdy_net),
        .nps_14_SNPP_N_credit_return(nps_14_snpp_n_credit_return_net),
        .nps_14_SNPP_N_flit(nps_14_snpp_n_flit_net),
        .nps_14_SNPP_N_valid(nps_14_snpp_n_valid_net),
        .nps_1_MNPP_S_credit_rdy(nps_1_mnpp_s_credit_rdy_net),
        .nps_1_MNPP_S_credit_return(nps_1_mnpp_s_credit_return_net),
        .nps_1_MNPP_S_flit(nps_1_mnpp_s_flit_net),
        .nps_1_MNPP_S_valid(nps_1_mnpp_s_valid_net),
        .nps_1_SNPP_S_credit_rdy(nps_1_snpp_s_credit_rdy_net),
        .nps_1_SNPP_S_credit_return(nps_1_snpp_s_credit_return_net),
        .nps_1_SNPP_S_flit(nps_1_snpp_s_flit_net),
        .nps_1_SNPP_S_valid(nps_1_snpp_s_valid_net),
        .nps_2_MNPP_N_credit_rdy(nps_2_mnpp_n_credit_rdy_net),
        .nps_2_MNPP_N_credit_return(nps_2_mnpp_n_credit_return_net),
        .nps_2_MNPP_N_flit(nps_2_mnpp_n_flit_net),
        .nps_2_MNPP_N_valid(nps_2_mnpp_n_valid_net),
        .nps_2_MNPP_W_credit_rdy(nps_2_mnpp_w_credit_rdy_net),
        .nps_2_MNPP_W_credit_return(nps_2_mnpp_w_credit_return_net),
        .nps_2_MNPP_W_flit(nps_2_mnpp_w_flit_net),
        .nps_2_MNPP_W_valid(nps_2_mnpp_w_valid_net),
        .nps_2_SNPP_N_credit_rdy(nps_2_snpp_n_credit_rdy_net),
        .nps_2_SNPP_N_credit_return(nps_2_snpp_n_credit_return_net),
        .nps_2_SNPP_N_flit(nps_2_snpp_n_flit_net),
        .nps_2_SNPP_N_valid(nps_2_snpp_n_valid_net),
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
        .nps_5_MNPP_S_credit_rdy(nps_5_mnpp_s_credit_rdy_net),
        .nps_5_MNPP_S_credit_return(nps_5_mnpp_s_credit_return_net),
        .nps_5_MNPP_S_flit(nps_5_mnpp_s_flit_net),
        .nps_5_MNPP_S_valid(nps_5_mnpp_s_valid_net),
        .nps_5_SNPP_S_credit_rdy(nps_5_snpp_s_credit_rdy_net),
        .nps_5_SNPP_S_credit_return(nps_5_snpp_s_credit_return_net),
        .nps_5_SNPP_S_flit(nps_5_snpp_s_flit_net),
        .nps_5_SNPP_S_valid(nps_5_snpp_s_valid_net),
        .nps_8_MNPP_N_credit_rdy(nps_8_mnpp_n_credit_rdy_net),
        .nps_8_MNPP_N_credit_return(nps_8_mnpp_n_credit_return_net),
        .nps_8_MNPP_N_flit(nps_8_mnpp_n_flit_net),
        .nps_8_MNPP_N_valid(nps_8_mnpp_n_valid_net),
        .nps_8_SNPP_N_credit_rdy(nps_8_snpp_n_credit_rdy_net),
        .nps_8_SNPP_N_credit_return(nps_8_snpp_n_credit_return_net),
        .nps_8_SNPP_N_flit(nps_8_snpp_n_flit_net),
        .nps_8_SNPP_N_valid(nps_8_snpp_n_valid_net));

assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s08_axi_rpu_if_noc_npp_in_noc_credit_rdy = nps_0_mnpp_s_credit_rdy_net;
assign nps_0_mnpp_s_credit_return_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s08_axi_rpu_if_noc_npp_in_noc_credit_return;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s08_axi_rpu_if_noc_npp_in_noc_flit = nps_0_mnpp_s_flit_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s08_axi_rpu_if_noc_npp_in_noc_valid = nps_0_mnpp_s_valid_net;
assign nps_0_snpp_s_credit_rdy_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s08_axi_rpu_if_noc_npp_out_noc_credit_rdy;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s08_axi_rpu_if_noc_npp_out_noc_credit_return = nps_0_snpp_s_credit_return_net;
assign nps_0_snpp_s_flit_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s08_axi_rpu_if_noc_npp_out_noc_flit;
assign nps_0_snpp_s_valid_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s08_axi_rpu_if_noc_npp_out_noc_valid;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s05_axi_nmu_if_noc_npp_in_noc_credit_rdy = nps_10_mnpp_n_credit_rdy_net;
assign nps_10_mnpp_n_credit_return_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s05_axi_nmu_if_noc_npp_in_noc_credit_return;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s05_axi_nmu_if_noc_npp_in_noc_flit = nps_10_mnpp_n_flit_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s05_axi_nmu_if_noc_npp_in_noc_valid = nps_10_mnpp_n_valid_net;
assign nps_10_snpp_n_credit_rdy_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s05_axi_nmu_if_noc_npp_out_noc_credit_rdy;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s05_axi_nmu_if_noc_npp_out_noc_credit_return = nps_10_snpp_n_credit_return_net;
assign nps_10_snpp_n_flit_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s05_axi_nmu_if_noc_npp_out_noc_flit;
assign nps_10_snpp_n_valid_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s05_axi_nmu_if_noc_npp_out_noc_valid;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s03_axi_nmu_if_noc_npp_in_noc_credit_rdy = nps_11_mnpp_s_credit_rdy_net;
assign nps_11_mnpp_s_credit_return_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s03_axi_nmu_if_noc_npp_in_noc_credit_return;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s03_axi_nmu_if_noc_npp_in_noc_flit = nps_11_mnpp_s_flit_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s03_axi_nmu_if_noc_npp_in_noc_valid = nps_11_mnpp_s_valid_net;
assign nps_11_snpp_s_credit_rdy_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s03_axi_nmu_if_noc_npp_out_noc_credit_rdy;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s03_axi_nmu_if_noc_npp_out_noc_credit_return = nps_11_snpp_s_credit_return_net;
assign nps_11_snpp_s_flit_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s03_axi_nmu_if_noc_npp_out_noc_flit;
assign nps_11_snpp_s_valid_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s03_axi_nmu_if_noc_npp_out_noc_valid;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s01_axi_nmu_if_noc_npp_in_noc_credit_rdy = nps_12_mnpp_n_credit_rdy_net;
assign nps_12_mnpp_n_credit_return_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s01_axi_nmu_if_noc_npp_in_noc_credit_return;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s01_axi_nmu_if_noc_npp_in_noc_flit = nps_12_mnpp_n_flit_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s01_axi_nmu_if_noc_npp_in_noc_valid = nps_12_mnpp_n_valid_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s00_axi_nmu_if_noc_npp_in_noc_credit_rdy = nps_12_mnpp_w_credit_rdy_net;
assign nps_12_mnpp_w_credit_return_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s00_axi_nmu_if_noc_npp_in_noc_credit_return;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s00_axi_nmu_if_noc_npp_in_noc_flit = nps_12_mnpp_w_flit_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s00_axi_nmu_if_noc_npp_in_noc_valid = nps_12_mnpp_w_valid_net;
assign nps_12_snpp_n_credit_rdy_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s01_axi_nmu_if_noc_npp_out_noc_credit_rdy;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s01_axi_nmu_if_noc_npp_out_noc_credit_return = nps_12_snpp_n_credit_return_net;
assign nps_12_snpp_n_flit_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s01_axi_nmu_if_noc_npp_out_noc_flit;
assign nps_12_snpp_n_valid_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s01_axi_nmu_if_noc_npp_out_noc_valid;
assign nps_12_snpp_w_credit_rdy_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s00_axi_nmu_if_noc_npp_out_noc_credit_rdy;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s00_axi_nmu_if_noc_npp_out_noc_credit_return = nps_12_snpp_w_credit_return_net;
assign nps_12_snpp_w_flit_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s00_axi_nmu_if_noc_npp_out_noc_flit;
assign nps_12_snpp_w_valid_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s00_axi_nmu_if_noc_npp_out_noc_valid;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s04_axi_nmu_if_noc_npp_in_noc_credit_rdy = nps_14_mnpp_n_credit_rdy_net;
assign nps_14_mnpp_n_credit_return_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s04_axi_nmu_if_noc_npp_in_noc_credit_return;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s04_axi_nmu_if_noc_npp_in_noc_flit = nps_14_mnpp_n_flit_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s04_axi_nmu_if_noc_npp_in_noc_valid = nps_14_mnpp_n_valid_net;
assign nps_14_snpp_n_credit_rdy_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s04_axi_nmu_if_noc_npp_out_noc_credit_rdy;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s04_axi_nmu_if_noc_npp_out_noc_credit_return = nps_14_snpp_n_credit_return_net;
assign nps_14_snpp_n_flit_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s04_axi_nmu_if_noc_npp_out_noc_flit;
assign nps_14_snpp_n_valid_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s04_axi_nmu_if_noc_npp_out_noc_valid;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s06_axi_nmu_if_noc_npp_in_noc_credit_rdy = nps_1_mnpp_s_credit_rdy_net;
assign nps_1_mnpp_s_credit_return_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s06_axi_nmu_if_noc_npp_in_noc_credit_return;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s06_axi_nmu_if_noc_npp_in_noc_flit = nps_1_mnpp_s_flit_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s06_axi_nmu_if_noc_npp_in_noc_valid = nps_1_mnpp_s_valid_net;
assign nps_1_snpp_s_credit_rdy_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s06_axi_nmu_if_noc_npp_out_noc_credit_rdy;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s06_axi_nmu_if_noc_npp_out_noc_credit_return = nps_1_snpp_s_credit_return_net;
assign nps_1_snpp_s_flit_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s06_axi_nmu_if_noc_npp_out_noc_flit;
assign nps_1_snpp_s_valid_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s06_axi_nmu_if_noc_npp_out_noc_valid;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s09_axi_nmu_if_noc_npp_in_noc_credit_rdy = nps_2_mnpp_n_credit_rdy_net;
assign nps_2_mnpp_n_credit_return_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s09_axi_nmu_if_noc_npp_in_noc_credit_return;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s09_axi_nmu_if_noc_npp_in_noc_flit = nps_2_mnpp_n_flit_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s09_axi_nmu_if_noc_npp_in_noc_valid = nps_2_mnpp_n_valid_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m00_axi_nsu_if_noc_npp_in_noc_credit_rdy = nps_2_mnpp_w_credit_rdy_net;
assign nps_2_mnpp_w_credit_return_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m00_axi_nsu_if_noc_npp_in_noc_credit_return;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m00_axi_nsu_if_noc_npp_in_noc_flit = nps_2_mnpp_w_flit_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m00_axi_nsu_if_noc_npp_in_noc_valid = nps_2_mnpp_w_valid_net;
assign nps_2_snpp_n_credit_rdy_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s09_axi_nmu_if_noc_npp_out_noc_credit_rdy;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s09_axi_nmu_if_noc_npp_out_noc_credit_return = nps_2_snpp_n_credit_return_net;
assign nps_2_snpp_n_flit_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s09_axi_nmu_if_noc_npp_out_noc_flit;
assign nps_2_snpp_n_valid_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s09_axi_nmu_if_noc_npp_out_noc_valid;
assign nps_2_snpp_w_credit_rdy_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m00_axi_nsu_if_noc_npp_out_noc_credit_rdy;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m00_axi_nsu_if_noc_npp_out_noc_credit_return = nps_2_snpp_w_credit_return_net;
assign nps_2_snpp_w_flit_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m00_axi_nsu_if_noc_npp_out_noc_flit;
assign nps_2_snpp_w_valid_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m00_axi_nsu_if_noc_npp_out_noc_valid;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s07_axi_nmu_if_noc_npp_in_noc_credit_rdy = nps_3_mnpp_s_credit_rdy_net;
assign nps_3_mnpp_s_credit_return_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s07_axi_nmu_if_noc_npp_in_noc_credit_return;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s07_axi_nmu_if_noc_npp_in_noc_flit = nps_3_mnpp_s_flit_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s07_axi_nmu_if_noc_npp_in_noc_valid = nps_3_mnpp_s_valid_net;
assign nps_3_snpp_s_credit_rdy_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s07_axi_nmu_if_noc_npp_out_noc_credit_rdy;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s07_axi_nmu_if_noc_npp_out_noc_credit_return = nps_3_snpp_s_credit_return_net;
assign nps_3_snpp_s_flit_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s07_axi_nmu_if_noc_npp_out_noc_flit;
assign nps_3_snpp_s_valid_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s07_axi_nmu_if_noc_npp_out_noc_valid;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m01_axi_nsu_if_noc_npp_in_noc_credit_rdy = nps_5_mnpp_s_credit_rdy_net;
assign nps_5_mnpp_s_credit_return_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m01_axi_nsu_if_noc_npp_in_noc_credit_return;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m01_axi_nsu_if_noc_npp_in_noc_flit = nps_5_mnpp_s_flit_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m01_axi_nsu_if_noc_npp_in_noc_valid = nps_5_mnpp_s_valid_net;
assign nps_5_snpp_s_credit_rdy_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m01_axi_nsu_if_noc_npp_out_noc_credit_rdy;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m01_axi_nsu_if_noc_npp_out_noc_credit_return = nps_5_snpp_s_credit_return_net;
assign nps_5_snpp_s_flit_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m01_axi_nsu_if_noc_npp_out_noc_flit;
assign nps_5_snpp_s_valid_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.m01_axi_nsu_if_noc_npp_out_noc_valid;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s02_axi_nmu_if_noc_npp_in_noc_credit_rdy = nps_8_mnpp_n_credit_rdy_net;
assign nps_8_mnpp_n_credit_return_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s02_axi_nmu_if_noc_npp_in_noc_credit_return;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s02_axi_nmu_if_noc_npp_in_noc_flit = nps_8_mnpp_n_flit_net;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s02_axi_nmu_if_noc_npp_in_noc_valid = nps_8_mnpp_n_valid_net;
assign nps_8_snpp_n_credit_rdy_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s02_axi_nmu_if_noc_npp_out_noc_credit_rdy;
assign `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s02_axi_nmu_if_noc_npp_out_noc_credit_return = nps_8_snpp_n_credit_return_net;
assign nps_8_snpp_n_flit_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s02_axi_nmu_if_noc_npp_out_noc_flit;
assign nps_8_snpp_n_valid_net = `XLNOC_DUT_INST.ctrl1_ep_i.axi_noc2_0.inst.s02_axi_nmu_if_noc_npp_out_noc_valid;

endmodule

//Copyright 2022-2026 Advanced Micro Devices, Inc. All Rights Reserved.
//Portions of this file consist of AI-generated content.
//--------------------------------------------------------------------------------
// ctrl1_qdma_ep.sv -- CTRL1 top-level EP wrapper for Versal_CPM6_QDMA_Design.
//
// Directly instantiates the "cpm6_qdma" block design (see ../design_1_bd.tcl).
// The module name below ("cpm6_qdma") matches design.xml's <Name>cpm6_qdma</Name>
// -- the CED framework's instantiate_example_design flow creates an empty BD
// design under that name before sourcing design_1_bd.tcl, which reuses that
// same name.
//
// Only the GT lanes and their reference clock cross the BD boundary (plus the
// LPDDR5 and sys_clk0 ports when DDR_EN is defined).
// cpm6_qdma_0 is a fully self-contained IP within the BD -- QDMA's
// DMA/interrupt/register stack is entirely internal (routed to on-chip
// BRAM/NoC memory and ps_wizard's pcie1_msix inside the BD itself), so
// there is no separate external application logic to wire up here.
//--------------------------------------------------------------------------------
module ctrl1_qdma_ep
import qdma_link_pkg::*;
(
    CTRL1_GT_0_grx_n,
    CTRL1_GT_0_grx_p,
    CTRL1_GT_0_gtx_n,
    CTRL1_GT_0_gtx_p,
    ctrl1_gt_refclk_0_clk_n,
    ctrl1_gt_refclk_0_clk_p
`ifdef DDR_EN
    ,CH0_LPDDR5_0_ca
    ,CH0_LPDDR5_0_ck_c
    ,CH0_LPDDR5_0_ck_t
    ,CH0_LPDDR5_0_cs
    ,CH0_LPDDR5_0_dmi
    ,CH0_LPDDR5_0_dq
    ,CH0_LPDDR5_0_rdqs_c
    ,CH0_LPDDR5_0_rdqs_t
    ,CH0_LPDDR5_0_reset_n
    ,CH0_LPDDR5_0_wck_c
    ,CH0_LPDDR5_0_wck_t
    ,sys_clk0_0_clk_n
    ,sys_clk0_0_clk_p
`endif
);
    input  [LINK_WIDTH-1:0] CTRL1_GT_0_grx_n;
    input  [LINK_WIDTH-1:0] CTRL1_GT_0_grx_p;
    output [LINK_WIDTH-1:0] CTRL1_GT_0_gtx_n;
    output [LINK_WIDTH-1:0] CTRL1_GT_0_gtx_p;
    input                   ctrl1_gt_refclk_0_clk_n;
    input                   ctrl1_gt_refclk_0_clk_p;
`ifdef DDR_EN
    output [6:0]  CH0_LPDDR5_0_ca;
    output [0:0]  CH0_LPDDR5_0_ck_c;
    output [0:0]  CH0_LPDDR5_0_ck_t;
    output [1:0]  CH0_LPDDR5_0_cs;
    inout  [3:0]  CH0_LPDDR5_0_dmi;
    inout  [31:0] CH0_LPDDR5_0_dq;
    input  [3:0]  CH0_LPDDR5_0_rdqs_c;
    input  [3:0]  CH0_LPDDR5_0_rdqs_t;
    output [0:0]  CH0_LPDDR5_0_reset_n;
    output [3:0]  CH0_LPDDR5_0_wck_c;
    output [3:0]  CH0_LPDDR5_0_wck_t;
    input  [0:0]  sys_clk0_0_clk_n;
    input  [0:0]  sys_clk0_0_clk_p;
`endif

    cpm6_qdma ctrl1_ep_i (
`ifdef DDR_EN
        .CH0_LPDDR5_0_ca ( CH0_LPDDR5_0_ca ),
        .CH0_LPDDR5_0_ck_c ( CH0_LPDDR5_0_ck_c ),
        .CH0_LPDDR5_0_ck_t ( CH0_LPDDR5_0_ck_t ),
        .CH0_LPDDR5_0_cs ( CH0_LPDDR5_0_cs ),
        .CH0_LPDDR5_0_dmi ( CH0_LPDDR5_0_dmi ),
        .CH0_LPDDR5_0_dq ( CH0_LPDDR5_0_dq ),
        .CH0_LPDDR5_0_rdqs_c ( CH0_LPDDR5_0_rdqs_c ),
        .CH0_LPDDR5_0_rdqs_t ( CH0_LPDDR5_0_rdqs_t ),
        .CH0_LPDDR5_0_reset_n ( CH0_LPDDR5_0_reset_n ),
        .CH0_LPDDR5_0_wck_c ( CH0_LPDDR5_0_wck_c ),
        .CH0_LPDDR5_0_wck_t ( CH0_LPDDR5_0_wck_t ),
        .sys_clk0_0_clk_n ( sys_clk0_0_clk_n ),
        .sys_clk0_0_clk_p ( sys_clk0_0_clk_p ),
`endif
        .CTRL1_GT_0_grx_n        ( CTRL1_GT_0_grx_n ),
        .CTRL1_GT_0_grx_p        ( CTRL1_GT_0_grx_p ),
        .CTRL1_GT_0_gtx_n        ( CTRL1_GT_0_gtx_n ),
        .CTRL1_GT_0_gtx_p        ( CTRL1_GT_0_gtx_p ),
        .ctrl1_gt_refclk_0_clk_n ( ctrl1_gt_refclk_0_clk_n ),
        .ctrl1_gt_refclk_0_clk_p ( ctrl1_gt_refclk_0_clk_p )
    );

endmodule

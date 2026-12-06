# pm_pkg.tcl
#
# Constants mirrored from the PM/viral register file RTL and the CPM6
# cpm6_pm_in/cpm6_pm_out bit definitions (CXL Root Port mode). Keep in sync
# by hand with: src/axil_cxl_pm_viral.sv (register map) and the CPM6 product
# guide's PM bus tables.

namespace eval pm {
  # Register byte offsets from design::get_pm_base
  variable REG_PM_IN_LO         0x000   ;# WO, pulses cpm6_pm_in[31:0]
  variable REG_PM_IN_HI         0x004   ;# WO, cpm6_pm_in[33:32], held
  variable REG_PM_OUT_STICKY_LO 0x008   ;# R/WC
  variable REG_PM_OUT_STICKY_HI 0x00C   ;# R/WC, bit 0 = cpm6_pm_out[32]
  variable REG_PM_OUT_LO        0x010   ;# RO
  variable REG_PM_OUT_HI        0x014   ;# RO, bit 0 = cpm6_pm_out[32]
  variable REG_VIRAL            0x018
  variable REG_VIRAL_IRQ_STATUS 0x01C   ;# R/WC, bit 0
  variable REG_VIRAL_IRQ_EN     0x020   ;# R/W, bit 0
  variable REG_PM_IRQ_EN_LO     0x024   ;# R/W
  variable REG_PM_IRQ_EN_HI     0x028   ;# R/W, bit 0
  variable REG_PM_OUT_LTR       0x02C   ;# RO, LTR of the latest received PMREQ
  variable REG_PMREQ_RSP_LTR    0x030   ;# R/W, LTR sent with PMREQ RESPONSE_N
  variable REG_PMREQ_GO_LTR     0x034   ;# R/W, LTR sent with PMREQ GO

  # VIRAL register bits
  variable VIRAL_TX       0   ;# cpm6_tx_viral        R/W
  variable VIRAL_TX_SENT  1   ;# cpm6_tx_viral_sent   RO
  variable VIRAL_RX_RCVD  4   ;# cpm6_rx_viral_rcvd   RO

  variable PM_OUT_MASK    0x1FFFFFFFF     ;# cpm6_pm_out[32:0]

  #--------------------------------------------------------------------------
  # cpm6_pm_in (sent by send_vdm / l1_entry)
  #--------------------------------------------------------------------------
  # Bit positions of the single-bit triggers/flags
  variable IN_PMRSP          0    ;# PMREQ VDM, parameter RESPONSE_N
  variable IN_PMGO           1    ;# PMREQ VDM, parameter GO
  variable IN_GPF_PH1_REQ    2    ;# GPF VDM, REQUEST, phase 1
  variable IN_GPF_PH2_REQ    3    ;# GPF VDM, REQUEST, phase 2
  variable IN_POWERFAIL_IMM  4    ;# GPFType[0], with gpf_ph1_req
  variable IN_CACHE_FLUSH    5    ;# GPFType[1], with gpf_ph1_req
  variable IN_CACHE_FLUSH_ERR 6   ;# GPF Status[8], with gpf_ph2_req
  variable IN_RESETPREP      7    ;# ResetPrep VDM, REQUEST
  variable IN_L1_ENTRY       24   ;# trigger entry to L1
  # While send_pmrsp or send_pmgo is set, cpm6_pm_in[32:2] carry the LTR
  # value instead of the fields above; the block muxes the PMREQ_RSP_LTR /
  # PMREQ_GO_LTR register onto those bits, so software only writes the
  # register and then pulses the command bit.
  variable IN_LTR_MAX        0x7FFFFFFF   ;# 31 bits, cpm6_pm_in[32:2]
  variable IN_RESETTYPE_LSB  8    ;# [15:8], with send_resetprep
  variable IN_PREPTYPE_LSB   16   ;# [23:16], with send_resetprep

  # Commands accepted by send_vdm and the options each one takes. -ltr,
  # -reset_type and -prep_type take a value; the rest are flags.
  variable SEND_CMDS {pmrsp pmgo gpf_ph1 gpf_ph2 resetprep}
  variable SEND_OPTS
  array set SEND_OPTS {
    pmrsp     {-ltr}
    pmgo      {-ltr}
    gpf_ph1   {-powerfail_imm -cache_flush}
    gpf_ph2   {-cache_flush_err}
    resetprep {-reset_type -prep_type}
  }

  #--------------------------------------------------------------------------
  # cpm6_pm_out (read by get_vdm / get_vdm_clear / irq_config)
  #--------------------------------------------------------------------------
  # Display order for received-VDM commands, and each one's bit position
  variable OUT_CMDS {
    pmreq gpf_ph1 gpf_ph2 cache_flush_err resetprep error_vdm gpf_capable
    pm_in_ack
  }
  variable OUT_BIT
  array set OUT_BIT {
    pmreq 0 gpf_ph1 1 gpf_ph2 2 cache_flush_err 3 resetprep 4 error_vdm 5
    gpf_capable 10 pm_in_ack 24
  }
  variable OUT_DESC
  array set OUT_DESC {
    pmreq           "rcvd_pmreq: PMREQ VDM, REQUEST parameter"
    gpf_ph1         "gpf_ph1_rsp: GPF VDM, RESPONSE_N, phase 1"
    gpf_ph2         "gpf_ph2_rsp: GPF VDM, RESPONSE_N, phase 2"
    cache_flush_err "cache_flush_err: GPF Status[8], with gpf_ph1_rsp"
    resetprep       "rcvd_resetprep: ResetPrep VDM, RESPONSE_N"
    error_vdm       "rcvd_error_vdm: CXL Error VDM"
    gpf_capable     "gpf_capable_peer: peer supports GPF (AGENT_INFO)"
    pm_in_ack       "cpm6_pm_in_req_ack: a cpm6_pm_in request was accepted"
  }
  # rcvd_pmreq is a multi-function bit: while it is set, cpm6_pm_out[32:1]
  # carry the LTR value instead of the status bits at those positions. The
  # block does not latch those bits into the sticky register; it captures the
  # LTR into PM_OUT_LTR instead. cpm6_pm_out only pulses for a cycle, so only
  # the sticky latch is read (PM_OUT_LO/HI appear only in pm::dump).
}

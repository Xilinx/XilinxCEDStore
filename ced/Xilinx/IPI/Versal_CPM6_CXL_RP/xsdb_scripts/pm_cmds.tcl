# pm_cmds.tcl
#
# Controls the CPM6 CXL power-management / viral register file
# (axil_cxl_pm_viral_0). Commands work in terms of CXL PM VDM names
# (send_vdm, get_vdm, get_vdm_clear, irq_config) -- the cpm6_pm_in /
# cpm6_pm_out bit positions and the registers behind them are translated
# here. Every argument is validated before any register access.

#----------------------------------------------------------------------------
# DPC xsdb target connect
#----------------------------------------------------------------------------
# Selects the DPC (PMC Debug Packet Controller) xsdb target, printing which
# target got assigned. Independent of design::connect.
proc pm::connect {args} {
  chk::nargs pm::connect $args 0 1 "?target_index|name_pattern?"
  lassign $args target
  set how [design::select_target $target {*DPC*}]
  puts "INFO: pm connected to target [design::current_target_desc] (selected by $how)"
}

#----------------------------------------------------------------------------
# Register access helpers (offsets are relative to the block's base address)
#----------------------------------------------------------------------------
proc pm::rd {off} {
  return [control::rd32 [expr {[design::get_pm_base] + $off}]]
}

proc pm::wr {off val} {
  control::wr32 [expr {[design::get_pm_base] + $off}] $val
}

# 33-bit value split across a LO (32-bit) and HI (bit 0) register pair
proc pm::rd33 {off_lo off_hi} {
  return [expr {([rd $off_hi] & 1) << 32 | [rd $off_lo]}]
}

proc pm::wr33 {off_lo off_hi val} {
  wr $off_lo [expr {$val & 0xFFFFFFFF}]
  wr $off_hi [expr {($val >> 32) & 1}]
}

# Write-1-to-clear of the PM_OUT sticky latch bits in mask
proc pm::sticky_w1c {mask} {
  variable REG_PM_OUT_STICKY_LO
  variable REG_PM_OUT_STICKY_HI
  if {$mask & 0xFFFFFFFF} { wr $REG_PM_OUT_STICKY_LO [expr {$mask & 0xFFFFFFFF}] }
  if {$mask >> 32}        { wr $REG_PM_OUT_STICKY_HI 1 }
}

# Validates a list of received-VDM command names. An empty list or "all"
# selects every command. Returns the expanded, de-duplicated list in
# display order.
proc pm::out_cmd_list {caller cmds} {
  variable OUT_CMDS
  if {[llength $cmds] == 0 || $cmds eq "all"} { return $OUT_CMDS }
  foreach c $cmds {
    chk::oneof $caller cmd $c [concat all $OUT_CMDS]
    if {$c eq "all"} {
      error "$caller: 'all' cannot be combined with other commands -- usage: $caller ?cmd ...?"
    }
  }
  set sel {}
  foreach c $OUT_CMDS { if {$c in $cmds} { lappend sel $c } }
  return $sel
}

#----------------------------------------------------------------------------
# Raw register dump
#----------------------------------------------------------------------------
# Register-level view for debugging the block itself (including the live
# PM_OUT registers, which only pulse and are not used anywhere else).
proc pm::dump {args} {
  variable REG_PM_IN_LO
  variable REG_PM_IN_HI
  variable REG_PM_OUT_STICKY_LO
  variable REG_PM_OUT_STICKY_HI
  variable REG_PM_OUT_LO
  variable REG_PM_OUT_HI
  variable REG_VIRAL
  variable REG_VIRAL_IRQ_STATUS
  variable REG_VIRAL_IRQ_EN
  variable REG_PM_IRQ_EN_LO
  variable REG_PM_IRQ_EN_HI
  variable REG_PM_OUT_LTR
  variable REG_PMREQ_RSP_LTR
  variable REG_PMREQ_GO_LTR
  chk::nargs pm::dump $args 0 0 ""

  set regs [list \
    PM_OUT_STICKY_LO $REG_PM_OUT_STICKY_LO \
    PM_OUT_STICKY_HI $REG_PM_OUT_STICKY_HI \
    PM_OUT_LO $REG_PM_OUT_LO PM_OUT_HI $REG_PM_OUT_HI \
    VIRAL $REG_VIRAL VIRAL_IRQ_STATUS $REG_VIRAL_IRQ_STATUS \
    VIRAL_IRQ_EN $REG_VIRAL_IRQ_EN \
    PM_IRQ_EN_LO $REG_PM_IRQ_EN_LO PM_IRQ_EN_HI $REG_PM_IRQ_EN_HI \
    PM_OUT_LTR $REG_PM_OUT_LTR PMREQ_RSP_LTR $REG_PMREQ_RSP_LTR \
    PMREQ_GO_LTR $REG_PMREQ_GO_LTR]

  puts [format "axil_cxl_pm_viral_0 @ 0x%X" [design::get_pm_base]]
  puts [format "  %-6s  %-17s  %s" offset register value]
  # Write-only registers are listed but not read
  puts [format "  0x%03X   %-17s  %s" $REG_PM_IN_LO PM_IN_LO "write-only"]
  puts [format "  0x%03X   %-17s  %s" $REG_PM_IN_HI PM_IN_HI "write-only"]
  foreach {name off} $regs {
    puts [format "  0x%03X   %-17s  0x%08X" $off $name [rd $off]]
  }
}

#----------------------------------------------------------------------------
# Sending
#----------------------------------------------------------------------------
# Checks for the cpm6_pm_in_req_ack that answers a cpm6_pm_in request: one
# read of the sticky latch (cpm6_pm_out is only high for a cycle, so only
# the latch can show it). Then clears the ack's sticky bit so the next
# request starts clean. Returns 1 if the ack was seen, else 0 (with a
# warning -- not an error, since the ack is only reported, not required).
proc pm::wait_req_ack {} {
  variable REG_PM_OUT_STICKY_LO
  variable OUT_BIT
  set bit $OUT_BIT(pm_in_ack)
  set acked [expr {([rd $REG_PM_OUT_STICKY_LO] >> $bit) & 1}]
  sticky_w1c [expr {1 << $bit}]
  if {$acked} {
    puts "INFO: cpm6_pm_in_req_ack seen"
    return 1
  }
  puts "WARNING: cpm6_pm_in_req_ack not seen"
  return 0
}

# Starts a request with the ack's sticky bit clear, so an old ack cannot be
# mistaken for the answer to this one.
proc pm::clear_req_ack {} {
  variable OUT_BIT
  sticky_w1c [expr {1 << $OUT_BIT(pm_in_ack)}]
}

# Sends a CXL PM VDM (or GPF/ResetPrep request) by pulsing the matching
# cpm6_pm_in bits. One command per call. pmrsp and pmgo take only -ltr, which
# is written to the block's LTR register for that command; the block drives
# it onto cpm6_pm_in[32:2] while the command bit is pulsed. After sending,
# checks for cpm6_pm_in_req_ack (wait_req_ack) and returns 1 if it was seen,
# else 0.
proc pm::send_vdm {args} {
  variable REG_PM_IN_LO
  variable REG_PMREQ_RSP_LTR
  variable REG_PMREQ_GO_LTR
  variable SEND_CMDS
  variable SEND_OPTS
  variable IN_PMRSP
  variable IN_PMGO
  variable IN_GPF_PH1_REQ
  variable IN_GPF_PH2_REQ
  variable IN_POWERFAIL_IMM
  variable IN_CACHE_FLUSH
  variable IN_CACHE_FLUSH_ERR
  variable IN_RESETPREP
  variable IN_LTR_MAX
  variable IN_RESETTYPE_LSB
  variable IN_PREPTYPE_LSB
  set usage "cmd ?options?  (cmd: [join $SEND_CMDS {|}]; see pm::help send_vdm)"
  if {[llength $args] < 1} {
    error "pm::send_vdm: missing argument(s) (got 0, need at least 1) -- usage: pm::send_vdm $usage"
  }
  set cmd [lindex $args 0]
  chk::oneof pm::send_vdm cmd $cmd $SEND_CMDS
  set allowed $SEND_OPTS($cmd)

  # Parse options: -ltr/-reset_type/-prep_type take a value, others are flags
  array set opt {}
  set rest [lrange $args 1 end]
  while {[llength $rest]} {
    set o [lindex $rest 0]
    if {$o ni $allowed} {
      error "pm::send_vdm: option '$o' is not valid for '$cmd' -- valid: [expr {[llength $allowed] ? [join $allowed {, }] : {none}}]"
    }
    if {$o in {-ltr -reset_type -prep_type}} {
      if {[llength $rest] < 2} {
        error "pm::send_vdm: option $o needs a value"
      }
      set opt($o) [lindex $rest 1]
      set rest [lrange $rest 2 end]
    } else {
      set opt($o) 1
      set rest [lrange $rest 1 end]
    }
  }

  set bits 0
  switch -- $cmd {
    pmrsp - pmgo {
      # The LTR lives in a register that the block muxes onto
      # cpm6_pm_in[32:2] while the command bit is pulsed. -ltr loads that
      # register; without it the register's current value is sent.
      set is_rsp [expr {$cmd eq "pmrsp"}]
      set ltr_reg [expr {$is_rsp ? $REG_PMREQ_RSP_LTR : $REG_PMREQ_GO_LTR}]
      if {[info exists opt(-ltr)]} {
        set ltr [chk::int pm::send_vdm ltr $opt(-ltr) 0 $IN_LTR_MAX]
        set src ""
      } else {
        set ltr ""
        set src " (value already in the LTR register)"
      }
      set bits [expr {1 << ($is_rsp ? $IN_PMRSP : $IN_PMGO)}]
      set what "PMREQ [expr {$is_rsp ? {RESPONSE_N} : {GO}}] VDM"
    }
    gpf_ph1 {
      set bits [expr {1 << $IN_GPF_PH1_REQ}]
      set what "GPF REQUEST VDM, phase 1"
      if {[info exists opt(-powerfail_imm)]} {
        set bits [expr {$bits | (1 << $IN_POWERFAIL_IMM)}]
        append what ", powerfail imminent"
      }
      if {[info exists opt(-cache_flush)]} {
        set bits [expr {$bits | (1 << $IN_CACHE_FLUSH)}]
        append what ", cache flush"
      }
    }
    gpf_ph2 {
      set bits [expr {1 << $IN_GPF_PH2_REQ}]
      set what "GPF REQUEST VDM, phase 2"
      if {[info exists opt(-cache_flush_err)]} {
        set bits [expr {$bits | (1 << $IN_CACHE_FLUSH_ERR)}]
        append what ", cache flush error"
      }
    }
    resetprep {
      set rt 0
      set pt 0
      if {[info exists opt(-reset_type)]} {
        set rt [chk::int pm::send_vdm reset_type $opt(-reset_type) 0 0xFF]
      }
      if {[info exists opt(-prep_type)]} {
        set pt [chk::int pm::send_vdm prep_type $opt(-prep_type) 0 0xFF]
      }
      set bits [expr {(1 << $IN_RESETPREP) | ($rt << $IN_RESETTYPE_LSB) |
                      ($pt << $IN_PREPTYPE_LSB)}]
      set what [format "ResetPrep REQUEST VDM, ResetType = 0x%02X, PrepType = 0x%02X" $rt $pt]
    }
  }

  clear_req_ack
  if {$cmd in {pmrsp pmgo}} {
    if {$ltr ne ""} { wr $ltr_reg $ltr }
    set what [format "$what, LTR = 0x%X$src" [rd $ltr_reg]]
  }
  wr $REG_PM_IN_LO $bits
  puts "INFO: sent $what"
  return [wait_req_ack]
}

# Triggers entry to the L1 power state (not a VDM). Checks for the request
# ack like send_vdm and returns 1 if it was seen, else 0.
proc pm::l1_entry {args} {
  variable REG_PM_IN_LO
  variable IN_L1_ENTRY
  chk::nargs pm::l1_entry $args 0 0 ""
  clear_req_ack
  wr $REG_PM_IN_LO [expr {1 << $IN_L1_ENTRY}]
  puts "INFO: triggered L1 entry"
  return [wait_req_ack]
}

#----------------------------------------------------------------------------
# Receiving
#----------------------------------------------------------------------------
# Prints the named commands decoded from a sticky-latch value and returns the
# list of commands that were received. The block keeps the PMREQ LTR out of
# sticky bits [32:1] and captures it in PM_OUT_LTR, so every bit means what
# it says and the pmreq line shows the LTR of the most recent PMREQ.
proc pm::print_out {val names} {
  variable OUT_BIT
  variable REG_PM_OUT_LTR
  set got {}
  foreach c $names {
    set set_ [expr {($val >> $OUT_BIT($c)) & 1}]
    if {$c eq "pmreq" && $set_} {
      set txt [format "received, LTR = 0x%X (most recent PMREQ)" [rd $REG_PM_OUT_LTR]]
      lappend got $c
    } elseif {$set_} {
      set txt "received"
      lappend got $c
    } else {
      set txt "no"
    }
    puts [format "  %-16s %s" $c $txt]
  }
  return $got
}

# Reads the sticky latch, prints the decoded received VDMs and returns the
# list of commands received. With no arguments (or "all") every command is
# reported.
proc pm::get_vdm {args} {
  variable REG_PM_OUT_STICKY_LO
  variable REG_PM_OUT_STICKY_HI
  set names [out_cmd_list pm::get_vdm $args]
  set val [rd33 $REG_PM_OUT_STICKY_LO $REG_PM_OUT_STICKY_HI]
  puts "Received VDMs (sticky, since the last pm::get_vdm_clear):"
  return [print_out $val $names]
}

# Clears the sticky received-VDM state. With no arguments (or "all") every
# command is cleared. The LTR shown for pmreq is only valid while its sticky
# bit is set, so clearing pmreq also drops the displayed LTR.
proc pm::get_vdm_clear {args} {
  variable OUT_BIT
  set names [out_cmd_list pm::get_vdm_clear $args]
  set mask 0
  foreach c $names { set mask [expr {$mask | (1 << $OUT_BIT($c))}] }
  sticky_w1c $mask
  puts "INFO: cleared received-VDM state for: [join $names {, }]"
}

#----------------------------------------------------------------------------
# Viral
#----------------------------------------------------------------------------
proc pm::viral_set {args} {
  variable REG_VIRAL
  chk::nargs pm::viral_set $args 1 1 "0|1"
  lassign $args val
  set val [chk::int pm::viral_set value $val 0 1]
  wr $REG_VIRAL $val
  puts "INFO: cpm6_tx_viral = $val"
}

proc pm::viral_status {args} {
  variable REG_VIRAL
  variable REG_VIRAL_IRQ_STATUS
  variable VIRAL_TX
  variable VIRAL_TX_SENT
  variable VIRAL_RX_RCVD
  chk::nargs pm::viral_status $args 0 0 ""
  set v [rd $REG_VIRAL]
  puts "tx_viral        = [expr {($v >> $VIRAL_TX) & 1}]"
  puts "tx_viral_sent   = [expr {($v >> $VIRAL_TX_SENT) & 1}]"
  puts "rx_viral_rcvd   = [expr {($v >> $VIRAL_RX_RCVD) & 1}]"
  puts "rx viral sticky = [expr {[rd $REG_VIRAL_IRQ_STATUS] & 1}]"
}

# Clears the sticky "rx viral received" status. If cpm6_rx_viral_rcvd is
# still high it sets again immediately.
proc pm::viral_clear {args} {
  variable REG_VIRAL_IRQ_STATUS
  chk::nargs pm::viral_clear $args 0 0 ""
  wr $REG_VIRAL_IRQ_STATUS 1
  puts "INFO: cleared rx viral sticky status"
}

#----------------------------------------------------------------------------
# Interrupts
#----------------------------------------------------------------------------
# pm:    which received-VDM commands assert pm_out_msg_irq (cmds, "all" or
#        "none"); the interrupt is asserted while any enabled command's
#        sticky bit is set.
# viral: on|off for rx_viral_irq.
proc pm::irq_config {args} {
  variable REG_PM_IRQ_EN_LO
  variable REG_PM_IRQ_EN_HI
  variable REG_VIRAL_IRQ_EN
  variable OUT_BIT
  variable OUT_CMDS
  if {[llength $args] < 2} {
    error "pm::irq_config: missing argument(s) -- usage: pm::irq_config pm cmd ...|all|none  or  pm::irq_config viral on|off"
  }
  set grp [lindex $args 0]
  set rest [lrange $args 1 end]
  chk::oneof pm::irq_config grp $grp {pm viral}
  if {$grp eq "viral"} {
    chk::nargs pm::irq_config $args 2 2 "viral on|off"
    chk::oneof pm::irq_config state [lindex $rest 0] {on off}
    wr $REG_VIRAL_IRQ_EN [expr {[lindex $rest 0] eq "on"}]
    puts "INFO: rx_viral_irq [lindex $rest 0]"
    return
  }
  if {$rest eq "none"} {
    set names {}
  } else {
    set names [out_cmd_list pm::irq_config $rest]
  }
  set mask 0
  foreach c $names { set mask [expr {$mask | (1 << $OUT_BIT($c))}] }
  wr33 $REG_PM_IRQ_EN_LO $REG_PM_IRQ_EN_HI $mask
  puts "INFO: pm_out_msg_irq enabled for: [expr {[llength $names] ? [join $names {, }] : {none}}]"
}

# Prints the state of both interrupt outputs
proc pm::irq_status {args} {
  variable REG_PM_OUT_STICKY_LO
  variable REG_PM_OUT_STICKY_HI
  variable REG_PM_IRQ_EN_LO
  variable REG_PM_IRQ_EN_HI
  variable REG_VIRAL_IRQ_STATUS
  variable REG_VIRAL_IRQ_EN
  variable OUT_CMDS
  variable OUT_BIT
  chk::nargs pm::irq_status $args 0 0 ""
  set sticky [rd33 $REG_PM_OUT_STICKY_LO $REG_PM_OUT_STICKY_HI]
  set en     [rd33 $REG_PM_IRQ_EN_LO $REG_PM_IRQ_EN_HI]
  set enabled {}
  set pending {}
  foreach c $OUT_CMDS {
    set b $OUT_BIT($c)
    if {($en >> $b) & 1} {
      lappend enabled $c
      if {($sticky >> $b) & 1} { lappend pending $c }
    }
  }
  set vsts [expr {[rd $REG_VIRAL_IRQ_STATUS] & 1}]
  set ven  [expr {[rd $REG_VIRAL_IRQ_EN] & 1}]
  puts "pm_out_msg_irq : [expr {[llength $pending] ? {asserted} : {idle}}]"
  puts "  enabled for : [expr {[llength $enabled] ? [join $enabled {, }] : {none}}]"
  puts "  pending     : [expr {[llength $pending] ? [join $pending {, }] : {none}}]"
  puts "rx_viral_irq   : [expr {$vsts & $ven ? {asserted} : {idle}}]"
  puts "  enabled     : [expr {$ven ? {yes} : {no}}]"
  puts "  rx viral sticky : $vsts"
}

#----------------------------------------------------------------------------
# Summary
#----------------------------------------------------------------------------
proc pm::status {args} {
  chk::nargs pm::status $args 0 0 ""
  get_vdm
  puts "Viral:"
  viral_status
  puts "Interrupts:"
  irq_status
}

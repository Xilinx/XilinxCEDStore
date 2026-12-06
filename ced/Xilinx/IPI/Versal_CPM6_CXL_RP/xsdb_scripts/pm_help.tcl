# pm_help.tcl

namespace eval pm {
  variable COMMANDS {
    connect dump status
    send_vdm l1_entry
    get_vdm get_vdm_clear
    viral_set viral_status viral_clear
    irq_config irq_status
  }

  array set CMD_SUMMARY {
    connect        "select the DPC xsdb target"
    dump           "print every readable register, by offset (debug)"
    status         "print received VDMs, viral status and interrupt state"
    send_vdm       "send a PM VDM (pmrsp, pmgo, gpf_ph1, gpf_ph2, resetprep) and check for its request ack"
    l1_entry       "trigger entry to the L1 power state"
    get_vdm        "print (and return) which VDMs have been received since the last clear"
    get_vdm_clear  "clear the received-VDM state (default: all)"
    viral_set      "drive cpm6_tx_viral to 0 or 1"
    viral_status   "print tx_viral, tx_viral_sent, rx_viral_rcvd and the rx viral sticky"
    viral_clear    "clear the sticky rx viral received status"
    irq_config     "choose which received VDMs assert pm_out_msg_irq, or turn rx_viral_irq on/off"
    irq_status     "print the state of pm_out_msg_irq and rx_viral_irq"
  }

  array set CMD_HELP {}

  set CMD_HELP(connect) [join {
    {Usage: pm::connect ?target_index|name_pattern?}
    {}
    {Optional target override: a plain integer is `targets -set <index>`;}
    {anything else is a `targets -set -filter {name =~ ...}` pattern.}
    {Default: {*DPC*}. With several devices on the JTAG chain a}
    {pattern selects the first match -- run `targets` and pass an index to}
    {pick a specific device.}
    {}
    {Selects the DPC (PMC Debug Packet Controller) xsdb target by default, printing}
    {the specific target index and name landed on. Independent of}
    {design::connect. No register is read.}
  } "\n"]

  set CMD_HELP(dump) [join {
    {No args.}
    {}
    {Reads and prints every readable register of axil_cxl_pm_viral_0 as}
    {offset, name and raw 32-bit value, for debugging the block itself.}
    {This includes the live PM_OUT registers, which only pulse and so are}
    {not used by any other command.}
    {PM_IN_LO and PM_IN_HI are write-only; they are listed with value}
    {"write-only" and are not read. Requires design::discover to have}
    {found the block.}
  } "\n"]

  set CMD_HELP(status) [join {
    {No args.}
    {}
    {Prints the received VDMs (get_vdm), the viral status (viral_status)}
    {and the interrupt state (irq_status). See get_vdm for how rcvd_pmreq}
    {and its LTR value are shown.}
  } "\n"]

  set CMD_HELP(send_vdm) [join {
    {Args:}
    {  cmd -- one of: pmrsp pmgo gpf_ph1 gpf_ph2 resetprep}
    {  options (each cmd accepts only its own):}
    {    pmrsp, pmgo:  -ltr <n>          LTR value, integer 0..0x7FFFFFFF.}
    {                                    Omit to send the value already in}
    {                                    that command's LTR register.}
    {    gpf_ph1:      -powerfail_imm    powerfail imminent (GPFType[0])}
    {                  -cache_flush      cache flush (GPFType[1])}
    {    gpf_ph2:      -cache_flush_err  cache flush error (GPF Status[8])}
    {    resetprep:    -reset_type <n>   ResetType, 0..0xFF (default 0)}
    {                  -prep_type <n>    PrepType, 0..0xFF (default 0)}
    {}
    {Sends one CXL PM VDM, one command per call:}
    {  pmrsp      PMREQ VDM, parameter RESPONSE_N, carrying the LTR value}
    {  pmgo       PMREQ VDM, parameter GO, carrying the LTR value}
    {  gpf_ph1    GPF VDM, REQUEST, phase 1}
    {  gpf_ph2    GPF VDM, REQUEST, phase 2}
    {  resetprep  ResetPrep VDM, REQUEST}
    {The matching cpm6_pm_in bits are pulsed for one clock, together with}
    {the option fields. pmrsp and pmgo each have their own LTR register in}
    {the block (PMREQ_RSP_LTR, PMREQ_GO_LTR); -ltr loads it, and the block}
    {drives it onto the bus while the command is pulsed.}
    {}
    {Examples:}
    {  pm::send_vdm pmgo -ltr 0x1234}
    {  pm::send_vdm gpf_ph1 -powerfail_imm -cache_flush}
    {  pm::send_vdm resetprep -reset_type 1 -prep_type 2}
    {}
    {After sending, reads the cpm6_pm_in_req_ack sticky bit once (the output}
    {only pulses, so only the latch can show it), then clears it. It is also}
    {cleared before sending, so an older ack cannot count.}
    {Returns 1 if the ack was seen; if not, a WARNING is printed (not an}
    {error) and 0 is returned.}
  } "\n"]

  set CMD_HELP(l1_entry) [join {
    {No args.}
    {}
    {Pulses the cpm6_pm_in L1-entry trigger for one clock. Not a VDM.}
    {Checks for cpm6_pm_in_req_ack the same way as send_vdm and returns 1}
    {if it was seen, else 0.}
  } "\n"]

  set CMD_HELP(get_vdm) [join {
    {Args:}
    {  [cmd ...] -- any of: pmreq gpf_ph1 gpf_ph2 cache_flush_err resetprep}
    {               error_vdm gpf_capable pm_in_ack; or all. Default: all.}
    {}
    {Reads the sticky received-VDM latch, prints one line per selected}
    {command, and returns the list of commands that were received (empty if}
    {none). Nothing is cleared; use get_vdm_clear.}
    {  pmreq            PMREQ VDM, REQUEST (rcvd_pmreq)}
    {  gpf_ph1          GPF RESPONSE_N, phase 1 (gpf_ph1_rsp)}
    {  gpf_ph2          GPF RESPONSE_N, phase 2 (gpf_ph2_rsp)}
    {  cache_flush_err  cache flush error, GPF Status[8]}
    {  resetprep        ResetPrep RESPONSE_N (rcvd_resetprep)}
    {  error_vdm        CXL Error VDM (rcvd_error_vdm)}
    {  gpf_capable      peer supports GPF (gpf_capable_peer)}
    {  pm_in_ack        a cpm6_pm_in request was accepted}
    {}
    {rcvd_pmreq is a multi-function bit: while it is high, the}
    {cpm6_pm_out bits above it carry the PMREQ LTR instead of their status}
    {meaning. The block does not latch those bits into the sticky register;}
    {it captures the LTR separately, so every sticky bit here means what it}
    {says. The pmreq line shows the LTR of the most recent PMREQ (valid}
    {while the pmreq bit is set).}
  } "\n"]

  set CMD_HELP(get_vdm_clear) [join {
    {Args:}
    {  [cmd ...] -- same names as get_vdm, or all. Default: all.}
    {}
    {Clears the sticky received-VDM state for the selected commands. A bit}
    {that arrives in the same clock as the clear stays set, so a new}
    {message is never lost.}
    {Clearing pmreq also drops the LTR shown for it, which is only valid}
    {while its sticky bit is set.}
  } "\n"]

  set CMD_HELP(viral_set) [join {
    {Args:}
    {  value -- 0 or 1}
    {}
    {Drives cpm6_tx_viral.}
  } "\n"]

  set CMD_HELP(viral_status) [join {
    {No args.}
    {}
    {Prints cpm6_tx_viral (as driven), cpm6_tx_viral_sent, the live}
    {cpm6_rx_viral_rcvd, and the sticky latch of rx viral (which sets when}
    {rx_viral_rcvd is seen high and holds until viral_clear).}
  } "\n"]

  set CMD_HELP(viral_clear) [join {
    {No args.}
    {}
    {Clears the sticky rx viral status. If cpm6_rx_viral_rcvd is still high}
    {it sets again immediately.}
  } "\n"]

  set CMD_HELP(irq_config) [join {
    {Args:}
    {  pm    cmd ...|all|none -- received-VDM commands (same names as}
    {                           get_vdm) that assert pm_out_msg_irq}
    {  viral on|off           -- enable rx_viral_irq}
    {}
    {pm_out_msg_irq is asserted while any enabled command has its sticky bit}
    {set; rx_viral_irq while the rx viral sticky status is set and enabled.}
    {Both are level, active-high and registered. Everything is disabled at}
    {reset. Clear an interrupt with get_vdm_clear / viral_clear or by}
    {disabling it. A PMREQ's LTR never sets the other commands' bits, so}
    {receiving one only asserts the interrupt if pmreq itself is enabled.}
  } "\n"]

  set CMD_HELP(irq_status) [join {
    {No args.}
    {}
    {Prints whether pm_out_msg_irq and rx_viral_irq are asserted, which}
    {commands are enabled and which of those are pending. Computed from the}
    {registers; the output pins follow one clock later.}
  } "\n"]

  proc help {{cmd ""}} { return [::pkg_help pm $cmd] }
  proc h {{cmd ""}} { return [help $cmd] }
}

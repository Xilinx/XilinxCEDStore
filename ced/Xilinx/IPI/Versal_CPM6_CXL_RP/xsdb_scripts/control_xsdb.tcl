# control_xsdb.tcl
#
# The one place mrd/mwr are actually issued from. Every other package's
# register access funnels through control::rd32/control::wr32, so there is
# exactly one place to change if the transport ever needs to move off xsdb.
# No connected-state gating here -- design::connect (or ecam::connect/
# hwtg::connect/perf::connect) still selects the actual xsdb target these
# rely on, but nothing checks that one of them was called first; an
# unselected/wrong target simply fails at the mrd/mwr call itself.
#
# NOTE: this parses mrd's printed output (last whitespace-separated token
# on its return value); confirm this matches your xsdb version's
# `mrd -force <addr> 1` output before relying on it, and adjust the parse
# below if it doesn't.

proc control::rd32 {addr} {
  set addr [chk::int control::rd32 addr $addr 0 0xFFFFFFFFFFFF]
  set result [mrd -force $addr 1]
  set tok [lindex $result end]
  regsub {^0x} $tok {} tok
  return [expr "0x$tok"]
}

proc control::wr32 {addr value} {
  set addr  [chk::int control::wr32 addr  $addr  0 0xFFFFFFFFFFFF]
  set value [chk::int control::wr32 value $value 0 0xFFFFFFFF]
  mwr -force $addr [format 0x%08X $value]
  return
}

# 64-bit accesses use a single `-size d` command, so the per-command xsdb/JTAG
# overhead is paid once instead of twice. If the selected target has no
# double-word access, xsdb itself falls back to two word accesses inside the
# same command, so these remain correct (just without the extra speedup).
# addr must be 8-byte aligned: xsdb would otherwise silently align it down and
# read/write a different location than the caller asked for.
proc control::rd64 {addr} {
  set addr [chk::int control::rd64 addr $addr 0 0xFFFFFFFFFFFF]
  if {$addr & 0x7} {
    error "control::rd64: addr [format 0x%X $addr] is not 8-byte aligned"
  }
  set result [mrd -force -size d $addr 1]
  set tok [lindex $result end]
  regsub {^0x} $tok {} tok
  return [expr "0x$tok"]
}

proc control::wr64 {addr value} {
  set addr  [chk::int control::wr64 addr  $addr  0 0xFFFFFFFFFFFF]
  set value [chk::int control::wr64 value $value 0 0xFFFFFFFFFFFFFFFF]
  if {$addr & 0x7} {
    error "control::wr64: addr [format 0x%X $addr] is not 8-byte aligned"
  }
  mwr -force -size d $addr [format 0x%016X $value]
  return
}

# Reads count consecutive 64-bit values starting at addr in ONE xsdb command
# (`mrd -size d -value`) and returns them as a list of integers. The per-
# command xsdb/JTAG overhead dwarfs the per-word transfer cost, so one large
# read is far cheaper than many small ones.
# NOTE: unlike the printed form that rd32/rd64 parse (hex, no 0x prefix),
# `mrd -value` returns DECIMAL integers. A token with an explicit 0x prefix is
# still accepted as hex, but anything else is decimal.
proc control::rd64_block {addr count} {
  set addr  [chk::int control::rd64_block addr  $addr  0 0xFFFFFFFFFFFF]
  set count [chk::int control::rd64_block count $count 1]
  if {$addr & 0x7} {
    error "control::rd64_block: addr [format 0x%X $addr] is not 8-byte aligned"
  }
  set vals {}
  foreach tok [mrd -force -size d -value $addr $count] {
    if {[regexp {^0[xX][0-9a-fA-F]+$} $tok]} {
      lappend vals [expr {$tok + 0}]
    } elseif {[regexp {^[0-9]+$} $tok]} {
      # strip leading zeros: Tcl's expr would read "0123" as octal
      set d [string trimleft $tok 0]
      if {$d eq ""} { set d 0 }
      lappend vals $d
    } else {
      error "control::rd64_block: unexpected mrd -value token '$tok'"
    }
  }
  if {[llength $vals] != $count} {
    error "control::rd64_block: asked for $count values, mrd returned [llength $vals]"
  }
  return $vals
}

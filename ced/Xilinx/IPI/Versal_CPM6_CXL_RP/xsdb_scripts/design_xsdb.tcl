# design_xsdb.tcl
#
# The one JTAG target-connect command system-wide. Independent of
# design::program's own target selection, which is used only for PDI
# programming (same default and override rules). No
# connected-state is tracked or checked anywhere -- control::rd32/wr32
# issue mrd/mwr directly; an unselected/wrong target simply fails there.

# Parses xsdb's bare `targets` listing for the currently-selected target
# and returns "N (Name)", e.g. "4 (Cortex-A72 #0)". Every ::connect proc
# (design::/ecam::/hwtg::/perf::) calls this after selecting a target so
# its confirmation print always names the specific target and index
# actually landed on -- `targets -set -filter ...` itself returns nothing
# useful to print.
#
# The "*" marker TRAILS the index number (e.g. "6* PMC"), not leads it --
# confirmed against real xsdb output. An earlier version of this regex
# looked for a leading "*" (e.g. "* 6  PMC"), which never matches real
# xsdb formatting and always fell through to "(unknown ...)".
proc design::current_target_desc {} {
  set listing [targets]
  foreach line [split $listing "\n"] {
    if {[regexp {^\s*(\d+)\*\s+(.+?)\s*$} $line -> idx name]} {
      return "$idx ($name)"
    }
  }
  return "(unknown -- run 'targets' to check the current selection)"
}

# Shared target selection for every ::connect / design::program.
# target is "" (use default_pattern), a plain integer (`targets -set
# <index>`), or a `targets -set -filter` name-match pattern. Returns a short
# description of how the target was chosen, for the caller's confirmation
# print. On a JTAG chain with several devices a name pattern selects the
# first match; pass an index (run `targets` to list them) to pick a specific
# device.
proc design::select_target {target default_pattern} {
  if {$target ne "" && [string is integer -strict $target]} {
    targets -set $target
    return "index $target"
  }
  set pattern $target
  if {$pattern eq ""} { set pattern $default_pattern }
  targets -set -filter "name =~ \"$pattern\""
  return "pattern '$pattern'"
}

# target is either a `targets -set -filter` name-match pattern (default
# design::TARGET_PATTERN, {*Versal*xc2vp*}) or a plain integer target index.
# Both are BOARD/HW_SERVER-SESSION SPECIFIC: run `targets` yourself first to
# see what your chain actually enumerates and pass in whichever form matches
# it if the default pattern doesn't.
proc design::connect {args} {
  variable TARGET_PATTERN
  chk::nargs design::connect $args 0 1 "?target_index|name_pattern?"
  lassign $args target

  set how [select_target $target $TARGET_PATTERN]
  puts "INFO: design connected to target [current_target_desc] (selected by $how)"
  puts "INFO: control::/hwtg::/perf::/ecam:: register accesses may now proceed."
}

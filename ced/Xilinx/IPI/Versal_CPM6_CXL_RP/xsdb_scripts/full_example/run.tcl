# run.tcl - end-to-end xsdb_scripts example: program the FPGA, bring up the
# CXL link, configure the link partner, run a traffic-generator test from 
# ../hwtg_ref/, and (if it had no errors) print perf::report.
#
# Run from the generated project's root directory (where boot.pdi/pld.pdi and
# the .xpr live -- design::program and design::discover use the cwd) and an
# interactive xsdb session (set argv first to pass options):
#
#   xsdb% set argv {-test maxwr_rand}
#   xsdb% source xsdb_scripts/full_example/run.tcl
#
# Options (all optional):
#   -apu  <int>   xsdb target index of the Cortex-A72 #0 (used by ecam::)
#                 default: ecam::connect's own default (*Cortex-A72 #0*)
#   -dpc  <int>   xsdb target index of the DPC (used by hwtg::/perf::)
#                 default: hwtg::/perf::connect's own default (*DPC*)
#   -pmc  <int>   xsdb target index used for the PDI download
#                 default: design::program's own default (design::TARGET_PATTERN)
#   -test <name>  what to run (default maxconcur_incr):
#                   <name>  one test, from ../hwtg_ref/<name>_test.tcl
#                   wr      ALL the maxwr_*  tests
#                   rd      ALL the maxrd_*  tests
#                   concur  ALL the maxconcur_* tests
#                   all     EVERY max* test in ../hwtg_ref/ (not basic)
#                 Group members run one after another in sorted order.
#   -report       after each test, also write its performance data to files in
#                 the current directory (see below)
#   -prefix <foo> with -report, prepend "foo_" to every file name; letters,
#                 digits, "_" and "-" only
#
# With -report, each test writes two files, perf_<short>_report.txt
# (perf::report_to_file) and perf_<short>_raw.txt (perf::raw_to_file), where
# <short> is the test name without its "max" prefix and "_incr" suffix:
#   maxconcur_incr -> perf_concur_*, maxrd_incr -> perf_rd_*,
#   maxwr_incr -> perf_wr_*, maxrd_rand -> perf_rd_rand_*, basic -> perf_basic_*
# so "-test wr -report" writes eight files (four tests x two). Existing files are overwritten.
#
# Run `targets` in xsdb to see your chain's indices. The test's own
# "Launch the test now? (Y/N)" prompt and, when the test finishes without
# errors, its "Run perf::report now? (Y/N)" prompt are both auto-answered Y so
# the flow runs unattended; to be prompted instead, source the test by hand.
# (If the test flags errors, perf::report is not offered or run.)

namespace eval full_example {
  variable DEFAULT_TEST maxconcur_incr
  # Group name -> glob of hwtg_ref test names it expands to.
  variable GROUPS [dict create wr maxwr_* rd maxrd_* concur maxconcur_* all max*]
  variable script_dir   [file dirname [file normalize [info script]]]
  variable xsdb_dir     [file dirname $script_dir]
}

proc full_example::usage {} {
  variable DEFAULT_TEST
  return "usage: run.tcl ?-apu <int>? ?-dpc <int>? ?-pmc <int>? ?-test <testname|wr|rd|concur|all>? ?-report? ?-prefix <foo>? (default test: $DEFAULT_TEST)"
}

# Returns the names (without the _test.tcl suffix) available in hwtg_ref/.
proc full_example::list_tests {} {
  variable xsdb_dir
  set names {}
  foreach f [lsort [glob -nocomplain -directory [file join $xsdb_dir hwtg_ref] *_test.tcl]] {
    lappend names [regsub {_test\.tcl$} [file tail $f] {}]
  }
  return $names
}

# Parses the option list into a dict with keys test/report/prefix and, if
# given, apu/dpc/pmc. An absent -apu/-dpc/-pmc is left out of the dict, so the
# caller falls back to each command's own default target.
proc full_example::parse_args {argv} {
  variable DEFAULT_TEST
  set opts [dict create test $DEFAULT_TEST report 0 prefix ""]
  set n [llength $argv]
  for {set i 0} {$i < $n} {incr i} {
    set flag [lindex $argv $i]
    if {$flag eq "-report"} {
      dict set opts report 1
      continue
    }
    if {$flag ni {-apu -dpc -pmc -test -prefix}} {
      error "full_example: unknown option '$flag' -- [usage]"
    }
    if {$i + 1 >= $n} {
      error "full_example: option $flag needs a value -- [usage]"
    }
    incr i
    set val [lindex $argv $i]
    switch -- $flag {
      -test {
        dict set opts test [regsub {_test$} $val {}]
      }
      -prefix {
        # No "." or "/": perf::raw_to_file drops everything after the first
        # "." of a file name, so a dotted prefix would truncate the name.
        if {![regexp {^[A-Za-z0-9_-]+$} $val]} {
          error "full_example: -prefix '$val' is invalid -- use only letters, digits, \"_\" and \"-\""
        }
        dict set opts prefix $val
      }
      default {
        dict set opts [string range $flag 1 end] \
          [chk::int full_example [string range $flag 1 end] $val 0]
      }
    }
  }
  if {[dict get $opts prefix] ne "" && ![dict get $opts report]} {
    puts "WARNING: full_example: -prefix only names the -report files; it is ignored without -report"
  }
  return $opts
}

# Tests to run for a -test value: a group name (wr, rd, concur, all) expands to
# every matching test in hwtg_ref/; anything else is a single test name.
proc full_example::tests_for {test} {
  variable GROUPS
  if {![dict exists $GROUPS $test]} { return [list $test] }
  set pat [dict get $GROUPS $test]
  set tests {}
  foreach t [list_tests] {
    if {[string match $pat $t]} { lappend tests $t }
  }
  if {![llength $tests]} {
    error "full_example: no tests match group '$test' in hwtg_ref/"
  }
  return $tests
}

# maxconcur_incr -> concur, maxrd_incr -> rd, maxwr_rand -> wr_rand,
# basic -> basic: the test name minus its "max" prefix and "_incr" suffix.
proc full_example::short_name {test} {
  regsub {^max}   $test {} short
  regsub {_incr$} $short {} short
  return $short
}

# Writes the perf::report_to_file / perf::raw_to_file files for one test and
# returns their names. The perf data is whatever the test just captured.
proc full_example::write_reports {test prefix} {
  set base [expr {$prefix ne "" ? "${prefix}_" : ""}]perf_[short_name $test]
  perf::report_to_file {} ${base}_report.txt
  perf::raw_to_file    {} txt ${base}_raw
  return [list ${base}_report.txt ${base}_raw.txt]
}

# Sources a hwtg_ref test at global scope (the tests use bare globals and
# fully-qualified package commands), answering its stdin Y/N launch prompt
# with "Y". gets is restored even if the test errors.
proc full_example::run_test {path} {
  rename ::gets ::full_example::real_gets
  proc ::gets {args} {
    if {[lindex $args 0] ne "stdin"} {
      return [uplevel 1 [list ::full_example::real_gets {*}$args]]
    }
    puts "Y  (auto-answered by run.tcl)"
    after 3000
    if {[llength $args] == 2} {
      upvar 1 [lindex $args 1] var
      set var Y
      return 1
    }
    return Y
  }
  set rc [catch {uplevel #0 [list source $path]} result opts]
  rename ::gets {}
  rename ::full_example::real_gets ::gets
  if {$rc} { return -options $opts $result }
  return $result
}

proc full_example::main {argv} {
  variable xsdb_dir

  # Loads every package (design:: ... pm::, plus the chk:: validators).
  source [file join $xsdb_dir all.tcl]

  set opts [parse_args $argv]
  set test   [dict get $opts test]
  set report [dict get $opts report]
  set prefix [dict get $opts prefix]
  # Every test file is checked before any hardware is touched.
  set tests [tests_for $test]
  foreach t $tests {
    set test_file [file join $xsdb_dir hwtg_ref ${t}_test.tcl]
    if {![file exists $test_file]} {
      error "full_example: test '$t' not found ($test_file) -- available: wr, rd, concur, all, [join [list_tests] {, }]"
    }
  }
  puts "INFO: full_example: test=$test report=$report prefix=[expr {$prefix ne {} ? $prefix : {none}}] apu=[expr {[dict exists $opts apu] ? [dict get $opts apu] : {default}}] dpc=[expr {[dict exists $opts dpc] ? [dict get $opts dpc] : {default}}] pmc=[expr {[dict exists $opts pmc] ? [dict get $opts pmc] : {default}}]"

  set apu_arg {}
  set dpc_arg {}
  set pmc_arg {}
  if {[dict exists $opts apu]} { set apu_arg [list [dict get $opts apu]] }
  if {[dict exists $opts dpc]} { set dpc_arg [list [dict get $opts dpc]] }
  if {[dict exists $opts pmc]} { set pmc_arg [list [dict get $opts pmc]] }

  puts "\n=== 1/5: discover the design (.hwh) ==="
  design::discover [pwd]

  puts "\n=== 2/5: program the device and bring up the link ==="
  design::connect
  if {![design::program {*}$pmc_arg]} {
    error "full_example: CXL link did not come up after design::program -- aborting before any traffic"
  }

  puts "\n=== 3/5: configure the link partner (BARs + HDM decoder) ==="
  ecam::connect {*}$apu_arg
  ecam::setup_ep_bars
  ecam::setup_hdm decoder

  puts "\n=== 4/5: connect to the DPC ==="
  hwtg::connect {*}$dpc_arg

  puts "\n=== 5/5: run test(s): [join $tests {, }] (then perf::report, if no errors) ==="
  set files {}
  set n [llength $tests]
  set k 0
  foreach t $tests {
    incr k
    if {$n > 1} { puts "\n--- test $k/$n: $t ---" }
    run_test [file join $xsdb_dir hwtg_ref ${t}_test.tcl]
    if {$report} {
      lappend files {*}[write_reports $t $prefix]
    }
  }
  if {$report} {
    puts "\nINFO: full_example: wrote [llength $files] performance file(s) to [pwd]:"
    foreach f $files { puts "  $f" }
  }
}

full_example::main [expr {[info exists ::argv] ? $::argv : {}}]

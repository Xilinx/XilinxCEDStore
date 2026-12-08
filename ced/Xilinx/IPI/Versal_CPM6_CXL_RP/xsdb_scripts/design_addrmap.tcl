# design_addrmap.tcl
#
# The one .hwh-parsing pass for the whole session: discovers custom_axi_tg
# per-cpi base addresses (for hwtg::), the axil_gpio4_0 base address (for
# hwtg::ext_trigger/ext_trigger_all), uram_sdp_4Kx44 per-(cpi,iface) base addresses (for
# perf::), the cxl1_clk clock frequency (for perf::), and the
# gpio_ext_axil_0 base address and clock frequency (for gpio::), and the
# axil_cxl_pm_viral_0 base address (for pm::), and the CPM6 Ctrl1 RP/EP
# config-space (ECAM) window base addresses (for ecam::). Every other
# package reads these back through the accessors below instead of parsing
# the .hwh itself.

namespace eval design {
  variable TG_BASE        ;# array: cpi -> custom_axi_tg base address
  array set TG_BASE {}
  variable GPIO_BASE_ADDR ""
  variable GPIO_EXT_BASE_ADDR ""  ;# gpio_ext_axil_0 (board LEDs/buttons/switches)
  variable GPIO_EXT_CLK_HZ ""     ;# its CLK_FREQ_HZ; "" until discovered/set
  variable PM_BASE_ADDR ""        ;# axil_cxl_pm_viral_0 (CPM6 PM + viral)
  variable ECAM_BASE      ;# array: rp|ep -> config-space window base address
  array set ECAM_BASE {}
  # Host memory windows BARs can be assigned from, built from the CPM6 Ctrl1
  # outbound regions whose target is MEM. Each is a list of {base size};
  # "32" = entirely below 4 GB, "64" = at/above 4 GB. Lowest address first.
  variable MEM_WINDOWS
  array set MEM_WINDOWS {32 {} 64 {}}
  variable URAM_BASE      ;# array: idx (cpi*4+iface_offset) -> base address
  array set URAM_BASE {}
  variable CLK_HZ ""      ;# "" until discovered/set
  variable DISCOVERED 0   ;# 1 once design::discover has completed successfully

  variable IFACE_OFFSET
  array set IFACE_OFFSET {f2a_req 0 f2a_data 1 a2f_data 2 a2f_rsp 3}
}

# Locates the single top-level BD .hwh under a generated project directory.
# Does NOT match the many per-IP .hwh files nested under .../bd/<name>/ip/...
# because those sit one directory level deeper.
proc design::get_hwh_path {proj_dir} {
  set matches [glob -nocomplain -directory $proj_dir -- \
    "*.gen/sources_1/bd/*/hw_handoff/*.hwh"]
  if {[llength $matches] == 0} {
    error "no top-level .hwh found under $proj_dir/*.gen/sources_1/bd/*/hw_handoff/ -- has the block design been generated (generate_target all) yet?"
  }
  if {[llength $matches] > 1} {
    error "multiple .hwh candidates found under $proj_dir: $matches -- pass the exact .hwh path to design::discover instead of a project directory"
  }
  return [lindex $matches 0]
}

# path may be either a project directory (p, the parent of p.gen/p.sim/...)
# or the exact .hwh file. Populates TG_BASE, GPIO_BASE_ADDR, URAM_BASE,
# CLK_HZ, GPIO_EXT_BASE_ADDR, GPIO_EXT_CLK_HZ and PM_BASE_ADDR.
proc design::discover {args} {
  variable TG_BASE
  variable GPIO_BASE_ADDR
  variable GPIO_EXT_BASE_ADDR
  variable GPIO_EXT_CLK_HZ
  variable PM_BASE_ADDR
  variable ECAM_BASE
  variable MEM_WINDOWS
  variable URAM_BASE
  variable CLK_HZ
  variable DISCOVERED

  chk::nargs design::discover $args 0 1 "?project_dir|hwh_file?"
  lassign $args path
  if {$path eq ""} { set path ./ }
  if {![file exists $path]} {
    error "design::discover: path '$path' does not exist -- expected a generated project directory or the exact top-level .hwh file"
  }
  set hwh_path [expr {[file isdirectory $path] ? [get_hwh_path $path] : $path}]

  set fh [open $hwh_path r]
  set data [read $fh]
  close $fh
  set lines [split $data "\n"]

  array unset TG_BASE
  array set TG_BASE {}
  array unset URAM_BASE
  array set URAM_BASE {}
  array unset ECAM_BASE
  array set ECAM_BASE {}
  array set MEM_WINDOWS {32 {} 64 {}}
  set GPIO_BASE_ADDR ""
  set GPIO_EXT_BASE_ADDR ""
  set GPIO_EXT_CLK_HZ ""
  set PM_BASE_ADDR ""
  set CLK_HZ ""

  # Every custom_axi_tg instance is named cxl_datapath_<N>_custom_axi_tg_<N>
  # by run.tcl's create_hier_cell_cxl_datapath, so the index appears twice
  # in its own instance name -- the backreference keeps this from matching
  # some other, unrelated instance.
  set cpi_indices {}
  foreach line $lines {
    if {[regexp {MODTYPE="custom_axi_tg"} $line] &&
        [regexp {INSTANCE="cxl_datapath_([0-9]+)_custom_axi_tg_\1"} $line -> idx]} {
      lappend cpi_indices $idx
    }
  }
  if {[llength $cpi_indices] == 0} {
    error "no custom_axi_tg instances found in $hwh_path -- wrong file, or NUM_CPI=0?"
  }
  foreach idx [lsort -unique -integer $cpi_indices] {
    set inst "cxl_datapath_${idx}_custom_axi_tg_${idx}"
    set base ""
    foreach line $lines {
      if {[string first "INSTANCE=\"$inst\"" $line] >= 0 &&
          [regexp {SLAVEBUSINTERFACE="s_axil"} $line] &&
          [regexp {BASEVALUE="(0x[0-9a-fA-F]+)"} $line -> hexval]} {
        set base $hexval
        break
      }
    }
    if {$base eq ""} {
      error "found custom_axi_tg instance $idx in $hwh_path but no s_axil MEMRANGE for it"
    }
    set TG_BASE($idx) [expr {$base}]
  }

  foreach line $lines {
    if {[string first "INSTANCE=\"axil_gpio4_0\"" $line] >= 0 &&
        [regexp {SLAVEBUSINTERFACE="S_AXI"} $line] &&
        [regexp {BASEVALUE="(0x[0-9a-fA-F]+)"} $line -> hexval]} {
      set GPIO_BASE_ADDR [expr {$hexval}]
      break
    }
  }
  if {$GPIO_BASE_ADDR eq ""} {
    puts "WARNING: axil_gpio4_0 base address not found in $hwh_path; hwtg::ext_trigger_all will be unavailable"
  }

  foreach line $lines {
    if {[string first "INSTANCE=\"gpio_ext_axil_0\"" $line] >= 0 &&
        [regexp {SLAVEBUSINTERFACE="S_AXI"} $line] &&
        [regexp {BASEVALUE="(0x[0-9a-fA-F]+)"} $line -> hexval]} {
      set GPIO_EXT_BASE_ADDR [expr {$hexval}]
      break
    }
  }
  if {$GPIO_EXT_BASE_ADDR eq ""} {
    puts "WARNING: gpio_ext_axil_0 base address not found in $hwh_path; gpio:: will be unavailable"
  }

  foreach line $lines {
    if {[string first "INSTANCE=\"axil_cxl_pm_viral_0\"" $line] >= 0 &&
        [regexp {SLAVEBUSINTERFACE="s_axil"} $line] &&
        [regexp {BASEVALUE="(0x[0-9a-fA-F]+)"} $line -> hexval]} {
      set PM_BASE_ADDR [expr {$hexval}]
      break
    }
  }
  if {$PM_BASE_ADDR eq ""} {
    puts "WARNING: axil_cxl_pm_viral_0 base address not found in $hwh_path; pm:: will be unavailable"
  }

  # RP/EP config-space windows. Each is a CPM6 Ctrl1 outbound region whose
  # TARGET is a configuration-cycle type: CFG_TYPE1 is the RP window (this
  # design's own Root Port) and CFG_TYPE0 is the EP window (the downstream
  # Endpoint). They are read from the CPM6_CONFIG parameter that ps_wizard_0
  # carries in the .hwh (a flat "KEY VALUE KEY VALUE ..." string); the
  # *_CONFIG_INTERNAL copy is deliberately not matched.
  set cpm6_cfg ""
  foreach line $lines {
    if {[regexp {<PARAMETER NAME="CPM6_CONFIG" VALUE="([^"]*)"} $line -> cpm6_cfg]} { break }
  }
  for {set n 0} {$n < 16} {incr n} {
    if {![regexp "CPM6_CTRL1_OUTBOUND_REGION${n}_TARGET (\\S+)" $cpm6_cfg -> tgt]} { continue }
    if {![regexp "CPM6_CTRL1_OUTBOUND_REGION${n}_BASEADDR (\\S+)" $cpm6_cfg -> addr]} { continue }
    set addr [expr {[string map {_ {}} $addr]}]
    if {$tgt eq "CFG_TYPE1" && ![info exists ECAM_BASE(rp)]} { set ECAM_BASE(rp) $addr }
    if {$tgt eq "CFG_TYPE0" && ![info exists ECAM_BASE(ep)]} { set ECAM_BASE(ep) $addr }
  }
  foreach t {rp ep} {
    if {![info exists ECAM_BASE($t)]} {
      puts "WARNING: no CPM6 Ctrl1 outbound region for the $t config-space window found in $hwh_path; ecam:: accesses to $t will error"
    }
  }

  # Memory windows for BAR assignment: every in-use outbound region with
  # TARGET MEM. The *_CONFIG_INTERNAL copy of CPM6_CONFIG is used here since
  # it lists every region key (TARGET included) even where the user config
  # left it at its default. A region's host range is
  # [BASEADDR, LIMITADDR | 0xFFFF] (LIMITADDR is the base of its last 64 KB
  # block). BARs are programmed with PCIe-side addresses, which equal the host
  # addresses only when TRGTADDR == BASEADDR; regions where they differ are
  # skipped. Overlapping/adjacent regions are merged, and a merged range that
  # straddles 4 GB is split there.
  set cpm6_int ""
  foreach line $lines {
    if {[regexp {<PARAMETER NAME="CPM6_CONFIG_INTERNAL" VALUE="([^"]*)"} $line -> cpm6_int]} { break }
  }
  if {$cpm6_int eq ""} { set cpm6_int $cpm6_cfg }
  set num_ob 0
  regexp {CPM6_CTRL1_NUM_OUTBOUND_REGIONS (\d+)} $cpm6_int -> num_ob
  set ranges {}
  for {set n 0} {$n < $num_ob} {incr n} {
    if {![regexp "CPM6_CTRL1_OUTBOUND_REGION${n}_TARGET (\\S+)" $cpm6_int -> tgt] || $tgt ne "MEM"} { continue }
    if {![regexp "CPM6_CTRL1_OUTBOUND_REGION${n}_BASEADDR (\\S+)" $cpm6_int -> b] ||
        ![regexp "CPM6_CTRL1_OUTBOUND_REGION${n}_LIMITADDR (\\S+)" $cpm6_int -> l]} { continue }
    set b [expr {[string map {_ {}} $b]}]
    set e [expr {[string map {_ {}} $l] | 0xFFFF}]
    if {[regexp "CPM6_CTRL1_OUTBOUND_REGION${n}_TRGTADDR (\\S+)" $cpm6_int -> t] &&
        [expr {[string map {_ {}} $t]}] != $b} {
      puts "WARNING: outbound region $n maps host [format 0x%X $b] to PCIe address $t (not identity) -- not used as a BAR window"
      continue
    }
    lappend ranges [list $b $e]
  }
  set merged {}
  foreach r [lsort -integer -index 0 $ranges] {
    lassign $r b e
    if {[llength $merged] && $b <= [lindex $merged end 1] + 1} {
      if {$e > [lindex $merged end 1]} { lset merged end 1 $e }
    } else {
      lappend merged [list $b $e]
    }
  }
  set four_gb 0x100000000
  foreach r $merged {
    lassign $r b e
    if {$e < $four_gb} {
      lappend MEM_WINDOWS(32) [list $b [expr {$e - $b + 1}]]
    } elseif {$b >= $four_gb} {
      lappend MEM_WINDOWS(64) [list $b [expr {$e - $b + 1}]]
    } else {
      lappend MEM_WINDOWS(32) [list $b [expr {$four_gb - $b}]]
      lappend MEM_WINDOWS(64) [list $four_gb [expr {$e - $four_gb + 1}]]
    }
  }
  if {[llength $MEM_WINDOWS(64)] == 0} {
    puts "WARNING: no 64-bit memory window found in $hwh_path (no matching MEM outbound region); ecam::setup_ep_bars will error"
  }
  if {[llength $MEM_WINDOWS(32)] == 0} {
    puts "INFO: this design has no 32-bit memory window (no MEM outbound region below 4 GB)"
  }

  # The block's CLK_FREQ_HZ parameter is the clock its blink/PWM/debounce
  # timing is built from (run.tcl sets it to the 100 MHz PL0 peripheral clock); it
  # appears on the PARAMETER lines under the block's own MODULE tag.
  set in_gpio_ext 0
  foreach line $lines {
    if {[regexp {<MODULE } $line]} {
      set in_gpio_ext [expr {[string first "INSTANCE=\"gpio_ext_axil_0\"" $line] >= 0}]
    } elseif {$in_gpio_ext &&
              [regexp {<PARAMETER NAME="CLK_FREQ_HZ" VALUE="([0-9]+)"} $line -> hz]} {
      set GPIO_EXT_CLK_HZ $hz
      break
    }
  }
  if {$GPIO_EXT_CLK_HZ eq "" && $GPIO_EXT_BASE_ADDR ne ""} {
    # Fall back to the PL clock the block runs from
    foreach line $lines {
      if {[regexp {NAME="pl0_ref_clk"} $line] &&
          [regexp {CLKFREQUENCY="([0-9]+)"} $line -> hz]} {
        set GPIO_EXT_CLK_HZ $hz
        break
      }
    }
  }
  if {$GPIO_EXT_CLK_HZ eq "" && $GPIO_EXT_BASE_ADDR ne ""} {
    puts "WARNING: gpio_ext_axil_0 clock frequency not found in $hwh_path -- gpio::led_blink will error until you call design::set_ext_gpio_clk_hz <hz> manually."
  }

  # perf_measurement/uram_sdp_4Kx44_<idx> flattens to
  # perf_measurement_uram_sdp_4Kx44_<idx> -- no backreference needed since
  # this hierarchy is a single top-level cell, not per-CPI.
  set uram_indices {}
  foreach line $lines {
    if {[regexp {MODTYPE="uram_sdp_4Kx44"} $line] &&
        [regexp {INSTANCE="perf_measurement_uram_sdp_4Kx44_([0-9]+)"} $line -> idx]} {
      lappend uram_indices $idx
    }
  }
  foreach idx [lsort -unique -integer $uram_indices] {
    set inst "perf_measurement_uram_sdp_4Kx44_${idx}"
    set base ""
    foreach line $lines {
      if {[string first "INSTANCE=\"$inst\"" $line] >= 0 &&
          [regexp {SLAVEBUSINTERFACE="s_axil"} $line] &&
          [regexp {BASEVALUE="(0x[0-9a-fA-F]+)"} $line -> hexval]} {
        set base $hexval
        break
      }
    }
    if {$base eq ""} {
      error "found uram_sdp_4Kx44 instance $idx in $hwh_path but no s_axil MEMRANGE for it"
    }
    set URAM_BASE($idx) [expr {$base}]
  }
  if {[llength $uram_indices] == 0} {
    puts "WARNING: no uram_sdp_4Kx44 instances found in $hwh_path; perf:: will be unavailable"
  }

  # cxl1_clk drives perf_measurement/clk AND every cxl_datapath_N/m_axi_aclk
  # (run.tcl: both via `connect_bd_net -net cxl1_clk`) -- authoritative for
  # the perf-monitor's freerun_cnt32 tick rate.
  foreach line $lines {
    if {[regexp {NAME="cxl1_clk"} $line] &&
        [regexp {CLKFREQUENCY="([0-9]+)"} $line -> hz]} {
      set CLK_HZ $hz
      break
    }
  }
  if {$CLK_HZ eq ""} {
    puts "WARNING: no PORT with NAME=\"cxl1_clk\" found in $hwh_path -- clock frequency auto-discovery failed."
    puts "WARNING: perf::latency / perf::bandwidth will error until you call design::set_clk_hz <hz> manually."
  } else {
    puts "INFO: clock auto-discovered: CLK_HZ=$CLK_HZ ([format %.2f [expr {$CLK_HZ / 1e6}]] MHz, from cxl1_clk)"
  }

  puts "INFO: design address map discovered from:"
  puts "  $hwh_path"
  puts "INFO: NUM_CPI=[get_num_cpi] (valid datapath indices: [get_cxl_indices])"
  foreach t {rp ep} {
    if {[info exists ECAM_BASE($t)]} {
      puts "INFO: ECAM base $t: [format 0x%X $ECAM_BASE($t)]"
    }
  }
  foreach w {32 64} {
    foreach win $MEM_WINDOWS($w) {
      lassign $win b s
      puts [format "INFO: ${w}-bit memory window: 0x%X - 0x%X (%s)" $b [expr {$b + $s - 1}] [design::human_size $s]]
    }
  }
  set DISCOVERED 1
  return
}

proc design::get_num_cpi {} { return [llength [get_cxl_indices]] }

proc design::get_cxl_indices {} {
  variable TG_BASE
  return [lsort -integer [array names TG_BASE]]
}

proc design::get_tg_base {cpi} {
  variable TG_BASE
  if {![info exists TG_BASE($cpi)]} {
    error "datapath $cpi does not exist in this design (valid indices: [get_cxl_indices]) -- call design::discover first if this looks wrong"
  }
  return $TG_BASE($cpi)
}

proc design::get_trig_gpio_base {} {
  variable GPIO_BASE_ADDR
  if {$GPIO_BASE_ADDR eq ""} {
    error "axil_gpio4_0 base address is not loaded -- call design::discover first"
  }
  return $GPIO_BASE_ADDR
}

proc design::get_ext_gpio_base {} {
  variable GPIO_EXT_BASE_ADDR
  if {$GPIO_EXT_BASE_ADDR eq ""} {
    error "gpio_ext_axil_0 base address is not loaded -- call design::discover first"
  }
  return $GPIO_EXT_BASE_ADDR
}

# ECAM (config-space) window base for "rp" or "ep", as discovered from the
# .hwh. Returns "" if design::discover hasn't run (or found no such window),
# so the caller can decide on a fallback.
proc design::get_ecam_base {target} {
  variable ECAM_BASE
  if {$target ne "rp" && $target ne "ep"} {
    error "unknown ecam target '$target' (expected one of: rp, ep)"
  }
  if {[info exists ECAM_BASE($target)]} { return $ECAM_BASE($target) }
  return ""
}

proc design::human_size {bytes} {
  if {$bytes >= 0x40000000} {
    return [format "%.2f GB" [expr {double($bytes) / 0x40000000}]]
  } elseif {$bytes >= 0x100000} {
    return [format "%.2f MB" [expr {double($bytes) / 0x100000}]]
  } elseif {$bytes >= 0x400} {
    return [format "%.2f KB" [expr {double($bytes) / 0x400}]]
  } else {
    return [format "%d B" $bytes]
  }
}

# Host memory windows (pools) BARs can be assigned from: bits is 32 or 64;
# returns a list of {base size}, lowest address first ({} if there are none or
# design::discover hasn't run).
proc design::get_mem_windows {bits} {
  variable MEM_WINDOWS
  if {$bits ne "32" && $bits ne "64"} { error "design::get_mem_windows: bits must be 32 or 64" }
  return $MEM_WINDOWS($bits)
}

proc design::get_pm_base {} {
  variable PM_BASE_ADDR
  if {$PM_BASE_ADDR eq ""} {
    error "axil_cxl_pm_viral_0 base address is not loaded -- call design::discover first"
  }
  return $PM_BASE_ADDR
}

proc design::get_ext_gpio_clk_hz {} {
  variable GPIO_EXT_CLK_HZ
  if {$GPIO_EXT_CLK_HZ eq ""} {
    error "gpio_ext_axil_0 clock frequency is not set -- call design::discover (auto-discovery) or design::set_ext_gpio_clk_hz <hz> manually"
  }
  return $GPIO_EXT_CLK_HZ
}

proc design::set_ext_gpio_clk_hz {args} {
  variable GPIO_EXT_CLK_HZ
  chk::nargs design::set_ext_gpio_clk_hz $args 1 1 "hz"
  lassign $args hz
  chk::posnum design::set_ext_gpio_clk_hz hz $hz
  set GPIO_EXT_CLK_HZ $hz
  puts "INFO: gpio_ext_axil_0 clock manually set to $GPIO_EXT_CLK_HZ ([format %.2f [expr {$GPIO_EXT_CLK_HZ / 1e6}]] MHz)"
}

proc design::get_uram_base {cpi iface} {
  variable IFACE_OFFSET
  variable URAM_BASE
  set cpi [chk::int design::get_uram_base cpi $cpi 0]
  if {![info exists IFACE_OFFSET($iface)]} {
    error "unknown perf interface '$iface' (expected one of: [array names IFACE_OFFSET])"
  }
  set idx [expr {$cpi * 4 + $IFACE_OFFSET($iface)}]
  if {![info exists URAM_BASE($idx)]} {
    error "perf uram for cpi=$cpi iface=$iface (idx=$idx) does not exist in this design (valid cpi indices: [get_cxl_indices]) -- call design::discover first if this looks wrong"
  }
  return $URAM_BASE($idx)
}

proc design::get_clk_hz {} {
  variable CLK_HZ
  if {$CLK_HZ eq ""} {
    error "CLK_HZ is not set -- call design::discover (auto-discovery) or design::set_clk_hz <hz> manually"
  }
  return $CLK_HZ
}

proc design::set_clk_hz {args} {
  variable CLK_HZ
  chk::nargs design::set_clk_hz $args 1 1 "hz"
  lassign $args hz
  chk::posnum design::set_clk_hz hz $hz
  set CLK_HZ $hz
  puts "INFO: CLK_HZ manually set to $CLK_HZ ([format %.2f [expr {$CLK_HZ / 1e6}]] MHz)"
}

# pm.tcl - top-level loader for the CPM6 power-management / viral control
# library: sending and receiving CXL PM VDMs, viral send/receive status and
# the two interrupt controls, all on axil_cxl_pm_viral_0.
# Requires design:: and control:: already loaded (for the address map
# discovery and the JTAG register transport respectively) -- source
# design.tcl and control.tcl first, or just source all.tcl.
#
#   source xsdb_scripts/all.tcl
#   design::discover [pwd]
#   design::connect
#   design::program                 ;# loads the PDI
#   pm::connect
#   pm::status
#   pm::send_vdm pmgo -ltr 0x1234
#   pm::get_vdm
#   pm::get_vdm_clear
#   pm::irq_config pm all
#   pm::irq_config viral on
#   pm::viral_status

set pm_script_dir [file dirname [file normalize [info script]]]

if {![llength [info commands ::design::get_pm_base]]} {
  error "pm requires design to be loaded first -- run: source [file join $pm_script_dir design.tcl]"
}
if {![llength [info commands ::control::rd32]]} {
  error "pm requires control to be loaded first -- run: source [file join $pm_script_dir control.tcl]"
}

source [file join $pm_script_dir pkg_help.tcl]
source [file join $pm_script_dir pkg_args.tcl]
source [file join $pm_script_dir pm_pkg.tcl]
source [file join $pm_script_dir pm_cmds.tcl]
source [file join $pm_script_dir pm_help.tcl]
unset pm_script_dir

puts "INFO: pm loaded."
puts "INFO: Run pm::help (or pm::h) for the command reference; pm::help <cmd> for detailed help on one command."

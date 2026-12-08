# design_pkg.tcl
#
# Constants for board bring-up and JTAG target selection.

namespace eval design {
  # Default JTAG target for design::connect and design::program: a
  # `targets -set -filter` name pattern for "the Versal". It selects the
  # first match, so with several devices on the chain pass an index or a
  # more specific pattern to design::connect / design::program, or for the
  # whole session `set design::TARGET_PATTERN <pattern>`.
  variable TARGET_PATTERN {*Versal*xc2vp*}
}

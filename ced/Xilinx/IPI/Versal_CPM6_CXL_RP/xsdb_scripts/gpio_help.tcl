# gpio_help.tcl

namespace eval gpio {
  variable COMMANDS {
    connect dump
    led_status led_write led_set led_mode led_blink led_pwm led_breath led_off
    btn sw read
    irq_config irq_status irq_clear
    soft_reset
  }

  array set CMD_SUMMARY {
    connect     "select the DPC xsdb target"
    dump        "print every readable register, by offset"
    led_status  "print enable and mode of all 8 LEDs (LEDs 4..7 are read-only)"
    led_write   "write all 4 register-controlled LED values (or enables) at once"
    led_set     "turn one LED on or off (or enable/disable its blink/PWM/breath)"
    led_mode    "set one LED's mode: static, blink, pwm, or breath"
    led_blink   "blink one LED with a period given as <x>ms or <y>s"
    led_pwm     "drive one LED with a PWM duty cycle, <n>% with n 0..100"
    led_breath  "make one LED breathe (fade up and down at a fixed rate)"
    led_off     "LEDs 0..3 off and back to static mode"
    btn         "return the 5 debounced pushbuttons as an integer"
    sw          "return the 4 debounced DIP switches as an integer"
    read        "print the debounced inputs and their pending event status"
    irq_config  "choose which edges latch an event per input, and the interrupt enables"
    irq_status  "return a group's sticky event status bits (does not clear them)"
    irq_clear   "clear a group's sticky event status bits"
    soft_reset  "reset the GPIO block's registers, LED engine and debouncers"
  }

  array set CMD_HELP {}

  set CMD_HELP(connect) [join {
    {Usage: gpio::connect ?target_index|name_pattern?}
    {}
    {Optional target override: a plain integer is `targets -set <index>`;}
    {anything else is a `targets -set -filter {name =~ ...}` pattern.}
    {Default: {*DPC*}. With several devices on the JTAG chain a}
    {pattern selects the first match -- run `targets` and pass an index to}
    {pick a specific device.}
    {}
    {Selects the DPC (PMC Debug Packet Controller) xsdb target by default, printing}
    {the specific target index and name landed on. Independent of}
    {design::connect -- it's purely a board-specific target-selection step.}
    {No register is read.}
  } "\n"]

  set CMD_HELP(dump) [join {
    {No args.}
    {}
    {Reads and prints every readable register of gpio_ext_axil_0 as}
    {offset, name and raw 32-bit value. SOFT_RESET is write-only and is not}
    {read. Requires design::discover to have found the block.}
  } "\n"]

  set CMD_HELP(led_status) [join {
    {No args.}
    {}
    {Prints the enable (LED_VAL) and mode (LED_MODE) of all 8 LEDs. LEDs}
    {0..3 are register controlled. LEDs 4..7 are driven by hardware and}
    {read-only: each press of pushbutton 4 steps them ON (static, enabled),}
    {OFF (static, disabled), BLINK, BREATH. Writes to them are ignored.}
  } "\n"]

  set CMD_HELP(led_write) [join {
    {Args:}
    {  value -- 4-bit value, one bit per LED (integer, 0..0xF)}
    {}
    {Writes LED_VAL. In static mode each bit is the LED value; in blink,}
    {PWM or breath mode it is that LED's enable.}
    {Only LEDs 0..3 are register controlled. LEDs 4..7 are driven by}
    {hardware: each press of pushbutton 4 steps them through ON, OFF,}
    {BLINK, BREATH. They are read-only (see led_status); writes are ignored.}
  } "\n"]

  set CMD_HELP(led_set) [join {
    {Args:}
    {  led   -- LED index (integer, 0..3)}
    {  state -- on or off}
    {}
    {Read-modify-write of one LED_VAL bit. In blink, PWM or breath mode this}
    {enables or disables the pattern (disabled holds the LED off).}
  } "\n"]

  set CMD_HELP(led_mode) [join {
    {Args:}
    {  led  -- LED index (integer, 0..3)}
    {  mode -- one of: blink breath pwm static}
    {}
    {Breath ramps the LED from 0% to 100% and back at a fixed rate (set by}
    {the block's BREATH_MS parameter); LED_CNT is not used.}
    {Read-modify-write of that LED's nibble in LED_MODE. Does not change}
    {LED_VAL or the LED's LED_CNT value.}
  } "\n"]

  set CMD_HELP(led_blink) [join {
    {Args:}
    {  led    -- LED index (integer, 0..3)}
    {  period -- full on+off period, <x>ms or <y>s (e.g. 250ms, 1.5s)}
    {            The unit is required.}
    {}
    {Writes the blink counter, sets the LED to blink mode, and enables it.}
    {The LED toggles every N+1 clocks, so the period is programmed in}
    {steps of 2 clocks of the block's clock (design::get_ext_gpio_clk_hz).}
    {The period actually programmed is printed.}
    {The shortest period is 2 clocks; the longest is 2*2^32 clocks.}
  } "\n"]

  set CMD_HELP(led_pwm) [join {
    {Args:}
    {  led  -- LED index (integer, 0..3)}
    {  duty -- duty cycle as <n>%, n a whole number 0..100 (e.g. 62%).}
    {          The % is required.}
    {}
    {Writes the duty cycle, sets the LED to PWM mode, and enables it.}
    {All PWM LEDs share one time base at the block's fixed PWM frequency.}
  } "\n"]

  set CMD_HELP(led_breath) [join {
    {Args:}
    {  led -- LED index (integer, 0..3)}
    {}
    {Sets the LED to breath mode and enables it. The duty cycle ramps}
    {0% -> 100% -> 0% at a rate fixed in hardware (BREATH_MS parameter);}
    {LED_CNT is not used. All breathing LEDs share one time base.}
  } "\n"]

  set CMD_HELP(led_off) [join {
    {No args.}
    {}
    {Writes 0 to LED_VAL and LED_MODE: LEDs 0..3 off and in static mode.}
    {LEDs 4..7 are hardware controlled and are not affected.}
    {The LED_CNT values are left as they are.}
  } "\n"]

  set CMD_HELP(btn) [join {
    {No args.}
    {}
    {Returns the 5 debounced pushbuttons as an integer, bit i = pushbutton}
    {i (1 = pressed). Pushbutton 4 also steps LEDs 7:4 in hardware.}
  } "\n"]

  set CMD_HELP(sw) [join {
    {No args.}
    {}
    {Returns the 4 debounced DIP switches as an integer, bit i = switch i}
    {(1 = on).}
  } "\n"]

  set CMD_HELP(read) [join {
    {No args.}
    {}
    {Prints the debounced pushbuttons (5 bits) and DIP switches (4 bits)}
    {(hex and binary)}
    {along with each group's sticky event status.}
  } "\n"]

  set CMD_HELP(irq_config) [join {
    {Args:}
    {  grp         -- btn or sw}
    {  edges       -- one of: both fall off rise, applied to all inputs;}
    {                or a list with one per input, input 0 first (5 for}
    {                btn, 4 for sw), e.g. for sw {rise off both fall}}
    {  enable_mask -- (optional) which status bits drive the interrupt}
    {                output (integer, 0..0x1F for btn, 0..0xF for sw).}
    {                Left unchanged if omitted.}
    {}
    {Edge control here is only for status/interrupts; it does not affect the}
    {hardware LED stepping by pushbutton 4.}
    {}
    {Writes the group's edge control and, if given, interrupt enable. The}
    {interrupt outputs (btn_irq, switch_irq, any_irq) are not connected to}
    {anything in this design, so use irq_status to see events. The reset}
    {default is both edges, nothing enabled.}
  } "\n"]

  set CMD_HELP(irq_status) [join {
    {Args:}
    {  grp -- btn or sw}
    {}
    {Returns the group's sticky event status bits (integer, 0..0x1F for}
    {btn, 0..0xF for sw). Does}
    {not clear them; use irq_clear. The first sample after reset never}
    {sets a bit.}
  } "\n"]

  set CMD_HELP(irq_clear) [join {
    {Args:}
    {  grp  -- btn or sw}
    {  mask -- status bits to clear (integer, 0..0x1F for btn, 0..0xF for sw)}
    {}
    {Writes the group's status register; each 1 bit clears that event.}
  } "\n"]

  set CMD_HELP(soft_reset) [join {
    {No args.}
    {}
    {Writes the SOFT_RESET register. One clock later the block's registers}
    {return to their reset values (LEDs 3:0 off and static, events and}
    {enables cleared, edge control back to both edges), the LED, blink and}
    {PWM state restarts, LEDs 7:4 return to the ON state of their}
    {pushbutton-driven sequence, and the debouncers re-load their first sample}
    {without raising an event. The AXI interface is not reset.}
    {This is separate from RST_PL bit 0 (control::pl_rst_*), which resets}
    {the block through the PL reset pin.}
  } "\n"]

  proc help {{cmd ""}} { return [::pkg_help gpio $cmd] }
  proc h {{cmd ""}} { return [help $cmd] }
}

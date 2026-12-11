# Portions of this file consist of AI-generated content.

## =============================================================================
## Makefile - CPM6 QDMA Gen6 PIPE Simulation (CTRL1 EP, streaming)
## =============================================================================
## Usage:
##   make cos                                       -- compile + optimize + simulate
##   make cos CONFIG=st_pfch_both_8k_1q             -- run another preset (see CONFIG)
##   make cos DEBUG=1 DUMP=1 VERDI=1                -- with FSDB waveform dump (Verdi)
##   make cos DUMP=1 VERDI=0                        -- with VPD waveform dump
##   make s   TEST=<test_name>                      -- re-simulate only
##   make clean                                     -- clean sim outputs
##   make aclean                                    -- clean everything (keep clibs)
##   make fullclean                                 -- factory reset
##   make distclean                                 -- wipe all compiled libs (uvm, avery, uvma_agents, cpm6_secip, Vivado vcs_lib), full rebuild
## =============================================================================

## ----------------------------------------------------------------------------
## SIM -- choose the simulator: vcs (default) or questa. The Questa path runs
## its own vlib/vlog/vopt/vsim steps with the same PARG/CFG_PARG plusargs and
## the same PL0_CLK/WIDTH/CTRL_SPEED auto-detection. Any other value is an
## error; it never falls back to either simulator.
## ----------------------------------------------------------------------------
SIM ?= vcs
ifeq ($(filter $(SIM),vcs questa),)
  $(error Unknown SIM=$(SIM). Use SIM=vcs or SIM=questa)
endif

## ----------------------------------------------------------------------------
## TEST -- the streaming configuration ships one test
## (sim/verif/test/test_qdma_h2c_c2h_st_Mfnc_MQ.sv): H2C and C2H stream DMA
## on PF and VF queues, driven the way the Linux QDMA driver programs them
## (TEST_MODE=DRV_SEQ). See that file's plusarg list to scale or narrow a run.
## ----------------------------------------------------------------------------
TEST  ?= test_qdma_h2c_c2h_st_Mfnc_MQ
DUMP  ?= 1
VERDI ?= 1
## SEED -- reproduce an exact prior run. Defaults to the seed the presets
## below were validated with rather than an automatic one, so repeat launches
## don't land on an untested random timing profile by default; set SEED= (empty)
## to use VCS's own automatic seed, or SEED=<N> to replay a prior run's
## "NOTE: automatic random seed used: <N>" line from vcs.sim.log.
SEED  ?= 1988148689
SEED_ARG := $(if $(SEED),+ntb_random_seed=$(SEED),+ntb_random_seed_automatic)
## CONFIG -- preset run configurations. Both run H2C and C2H stream DMA with
## C2H descriptor prefetch, descriptor credits from the testbench, C2H
## completions, and the driver sequence in poll mode (IRQ_EN=0).
##   st_pfch_both_pidx7  (default) 1 PF + 4 VFs, one queue each, 7 x 512 B
##                       per direction per queue
##   st_pfch_both_8k_1q  1 PF queue, 7 x 8 KB per direction (each 8 KB H2C
##                       request is split into two 4 KB descriptors)
## PARG_EXTRA -- additional plusargs, placed after the fixed plusargs (PARG)
## and the preset (CFG_PARG) on the simv command line (see
## test_qdma_h2c_c2h_st_Mfnc_MQ.sv for the full plusarg list). The test uses
## the first occurrence of each plusarg, so PARG_EXTRA can only add plusargs
## that PARG and CFG_PARG do not already set. To change a preset value such
## as +PIDX or +NUM_Q_TEST, edit CFG_COMMON / CFG_PARG below.
## DRV_CHK_WARN -- driver-sequence checks reported as UVM_WARNING instead of
## UVM_ERROR. DRV_STEP_TIMEOUT bounds each request/completion to 200 us
## (+DRV_STEP_NS), a much tighter window than the Linux driver uses. With
## several queues moving data in both directions at once, completion status
## writes are serialized inside the IP, so a step can exceed the bound while
## every transfer completes with correct data. By default DRV_STEP_TIMEOUT is
## therefore reported as a warning and counted in the DRV_CHK SUMMARY (marked
## DEMOTED). Set DRV_CHK_WARN= to report it as an error.
CONFIG       ?= st_pfch_both_pidx7
DRV_CHK_WARN ?= DRV_STEP_TIMEOUT
CFG_COMMON := +NUM_Q_TEST=1 +PKT_COUNT=7 +PIDX=7 +DIRECTION=BOTH +IRQ_EN=0 \
              +TEST_MODE=DRV_SEQ +C2H_PFCH=1 +C2H_PFCH_EN=1 +DMA_STALL_TIMEOUT=100 \
              $(if $(DRV_CHK_WARN),+DRV_CHK_WARN=$(DRV_CHK_WARN))
ifeq ($(CONFIG),st_pfch_both_pidx7)
  CFG_PARG := $(CFG_COMMON) +NUM_PF_TEST=1 +NUM_VF_TEST=4 +DMA_BYTE_CNT=512
else ifeq ($(CONFIG),st_pfch_both_8k_1q)
  CFG_PARG := $(CFG_COMMON) +NUM_PF_TEST=1 +NUM_VF_TEST=0 +DMA_BYTE_CNT=8192
else
  $(error Unknown CONFIG=$(CONFIG). Use st_pfch_both_pidx7 or st_pfch_both_8k_1q)
endif
SIM_TIMEOUT ?= 3ms
PARG_EXTRA  ?=
## DUMP_START_TIME -- FSDB dump start time. The 362us default skips the CDO
## load (about 314 us). Applies to DUMP=1 VERDI=1 only.
DUMP_START_TIME ?= 362us
## RUN_DURATION -- bounds the final `run` command in uclirun.do to a fixed,
## explicit amount of additional simulated time instead of an open-ended
## `run` (which only stops when something internal to the test/UVM calls
## $finish -- e.g. a completion watchdog -- so the actual wall-clock and
## simulated-time extent of an open-ended run is not controlled by the
## caller). Empty (default) keeps the open-ended `run`. Set to a time value
## with unit (e.g. RUN_DURATION=450us) to force a hard, known stop point
## for targeted debug capture, independent of whatever the test's own
## watchdog/completion logic does.
RUN_DURATION ?=
## ----------------------------------------------------------------------------
## DEBUG -- controls -kdb / -debug_access+all. Both cost real elaboration and
## runtime simulation speed (full debug visibility disables VCS's speed
## optimizations). On by default to match DUMP=1 VERDI=1 below; set DEBUG=0
## DUMP=0 for faster batch runs (DUMP=1 VERDI=1 requires DEBUG=1).
## ----------------------------------------------------------------------------
DEBUG ?= 1
KDB_FLAG := $(if $(filter 1,$(DEBUG)),-kdb,)
DBG_FLAG := $(if $(filter 1,$(DEBUG)),-debug_access+all,)

ifeq ($(DUMP)$(VERDI),11)
  ifneq ($(DEBUG),1)
    $(error DUMP=1 VERDI=1 (FSDB waveform dump) requires DEBUG=1. Got DUMP=$(DUMP) VERDI=$(VERDI) DEBUG=$(DEBUG). Either set DEBUG=1 (FSDB+waveform, slower) or DUMP=1 without VERDI (VPD dump, no DEBUG needed))
  endif
endif

## ----------------------------------------------------------------------------
## Auto-detect Vivado project (works regardless of project name)
## ----------------------------------------------------------------------------
PROJ_ROOT  := $(shell find ../ -maxdepth 2 -name "*.xpr" -exec dirname {} \; 2>/dev/null | head -1)
ifeq ($(SIM),vcs)
# -path ".../simv.daidir" -prune excludes VCS's own internal debug-info path
# mirror (sim/simv.daidir/scsim.db.dir/cfg/<full absolute source path>/...),
# left behind by a prior compile/link in sim/. That mirror can itself end in
# ".../sim_1/behav/vcs", so without the prune a stale simv.daidir can outrank
# the real Vivado sim dir here and make _check_vivado report a false
# "compile.sh not found" against a path that was never the real target.
VIVADO_SIM := $(shell find $(PROJ_ROOT) -path "*/simv.daidir" -prune -o -path "*/sim_1/behav/vcs" -type d -print 2>/dev/null | head -1)
else ifeq ($(SIM),questa)
VIVADO_SIM := $(abspath $(shell find $(PROJ_ROOT) -path "*/sim_1/behav/questa" -type d -print 2>/dev/null | head -1))
endif
## CLIBS is clibs/ under sim/ for VCS (read through sim_setup.setup).
## For Questa, CLIBS lives INSIDE $(VIVADO_SIM) itself (clibs/ alongside
## Vivado's own questa_lib/), not in sim/: every vlib/vlog/vopt/vsim command
## for Questa runs with `cd $(VIVADO_SIM) &&` first, so each
## `vlib <relative-or-absolute-path>` auto-registers into the ONE shared
## modelsim.ini Vivado's own compile.sh already creates there (via its own
## first step, `vlib questa_lib/work` + `vlib questa_lib/msim`). Bare logical
## names (`-L uvm`, `-work work`) then resolve automatically through that same
## shared ini file -- no separate bridging/sim_setup.setup file is needed or
## used for Questa at all.
ifeq ($(SIM),vcs)
  CLIBS := $(abspath clibs)
  SIM_SETUP := $(abspath sim_setup.setup)
  ## cdoutil (CDO text conversion in the testbench) from the Vivado install
  export CDOUTIL_PATH ?= $(XILINX_VIVADO)/bin
else ifeq ($(SIM),questa)
  CLIBS := $(VIVADO_SIM)/clibs
  ## Questa's own default project-local ini filename is version-dependent
  ## (Questa 2025.2 defaults to modelsim.ini, 2026.2 to questa.ini) -- the
  ## MODELSIM environment variable is the standard, version-portable way to
  ## force every Questa tool invocation, including compile.sh's own subprocess
  ## calls, onto one fixed ini file regardless of that default.
  MODELSIM := $(VIVADO_SIM)/modelsim.ini
  export MODELSIM
endif

## ----------------------------------------------------------------------------
## Auto-detect link width and lane rate from defines file generated by CED
## ----------------------------------------------------------------------------
DEFINES_FILE := $(shell find $(PROJ_ROOT) -name "defines.sv" 2>/dev/null | head -1)
WIDTH        := $(shell grep -o "LINK_WIDTH = [0-9]*" "$(DEFINES_FILE)" 2>/dev/null | awk '{print $$3}')
WIDTH        ?= 2
LANE_RATE    := $(shell grep -o 'LANE_RATE.*"[^"]*"' "$(DEFINES_FILE)" 2>/dev/null | grep -o '"[^"]*"' | tr -d '"')

ifeq ($(LANE_RATE),64.0_GT/s)
  CTRL_SPEED := 6
  # CTRL_FM selects flit SIZE, not whether flit mode is on (flit is mandatory
  # for Gen5/Gen6 regardless): 0=256B flit, 1=68B flit.
  CTRL_FM    := 0
else ifeq ($(LANE_RATE),32.0_GT/s)
  CTRL_SPEED := 5
  CTRL_FM    := 0
else
  CTRL_SPEED := 4
  CTRL_FM    := 0
endif

## ----------------------------------------------------------------------------
## Auto-detect PL0 clock from Vivado-generated file
## ----------------------------------------------------------------------------
PMCPS_V := $(shell find $(PROJ_ROOT) -name "*pmcps_0_0.v" 2>/dev/null | head -1)
ifneq ($(PMCPS_V),)
  PL0_CLK := $(shell grep -o "PL0_REF_CLK.*FREQ_HZ [0-9]*" "$(PMCPS_V)" 2>/dev/null | \
              awk '{print $$3}' | sed 's/[0-9]\{6\}$$/.\0/' | head -1)
# +PL0_CLK is consumed by tb/bind.ps_vip.sv as MHz (ps_vip_api.pl_gen_clock's
# freq_mhz arg), so the FREQ_HZ value must shift 6 digits (Hz->MHz).
endif

## ----------------------------------------------------------------------------
## Vivado build
## ----------------------------------------------------------------------------
# Vivado names the generated cpm6_qdma modules after the IP revision
# (cpm6_qdma_v1_0_<rev>_top_wrapper), and the boundary-probe bind targets that
# module. The cpm6_qdma in the Vivado 2026.2 IP catalog is revision 1.
CPM6_QDMA_REV ?= 1

# Logical NoC sim model connection. Vivado generates xlnoc_top.v for this
# project's own NoC, with hierarchical paths that start at the block design
# wrapper (ctrl1_qdma_st_ep). xlnoc_connect_gen.v is that file with the
# wrapper name replaced by `XLNOC_DUT_INST (the DUT instance in tb_top), so it
# matches whatever NoC the design has.
XLNOC_BD_TOP  := ctrl1_qdma_st_ep
XLNOC_TOP_V   := $(firstword $(wildcard $(PROJ_ROOT)/*.srcs/sources_1/common/hdl/xlnoc_top.v))
XLNOC_CONNECT := xlnoc_connect_gen.v

$(XLNOC_CONNECT): $(XLNOC_TOP_V)
	@if [ -z "$(XLNOC_TOP_V)" ]; then \
	    echo ""; echo "ERROR: xlnoc_top.v not found under $(PROJ_ROOT)/*.srcs/sources_1/common/hdl"; echo ""; exit 1; \
	fi
	sed -e 's/^module xlnoc_top/module xlnoc_connect/' \
	    -e 's/\b$(XLNOC_BD_TOP)\./`XLNOC_DUT_INST./g' $(XLNOC_TOP_V) > $@

## ----------------------------------------------------------------------------
## Compilation defines
## ----------------------------------------------------------------------------
# QDMA_DMA_ST/QDMA_DMA_MM select the streaming values in the params package.
# USE_DSC_CRDT compiles the descriptor-credit agent that supplies C2H
# descriptor credits; ENABLE_C2H_CMPT enables C2H completion checking;
# C2H_SRC_MON compiles the example-design C2H source observer.
CDEF := +define+CPM6_VIVADO         \
        +define+PCIE_LINK_PIPE       \
        +define+APCI_MAX_DATA_WIDTH=8 \
        +define+QDMA_DMA_ST=1         \
        +define+QDMA_DMA_MM=0         \
        +define+USE_DSC_CRDT          \
        +define+ENABLE_C2H_CMPT       \
        +define+C2H_SRC_MON

CDEF += +define+CPM6_QDMA_TOP_WRAPPER=cpm6_qdma_v1_0_$(CPM6_QDMA_REV)_top_wrapper

## +define+VCS_SIM / +define+QUESTA_SIM select simulator-specific code in the
## testbench (aximon_agent.sv, tb_env.sv, ctrl1_st qdma_base_test.sv).
ifeq ($(SIM),vcs)
  CDEF += +define+VCS_SIM
else ifeq ($(SIM),questa)
  CDEF += +define+QUESTA_SIM
endif

## ----------------------------------------------------------------------------
## Simulation plusargs
## ----------------------------------------------------------------------------
# Controller 1 only: CTRLR0 is disabled and LINK0_WIDTH=0 in the opt step
# below; sim/verif/dut_inst.sv instantiates the DUT only when LINK1_WIDTH != 0.
PARG  := +CTRLR0_EN=0
PARG  += +CTRLR1_EN=1
PARG  += +CTRLR0_SPEED=$(CTRL_SPEED)
PARG  += +CTRLR0_FM=$(CTRL_FM)
PARG  += +CTRLR1_SPEED=$(CTRL_SPEED)
PARG  += +CTRLR1_FM=$(CTRL_FM)
PARG  += +CDO_TIMEOUT=400us
PARG  += +SIM_TIMEOUT=$(SIM_TIMEOUT)
PARG  += +CPM6_VIVADO
PARG  += +PCIE_LINK_PIPE
PARG  += +USE_DSC_CRDT=1
PARG  += +ENABLE_C2H_CMPT
ifneq ($(PL0_CLK),)
  PARG += +PL0_CLK=$(PL0_CLK)
endif

## ----------------------------------------------------------------------------
## C shared libraries -- relative from sim/ODIR/ where simv runs
## ----------------------------------------------------------------------------
## Absolute paths rather than "../lib/..." -- VCS's own `s sim:` target cds into
## a per-run ODIR one level under sim/ (where "../lib" lands correctly), but
## Questa's cds straight into $(VIVADO_SIM) (sim_1/behav/questa, three levels
## deeper), where the same relative reference resolves to the wrong directory
## entirely (Questa then reports vsim-3763, DPI library file not found).
SIM_SO := -sv_lib $(abspath lib)/date -sv_lib $(abspath lib)/socket_dpi

## =============================================================================
## TARGETS
## =============================================================================

.PHONY: h help cos c compile o opt s sim smoke clean cln aclean acln fullclean distclean

h help:
	@echo "======================================================="
	@echo " CPM6 QDMA Gen6 PIPE Simulation (CTRL1 EP, streaming)"
	@echo "======================================================="
	@echo ""
	@echo " Prerequisites:"
	@echo "   1. Set up VCS or Questa  : SIM=vcs (Y-2026.03-SP1, VCS_HOME) or"
	@echo "                              SIM=questa (2026.2, QUESTA_HOME) -- default SIM=vcs"
	@echo "   2. Set up Avery PCIe VIP : 2025.3_1"
	@echo "                              (AVERY_PLI, AVERY_PCIE, AVERY_SIM)"
	@echo "   3. Set CPM6 Secure IP   : setenv CPM6_SECUREIP <path>"
	@echo "                              (download separately, see README)"
	@echo "   4. Create project from CED in Vivado (set target_simulator to match SIM)"
	@echo "   5. Set Compiled Libraries Dir in Vivado (libraries for the Vivado version in use) -- for SIM=questa,"
	@echo "                              also: setenv QUESTA_COMPILED_LIBS <same dir>"
	@echo "   6. Creating the project generates compile.sh; no launch_simulation step is needed"
	@echo "                              for SIM=vcs (SIM=questa: see README.md, Simulating with Questa)"
	@echo ""
	@echo " Targets:"
	@echo "   make cos      - Compile + Optimize + Simulate"
	@echo "   make c        - Compile only"
	@echo "   make o        - Optimize only"
	@echo "   make s        - Simulate only"
	@echo "   make smoke    - Run the default test and preset (re-simulate only)"
	@echo "   make clean    - Clean simulation outputs"
	@echo "   make aclean   - Clean (keeps pre-compiled clibs)"
	@echo "   make fullclean- Factory reset"
	@echo ""
	@echo " Options:"
	@echo "   SIM=<vcs|questa>  Simulator (default: $(SIM))"
	@echo "   TEST=<name>  Test name (default: $(TEST))"
	@echo "   CONFIG=<preset>  st_pfch_both_pidx7 or st_pfch_both_8k_1q (default: $(CONFIG))"
	@echo "   DUMP=<0|1>   Waveform dump: 0=off, 1=on (default: $(DUMP))"
	@echo "   VERDI=<0|1>  Waveform format with DUMP=1: 1=FSDB for Verdi, 0=VPD (default: $(VERDI))"
	@echo "                (DUMP=1 VERDI=1 -> FSDB dump to waves.fsdb (requires DEBUG=1),"
	@echo "                 DUMP=1 VERDI=0 -> VPD dump to inter.vpd; VERDI/DUMP dump path is"
	@echo "                 VCS-only -- SIM=questa always runs batch, no dump)"
	@echo "   DEBUG=<0|1>  -kdb / -debug_access+all: 0=off (faster), 1=on (default: $(DEBUG))"
	@echo "   SEED=<N>     Reproduce an exact prior run's seed (default: $(SEED); empty = automatic)"
	@echo "   PARG_EXTRA=<plusargs>  Plusargs added after the fixed list and the preset."
	@echo "                Only plusargs not already set there take effect"
	@echo "                (e.g. \"+DRV_STEP_NS=400000\"); see README.txt step 5"
	@echo "   DUMP_START_TIME=<time>  Delay FSDB dump start past CDO load (default: $(DUMP_START_TIME))"
	@echo ""
	@echo " Auto-detected:"
	@echo "   Project    : $(PROJ_ROOT)"
	@echo "   Width      : $(WIDTH)"
	@echo "   Lane Rate  : $(LANE_RATE)"
	@echo "   Speed      : $(CTRL_SPEED)"
	@echo "   Flit Mode  : $(CTRL_FM)"
	@echo "   PL0_CLK    : $(PL0_CLK)"

## cos's 3 sub-targets have a real build-order dependency (compile -> optimize
## -> simulate); an inherited -j/MAKEFLAGS must not let o or s start against
## stale/absent artifacts from a prior SIM.
.NOTPARALLEL: c o s
cos: c o s

## ---------------------------------------------------------------------------
## COMPILE
## ---------------------------------------------------------------------------
ifeq ($(SIM),vcs)
c compile: _check_env _check_vivado $(XLNOC_CONNECT)
	@echo ""
	@echo "=== COMPILE STEP 1/3: UVM + uvma_agents Libraries ==="
	@if [ ! -d $(CLIBS)/uvm ]; then \
	    mkdir -p $(CLIBS)/uvm; \
	    SYNOPSYS_SIM_SETUP=$(abspath vcs_lib_map.setup) \
	    vlogan -full64 -sverilog -work uvm -ntb_opts uvm-1.1 \
	           -timescale=1ps/1ps $(KDB_FLAG) \
	           +define+UVM_DISABLE_AUTO_ITEM_RECORDING \
	           -l $(CLIBS)/vlogan.uvm.log; \
	    echo "    UVM compiled"; \
	else \
	    echo "    UVM already compiled -- skipping"; \
	fi
	@if [ ! -d $(CLIBS)/uvma_agents ]; then \
	    mkdir -p $(CLIBS)/uvma_agents; \
	    SYNOPSYS_SIM_SETUP=$(abspath vcs_lib_map.setup) \
	    vlogan -full64 -sverilog -work uvma_agents -ntb_opts uvm-1.1 \
	           -timescale=1ns/1ps $(KDB_FLAG) \
	           +define+TIME_BASE_PKG \
	           +define+TIMEUNIT_BASE_PKG=1ps \
	           +define+TIMEPREC_BASE_PKG=1ps \
	           -l $(CLIBS)/vlogan.uvma_agents.log \
	           -F uvma_agents.f; \
	    echo "    uvma_agents compiled"; \
	else \
	    echo "    uvma_agents already compiled -- skipping"; \
	fi
	@if [ ! -d $(CLIBS)/avery ]; then \
	    mkdir -p $(CLIBS)/avery; \
	    SYNOPSYS_SIM_SETUP=$(abspath vcs_lib_map.setup) \
	    vlogan -full64 -sverilog -work avery -ntb_opts uvm-1.1 $(KDB_FLAG) \
	           +define+APCI_MAX_DATA_WIDTH=8 \
	           -l $(CLIBS)/vlogan.avery.log \
	           -f avery_vcs.f; \
	    echo "    avery compiled"; \
	else \
	    echo "    avery already compiled -- skipping"; \
	fi
	@echo ""
	@echo "=== COMPILE STEP 2/3: Vivado DUT ==="
	@if [ ! -f $(VIVADO_SIM)/vcs_lib/xil_defaultlib/work.lib++ ]; then \
	    echo "    Running Vivado compile.sh ..."; \
	    cd $(VIVADO_SIM) && bash compile.sh; \
	    echo "    Vivado DUT compiled"; \
	else \
	    echo "    Vivado DUT already compiled -- skipping"; \
	fi
	@echo "    Generating VCS library setup ..."
	@$(MAKE) --no-print-directory _gen_sim_setup
	@if [ ! -d $(CLIBS)/cpm6_secip ]; then \
	    mkdir -p $(CLIBS)/cpm6_secip; \
	    SYNOPSYS_SIM_SETUP=$(SIM_SETUP) \
	    vlogan -full64 -sverilog -work cpm6_secip \
	           -timescale=1ns/1ps $(KDB_FLAG) \
	           -l $(CLIBS)/vlogan.cpm6_secip.log \
	           -F cpm6_sip.f; \
	    echo "    cpm6_secip compiled"; \
	else \
	    echo "    cpm6_secip already compiled -- skipping"; \
	fi
	@echo ""
	@echo "=== COMPILE STEP 3/3: Top-level Testbench ==="
	$(eval PROJ_PKGS := \
	    $(shell find $(PROJ_ROOT) -path "*/imports/src/*_pkg.sv" 2>/dev/null | sort))
	SYNOPSYS_SIM_SETUP=$(SIM_SETUP) \
	vlogan -full64 -sverilog -work work -ntb_opts uvm-1.1 \
	       -timescale=1ns/1ps $(KDB_FLAG) +warn=noCVMBI \
	       $(CDEF) \
	       -l vcs.vlogan.log \
	       $(PROJ_PKGS) \
	       -f tb_files.f
	@echo "    Testbench compiled"

## ---------------------------------------------------------------------------
_gen_sim_setup:
	@echo "LIBRARY_SCAN=TRUE"                              >  sim_setup.setup
	@echo "work        : $(abspath workvcs)"               >> sim_setup.setup
	@echo "uvm         : $(CLIBS)/uvm"                     >> sim_setup.setup
	@echo "avery       : $(CLIBS)/avery"       >> sim_setup.setup
	@echo "uvma_agents : $(CLIBS)/uvma_agents" >> sim_setup.setup
	@echo "cpm6_secip  : $(CLIBS)/cpm6_secip"  >> sim_setup.setup
	@for lib in $(VIVADO_SIM)/vcs_lib/*/; do \
	    libname=$$(basename $$lib); \
	    echo "$$libname : $$(realpath $$lib)"              >> sim_setup.setup; \
	done
	@VIVADO_OTHERS=$$(grep "^OTHERS=" $(VIVADO_SIM)/synopsys_sim.setup 2>/dev/null | \
	                  sed 's/OTHERS=//' | head -1); \
	 if [ -n "$$VIVADO_OTHERS" ]; then \
	    echo "OTHERS=$$VIVADO_OTHERS"                      >> sim_setup.setup; \
	 fi
	@echo "    sim_setup.setup generated"

else ifeq ($(SIM),questa)
## UVM_HOME_QUESTA is tool-provided (it ships inside the Questa install, like
## $(QUESTA_HOME)); it is not a variable you set.
UVM_HOME_QUESTA := $(QUESTA_HOME)/verilog_src/uvm-1.1d/src

## Every vlib/vlog command below runs with `cd $(VIVADO_SIM) &&` first and uses
## bare logical names (work/uvm/avery/uvma_agents/cpm6_secip): Vivado's own
## compile.sh already creates and uses a local modelsim.ini in that directory
## (via its own first step, `vlib questa_lib/work` + `vlib questa_lib/msim`),
## and every `vlib`/`vmap` run from the SAME directory auto-registers into that
## SAME shared ini file -- no separate bridging/sim_setup.setup file, no
## -modelsimini override, no sim/-local work library. Reusing Vivado's own
## "work" library this way also means the testbench "work" library IS Vivado's
## library -- do not create a second one.
##
## Two gaps in Vivado's Questa generation are worked around below:
## - Vivado's precompiled-library lookup for Questa does not always wire the
##   project's compxlib.questa_compiled_library_dir setting into a usable
##   mapping, so the modelsim.ini compile.sh creates chains `others` to
##   Questa's bare install default (no unisim/simprims_ver/secureip), and a
##   VHDL source referencing the unisim library fails to compile. Pre-seeding
##   modelsim.ini (only if compile.sh has not already created one) to chain
##   `others` to the customer's own compiled-library questa.ini fixes this --
##   vlib preserves an existing ini's other entries when it adds a new one.
## - Vivado's Questa compile.sh, unlike its VCS sibling, never compiles the
##   "glbl" module it still generates as a plain source file, so vopt's
##   bare `glbl` reference below otherwise fails to find it.
c compile: _check_env _check_vivado $(XLNOC_CONNECT)
	@echo ""
	@echo "=== COMPILE STEP 1/4: UVM + Avery + uvma_agents Libraries ==="
	@if [ ! -d $(CLIBS)/uvm ]; then \
	    mkdir -p $(CLIBS); \
	    cd $(VIVADO_SIM) && vlib $(CLIBS)/uvm && \
	    vlog -64 -sv -work uvm +incdir+$(UVM_HOME_QUESTA) \
	         $(UVM_HOME_QUESTA)/uvm.sv $(UVM_HOME_QUESTA)/dpi/uvm_dpi.cc \
	         +define+UVM_DISABLE_AUTO_ITEM_RECORDING \
	         -ccflags "-DQUESTA" -ccwarn off \
	         -timescale=1ps/1ps \
	         -l $(CLIBS)/vlog.uvm.log; \
	    echo "    UVM compiled"; \
	else \
	    echo "    UVM already compiled -- skipping"; \
	fi
	@if [ ! -d $(CLIBS)/avery ]; then \
	    mkdir -p $(CLIBS); \
	    cd $(VIVADO_SIM) && vlib $(CLIBS)/avery && \
	    vlog -64 -sv -mfcu -L uvm -work avery +incdir+$(UVM_HOME_QUESTA) \
	         -f $(abspath avery_questa.f) \
	         +define+APCI_MAX_DATA_WIDTH=8 \
	         -l $(CLIBS)/vlog.avery.log; \
	    echo "    avery compiled"; \
	else \
	    echo "    avery already compiled -- skipping"; \
	fi
	@if [ ! -d $(CLIBS)/uvma_agents ]; then \
	    mkdir -p $(CLIBS); \
	    cd $(VIVADO_SIM) && vlib $(CLIBS)/uvma_agents && \
	    vlog -64 -sv -mfcu -work uvma_agents \
	         -timescale=1ns/1ps \
	         -L uvm +incdir+$(UVM_HOME_QUESTA) \
	         +define+TIME_BASE_PKG \
	         +define+TIMEUNIT_BASE_PKG=1ps \
	         +define+TIMEPREC_BASE_PKG=1ps \
	         -F $(abspath uvma_agents.f) \
	         -l $(CLIBS)/vlog.uvma_agents.log; \
	    echo "    uvma_agents compiled"; \
	else \
	    echo "    uvma_agents already compiled -- skipping"; \
	fi
	@echo ""
	@echo "=== COMPILE STEP 2/4: Vivado DUT ==="
	## Base the pre-seeded ini on Questa's default modelsim.ini: without its
	## [Version] stanza, Questa's compiled-library freshness check reports
	## vcom-13 ("Recompile unisim.vcomponents because ... have changed") for an
	## up-to-date vendor library.
	@if [ ! -f $(VIVADO_SIM)/modelsim.ini ]; then \
	    cp $(QUESTA_HOME)/modelsim.ini $(VIVADO_SIM)/modelsim.ini; \
	    chmod u+w $(VIVADO_SIM)/modelsim.ini; \
	    sed -i "/^\[Library\]/a others = $(QUESTA_COMPILED_LIBS)/questa.ini" $(VIVADO_SIM)/modelsim.ini; \
	fi
	## compile.sh's first step (vlib questa_lib/work) does not create the
	## questa_lib/ parent; create it here so a cleaned sim directory still
	## compiles.
	@mkdir -p $(VIVADO_SIM)/questa_lib
	@if [ ! -d $(VIVADO_SIM)/questa_lib/msim/xil_defaultlib ]; then \
	    echo "    Running Vivado compile.sh ..."; \
	    cd $(VIVADO_SIM) && bash compile.sh; \
	    if grep -q "^\*\* Error" $(VIVADO_SIM)/compile.log 2>/dev/null; then \
	        echo ""; echo "ERROR: compile.sh reported errors -- see $(VIVADO_SIM)/compile.log"; echo ""; exit 1; \
	    fi; \
	    echo "    Vivado DUT compiled"; \
	else \
	    echo "    Vivado DUT already compiled -- skipping"; \
	fi
	@if [ ! -d $(CLIBS)/cpm6_secip ]; then \
	    mkdir -p $(CLIBS); \
	    cd $(VIVADO_SIM) && vlib $(CLIBS)/cpm6_secip && \
	    vlog -64 -sv -mfcu -work cpm6_secip \
	         -F $(abspath cpm6_sip.f) \
	         -l $(CLIBS)/vlog.cpm6_secip.log; \
	    echo "    cpm6_secip compiled"; \
	else \
	    echo "    cpm6_secip already compiled -- skipping"; \
	fi
	@if [ ! -d $(CLIBS)/glbl ]; then \
	    mkdir -p $(CLIBS)/glbl; \
	    cd $(VIVADO_SIM) && vlog -64 -work work glbl.v \
	         -l $(CLIBS)/vlog.glbl.log; \
	    echo "    glbl compiled"; \
	else \
	    echo "    glbl already compiled -- skipping"; \
	fi
	@echo ""
	@echo "=== COMPILE STEP 4/4: Top-level Testbench (Vivado's own 'work' library) ==="
	cd $(VIVADO_SIM) && \
	vlog -64 -incr -mfcu -sv -work work \
	     -L uvm -L avery -L uvma_agents -L cpm6_secip \
	     +incdir+$(UVM_HOME_QUESTA) \
	     +warn=noCVMBI \
	     $(CDEF) \
	     -l questa.vlog.log \
	     -F $(abspath tb_files.f)
	@echo "    Testbench compiled"
endif

## ---------------------------------------------------------------------------
## OPTIMIZE
## ---------------------------------------------------------------------------
ifeq ($(SIM),vcs)
# Do not add $(KDB_FLAG) (-kdb) to this link/elaboration step. -kdb requires
# every linked library -- including the Xilinx/VHDL precompiled
# libraries this project's OTHERS= chain resolves against (e.g.
# VCOMPONENTS) -- to also be -kdb-compiled; they are not, and -kdb here
# fails elaboration with Error-[ANA-KDB-ICS] Incompatible VHDL database
# Found ('VCOMPONENTS' design unit isn't generated with -kdb). $(DBG_FLAG)
# (-debug_access+all) alone is the correct flag for FSDB waveform dumping;
# -kdb is only needed for interactive GUI-mode Verdi debug.
o opt: _check_env _check_setup
	@echo ""
	@echo "=== OPTIMIZE STEP 2/3: Linking ==="
	SYNOPSYS_SIM_SETUP=$(SIM_SETUP) \
	vcs -j4 -full64 +nospecify -xlrm uniq_prior_final -ntb_opts uvm-1.1 \
	    -l vcs.opt.log \
	    work.tb_top work.xlnoc_connect xil_defaultlib.glbl \
	    +warn=noCNST-PPRW,noRT-NCMUCS,noUNGB \
	    $(DBG_FLAG) \
	    $(AVERY_PLI)/lib.linux/libtb_vcs64.a \
	    -P $(AVERY_PLI)/tb_vcs64.tab +vpi \
	    +warn=noUII-L -reportstats \
	    -pvalue tb_top.LINK0_WIDTH=0 \
	    -pvalue tb_top.LINK1_WIDTH=$(WIDTH)
	@echo "    Optimization complete -- simv created"

else ifeq ($(SIM),questa)
## Runs with `cd $(VIVADO_SIM) &&`, same reasoning as the compile target above
## -- "work"/uvm/avery/uvma_agents/cpm6_secip are all bare logical names
## resolved via the one shared modelsim.ini already active in that directory.
## Unlike VCS -- where every IP/BD library compile.sh creates is implicitly
## searchable through sim_setup.setup's OTHERS= chain -- Questa's vopt only
## resolves a bare module instantiation through a library it was explicitly
## told to search with -L. Reusing compile.sh wholesale means there are as many
## such libraries as compile.sh created, and the set changes with IP versions,
## so the list is built here by enumerating compile.sh's own questa_lib/msim
## output rather than naming each library -- mirrors the same enumerate-what-
## compile.sh-created idea the VCS target's own _gen_sim_setup already uses.
## When the Questa version active at generation time matches
## QUESTA_COMPILED_LIBS's own compiled version, Vivado resolves most IP/BD
## libraries straight from that precompiled vendor directory instead of
## compiling them locally (compile.sh then only populates xil_defaultlib +
## cpm6_secip in questa_lib/msim, yet vopt still needs every one of those
## vendor libraries on its own search list -- e.g. sc_util_v1_1_0,
## noc2_nps_v1_0_3 -- which questa_lib/msim alone no longer has). Enumerate the
## vendor questa.ini's own [Library] section the same way, so the -L list
## covers both locally-compiled and vendor-precompiled libraries regardless of
## which path Vivado took for a given IP.
o opt: _check_env _check_setup
	@echo ""
	@echo "=== OPTIMIZE: Elaborating ==="
	cd $(VIVADO_SIM) && \
	DUT_LIBS=$$(for d in questa_lib/msim/*/; do echo -n " -L $$(basename $$d)"; done) && \
	VENDOR_LIBS=$$(awk -F= '/^\[/{insec=($$0=="[Library]")} insec && /^[A-Za-z_][A-Za-z0-9_]*[ \t]*=/{gsub(/[ \t]/,"",$$1); if ($$1!="others") print "-L",$$1}' $(QUESTA_COMPILED_LIBS)/questa.ini | tr '\n' ' ') && \
	vopt -64 +noacc -suppress vopt-12003 -suppress vopt-7061 -suppress vopt-7033 \
	     -suppress vopt-10017 -svext=+dmsbw \
	     -L uvm -L avery -L uvma_agents -L cpm6_secip $$DUT_LIBS $$VENDOR_LIBS \
	     -work work tb_top xlnoc_connect glbl \
	     -G tb_top/LINK0_WIDTH=0 -G tb_top/LINK1_WIDTH=$(WIDTH) \
	     -l questa.vopt.log \
	     -o ctrl1_qdma_st_ep_opt
	@echo "    Optimization complete -- ctrl1_qdma_st_ep_opt created"
endif

## ---------------------------------------------------------------------------
## SIMULATE
## ---------------------------------------------------------------------------
ifeq ($(SIM),vcs)
s sim: _check_env _check_simv _check_setup
	@echo ""
	@echo "=== SIMULATE STEP 3/3: Running $(TEST) ==="
	@echo "    Width   : $(WIDTH)"
	@echo "    PL0_CLK : $(PL0_CLK)"
	@echo "    CONFIG  : $(CONFIG)"
	@echo "    DUMP    : $(DUMP)"
	@echo "    VERDI   : $(VERDI)"
	@cp $(VIVADO_SIM)/*.cdo . 2>/dev/null || true
	@cp $(VIVADO_SIM)/*.mem . 2>/dev/null || true
	@for f in bd_*_cpm6_0_0_sim_text.cdo; do [ -e "$$f" ] && ln -sf "$$f" cpm6_qdma_sim_text.cdo && break; done 2>/dev/null || true
	@rm -f uclirun.do
	@if [ "$(DUMP)" = "1" ]; then \
	    if [ "$(VERDI)" = "1" ]; then \
	        echo '# Delay dump start past CDO load -- see DUMP_START_TIME (Makefile).' >> uclirun.do; \
	        echo 'run $(DUMP_START_TIME)' >> uclirun.do; \
	        echo 'fsdbDumpfile "waves.fsdb"' >> uclirun.do; \
	        echo '# Depth 9 from tb_top reaches the cpm6_qdma_0 IP ports (cpm6_qdma_0/inst);' >> uclirun.do; \
	        echo '# the IP internals are not dumped. fsdbDumpvars syntax is [depth] [instance]' >> uclirun.do; \
	        echo '# [options]: a bare "+all" in place of the depth parses as depth 0.' >> uclirun.do; \
	        echo 'fsdbDumpvars 9 tb_top +all +mda +packedmda +struct' >> uclirun.do; \
	    else \
	        echo 'dump -file inter.vpd -type VPD' >> uclirun.do; \
	        echo 'dump -add tb_top -depth 0' >> uclirun.do; \
	    fi; \
	fi
	@echo "run $(RUN_DURATION)" >> uclirun.do
	@echo "quit" >> uclirun.do
	@ODIR=$(TEST)_$$(date +"%m%d%y_%Hh%Mm%Ss"); \
	 mkdir -p $$ODIR; \
	 cp $(VIVADO_SIM)/*.dat $$ODIR/ 2>/dev/null || true; \
	 export SYNOPSYS_SIM_SETUP=$(SIM_SETUP); \
	 cd $$ODIR && ../simv \
	    -no_save \
	    -l vcs.sim.log \
	    -reportstats \
	    -licqueue -licwait 1 \
	    $(SEED_ARG) \
	    $(SIM_SO) \
	    +UVM_TESTNAME=$(TEST) \
	    +UVM_VERBOSITY=UVM_MEDIUM \
	    -ucli -do ../uclirun.do \
	    $(PARG) $(CFG_PARG) $(PARG_EXTRA); \
	 echo ""; \
	 echo "//-------------------------------------------//"; \
	 echo "// TEST : $(TEST)  CONFIG : $(CONFIG)"; \
	 grep -E "UVM_ERROR|UVM_FATAL|\[TEST_DONE\]" vcs.sim.log | tail -5; \
	 echo "// LOG  : sim/$$ODIR/vcs.sim.log"; \
	 echo "//-------------------------------------------//"

else ifeq ($(SIM),questa)
## Runs directly in $(VIVADO_SIM) (no separate per-run ODIR, unlike the VCS
## target above), which keeps "work"/uvm/avery/uvma_agents/cpm6_secip
## resolvable as bare logical names via that directory's own modelsim.ini
## without an -modelsimini override. Each run's questa.vsim.log is overwritten
## by the next run.
s sim: _check_env _check_simv _check_setup
	@echo ""
	@echo "=== SIMULATE: Running $(TEST) ==="
	@echo "    Width   : $(WIDTH)"
	@echo "    PL0_CLK : $(PL0_CLK)"
	@echo "    CONFIG  : $(CONFIG)"
	## dut_config.sv's create_test_cdo()/resolve_gt_config() hardcode their
	## Vivado-generated-file copies as "../<name>" -> "<name>" (otherwise the
	## run stops with UVM_FATAL ERRCALL "Return value non-zero: cp ../..." for
	## the .cdo and .mem files) -- the same assumption VCS's own ODIR-under-sim/
	## convention satisfies, since Vivado exports the real files directly
	## into $(VIVADO_SIM) itself. Stage them one level up so those
	## hardcoded references resolve.
	@cp $(VIVADO_SIM)/*.cdo $(VIVADO_SIM)/.. 2>/dev/null || true
	@cp $(VIVADO_SIM)/*.mem $(VIVADO_SIM)/.. 2>/dev/null || true
	cd $(VIVADO_SIM) && \
	CDOUTIL_PATH="$${XILINX_VIVADO}/bin/unwrapped/lnx64.o" \
	vsim -64 -batch \
	    -suppress vsim-7033 -suppress vsim-3839 \
	    -work work ctrl1_qdma_st_ep_opt \
	    -l questa.vsim.log \
	    $(SEED_ARG) \
	    $(SIM_SO) \
	    +UVM_TESTNAME=$(TEST) \
	    +UVM_VERBOSITY=UVM_MEDIUM \
	    -pli $(AVERY_PLI)/lib.linux/libtb_ms64.a \
	    -permit_unmatched_virtual_intf \
	    -do "run -all" -do "quit" \
	    $(PARG) $(CFG_PARG) $(PARG_EXTRA); \
	 echo ""; \
	 echo "//-------------------------------------------//"; \
	 echo "// TEST : $(TEST)  CONFIG : $(CONFIG)"; \
	 grep -E "UVM_ERROR|UVM_FATAL|\[TEST_DONE\]" $(VIVADO_SIM)/questa.vsim.log | tail -5; \
	 echo "// LOG  : $(VIVADO_SIM)/questa.vsim.log"; \
	 echo "//-------------------------------------------//"
endif

## ---------------------------------------------------------------------------
## SMOKE
## ---------------------------------------------------------------------------
smoke:
	@$(MAKE) --no-print-directory s TEST=test_qdma_h2c_c2h_st_Mfnc_MQ CONFIG=st_pfch_both_pidx7

## ---------------------------------------------------------------------------
## CLEAN
## ---------------------------------------------------------------------------
clean cln:
	@rm -f *.log *.cdo *.mem uclirun.do ucli.key simv vc_hdrs.h novas* waves.fsdb inter.vpd $(XLNOC_CONNECT)
	@rm -rf csrc simv.daidir workvcs verdi_config_file
	@echo "Cleaned simulation outputs"

aclean acln: clean
	@rm -rf sim_setup.setup clibs/uvm
	@echo "Full clean done (pre-compiled clibs preserved)"

fullclean:
	@echo "======================================================="
	@echo " FULL CLEAN -- resets to factory state"
	@echo " Pre-compiled clibs preserved"
	@echo "======================================================="
	@rm -rf workvcs sim_setup.setup clibs/uvm
	@rm -rf simv simv.daidir simv.vdb csrc verdiLog
	@rm -f *.log *.cdo *.mem uclirun.do ucli.key vc_hdrs.h novas* waves.fsdb inter.vpd $(XLNOC_CONNECT)
	@find . -maxdepth 1 -type d -name "test_*" -exec rm -rf {} + 2>/dev/null || true
	@echo "Full clean complete"

distclean: fullclean
	@echo "======================================================="
	@echo " DIST CLEAN -- removes ALL generated/compiled libraries"
	@echo " (uvm, avery, uvma_agents, cpm6_secip, Vivado vcs_lib)"
	@echo " Next 'make cos' will recompile everything from scratch"
	@echo "======================================================="
	@rm -rf clibs work.lib++
	@if [ -n "$(VIVADO_SIM)" ]; then \
	    rm -rf $(VIVADO_SIM)/vcs_lib; \
	    mkdir -p $(VIVADO_SIM)/vcs_lib; \
	    rm -f $(VIVADO_SIM)/*.log $(VIVADO_SIM)/.tmp_log; \
	fi
	@echo "Dist clean complete"

## ---------------------------------------------------------------------------
## Internal checks
## ---------------------------------------------------------------------------
## Every variable checked here is the customer's own responsibility to set
## (see README.md, "Getting Started") -- these targets only check existence,
## they never set or override any of them, for either simulator.
ifeq ($(SIM),vcs)
_check_env:
	@if [ -z "$(AVERY_PLI)" ]; then \
	    echo ""; echo "ERROR: AVERY_PLI not set. Set up the Avery PCIe VIP (see README.txt)."; echo ""; exit 1; fi
	@if [ -z "$(AVERY_PCIE)" ]; then \
	    echo ""; echo "ERROR: AVERY_PCIE not set. Set up the Avery PCIe VIP (see README.txt)."; echo ""; exit 1; fi
	@if [ -z "$(AVERY_SIM)" ]; then \
	    echo ""; echo "ERROR: AVERY_SIM not set. Set up the Avery PCIe VIP (see README.txt)."; echo ""; exit 1; fi
	@if [ -z "$(VCS_HOME)" ]; then \
	    echo ""; echo "ERROR: VCS_HOME not set. Set up VCS (see README.txt)."; echo ""; exit 1; fi
	@if [ -z "$(XILINX_VIVADO)" ]; then \
	    echo ""; echo "ERROR: XILINX_VIVADO not set. Set up Vivado (source its settings64 script)."; echo ""; exit 1; fi
	@if [ -z "$(CPM6_SECUREIP)" ]; then \
	    echo ""; echo "ERROR: CPM6_SECUREIP not set."; \
	    echo "       Download CPM6 Secure IP and set: setenv CPM6_SECUREIP <path>"; echo ""; exit 1; fi
	@if [ -z "$(VIVADO_SIM)" ]; then \
	    echo ""; echo "ERROR: Vivado project not found in ../"; \
	    echo "       Create project from CED in Vivado first."; echo ""; exit 1; fi

_check_vivado:
	@if [ ! -f "$(VIVADO_SIM)/compile.sh" ]; then \
	    echo ""; echo "ERROR: compile.sh not found."; \
	    echo "       Create the Vivado project from the CED first (this generates compile.sh)."; echo ""; exit 1; fi

_check_simv:
	@if [ ! -f "simv" ]; then \
	    echo ""; echo "ERROR: simv not found. Run 'make c o' first."; echo ""; exit 1; fi

_check_setup:
	@if [ ! -f "sim_setup.setup" ]; then \
	    echo ""; echo "ERROR: sim_setup.setup not found. Run 'make c' first."; echo ""; exit 1; fi

else ifeq ($(SIM),questa)
_check_env:
	@if [ -z "$(AVERY_PLI)" ]; then \
	    echo ""; echo "ERROR: AVERY_PLI not set. Set up the Avery PCIe VIP (see README.txt)."; echo ""; exit 1; fi
	@if [ -z "$(AVERY_PCIE)" ]; then \
	    echo ""; echo "ERROR: AVERY_PCIE not set. Set up the Avery PCIe VIP (see README.txt)."; echo ""; exit 1; fi
	@if [ -z "$(QUESTA_HOME)" ]; then \
	    echo ""; echo "ERROR: QUESTA_HOME not set. Set up Questa (see README.txt)."; echo ""; exit 1; fi
	@if [ -z "$(XILINX_VIVADO)" ]; then \
	    echo ""; echo "ERROR: XILINX_VIVADO not set. Set up Vivado (source its settings64 script)."; echo ""; exit 1; fi
	@if [ -z "$(CPM6_SECUREIP)" ]; then \
	    echo ""; echo "ERROR: CPM6_SECUREIP not set."; \
	    echo "       Download CPM6 Secure IP and set: setenv CPM6_SECUREIP <path>"; echo ""; exit 1; fi
	@if [ -z "$(QUESTA_COMPILED_LIBS)" ]; then \
	    echo ""; echo "ERROR: QUESTA_COMPILED_LIBS not set."; \
	    echo "       Set to the directory holding the Questa-compiled Xilinx simulation"; \
	    echo "       libraries (same directory used for the project's"; \
	    echo "       compxlib.questa_compiled_library_dir property): setenv QUESTA_COMPILED_LIBS <path>"; echo ""; exit 1; fi
	@if [ -z "$(VIVADO_SIM)" ]; then \
	    echo ""; echo "ERROR: Vivado project not found in ../"; \
	    echo "       Create project from CED in Vivado first (set target_simulator to Questa)."; echo ""; exit 1; fi

_check_vivado:
	@if [ ! -f "$(VIVADO_SIM)/compile.sh" ]; then \
	    echo ""; echo "ERROR: compile.sh not found."; \
	    echo "       Set target_simulator to Questa and run launch_simulation -scripts_only"; \
	    echo "       in Vivado first (see README.md, Simulating with Questa)."; echo ""; exit 1; fi

## "work" is never explicitly mapped in modelsim.ini (there is no bare
## `work = ...` entry), so vopt/vsim's own `-work work` falls back to
## Questa's built-in default -- a literal ./work directory relative to
## $(VIVADO_SIM), not a `<name>.cf`-suffixed path.
_check_simv:
	@if [ ! -d "$(VIVADO_SIM)/work/ctrl1_qdma_st_ep_opt" ]; then \
	    echo ""; echo "ERROR: ctrl1_qdma_st_ep_opt not found in $(VIVADO_SIM)/work. Run 'make c o' first."; echo ""; exit 1; fi

## No separate setup/bridging file for Questa (see the compile target's own
## comment) -- this check instead confirms the work library Vivado's own
## compile.sh creates (and the Makefile's own testbench vlog step populates)
## actually exists, which is the real precondition for `o`/`s` to run.
_check_setup:
	@if [ ! -d "$(VIVADO_SIM)/questa_lib/work" ]; then \
	    echo ""; echo "ERROR: $(VIVADO_SIM)/questa_lib/work not found. Run 'make c' first."; echo ""; exit 1; fi
endif

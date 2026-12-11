# Portions of this file consist of AI-generated content.

## =============================================================================
## Makefile - CPM6 QDMA Gen6 PIPE Simulation (CTRL1 EP)
## =============================================================================
## Usage:
##   make cos                                       -- compile + optimize + simulate
##   make cos DEBUG=1 DUMP=1 VERDI=1                -- with FSDB waveform dump (Verdi)
##   make cos DUMP=1 VERDI=0                        -- with VPD waveform dump
##   make s   TEST=<test_name>                      -- re-simulate only
##   make clean                                     -- clean sim outputs
##   make aclean                                    -- clean everything (keep clibs)
##   make fullclean                                 -- factory reset
##   make distclean                                 -- wipe all compiled libs (uvm, avery, uvma_agents, cpm6_secip, Vivado vcs_lib), full rebuild
## =============================================================================

## ----------------------------------------------------------------------------
## TEST -- change to run a different test. This CED ships two tests (sim/verif/test):
## test_qdma_h2c_c2h_mm_Mfnc_MQ -- multi-queue H2C+C2H MM DMA. See that file's plusarg list
## (NUM_PF_TEST/NUM_Q_TEST/PIDX/DMA_BYTE_CNT/IRQ_EN/DIRECTION/NUM_DMA_PORTS) to scale or narrow a run.
## test_qdma_ide_basic -- establishes Link IDE, then runs the same DMA test over it (default with IDE, IDE_EN below).
## ----------------------------------------------------------------------------
DUMP  ?= 1
VERDI ?= 1
## SEED -- reproduce an exact prior run. Defaults to a known-good seed (see
## below) rather than an automatic one, so repeat launches don't land on an
## untested random timing profile by default; set SEED= (empty) for VCS's
## automatic seed, or SEED=<other N> to replay a different prior run's "NOTE:
## automatic random seed used: <N>" line from vcs.sim.log.
##
## 439119098: default seed. With NUM_VF_TEST=8, enumeration time varies with
## the seed and can approach the 500 us bus_enum_done timeout.
SEED  ?= 439119098
SEED_ARG := $(if $(SEED),+ntb_random_seed=$(SEED),+ntb_random_seed_automatic)
## PARG_EXTRA -- free-form additional plusargs appended after the fixed PARG
## list (see test_qdma_h2c_c2h_mm_Mfnc_MQ.sv for the full plusarg list this
## test honors). Override with PARG_EXTRA="..." for a different config.
PARG_EXTRA ?= +NUM_PF_TEST=1 +NUM_VF_TEST=8 +NUM_Q_TEST=1 +PIDX=7 +DMA_BYTE_CNT=512 +DIRECTION=BOTH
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
## SIM -- choose the simulator: vcs (default) or questa. The Questa path runs
## its own vlib/vlog/vopt/vsim steps with the same PARG plusargs and the same
## PL0_CLK/WIDTH/CTRL_SPEED auto-detection. Any other value is an error; it
## never falls back to either simulator.
## ----------------------------------------------------------------------------
SIM ?= vcs
ifeq ($(filter $(SIM),vcs questa),)
  $(error Unknown SIM=$(SIM). Use SIM=vcs or SIM=questa)
endif

## ----------------------------------------------------------------------------
## DEBUG -- controls -kdb / -debug_access+all. Both cost real elaboration and
## runtime simulation speed (full debug visibility disables VCS's speed
## optimizations). On by default to match DUMP=1 VERDI=1; set DEBUG=0 DUMP=0
## for faster batch runs (DUMP=1 VERDI=1 requires DEBUG=1).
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
## CLIBS is clibs/ under sim/ for VCS (read through sim_setup.setup). For
## Questa it is inside $(VIVADO_SIM): every vlib/vlog/vopt/vsim command runs
## with `cd $(VIVADO_SIM) &&` and resolves bare logical names through the one
## ini file Vivado's compile.sh creates there.
ifeq ($(SIM),vcs)
  CLIBS := $(abspath clibs)
  SIM_SETUP := $(abspath sim_setup.setup)
  ## cdoutil (CDO text conversion in the testbench) from the Vivado install
  export CDOUTIL_PATH ?= $(XILINX_VIVADO)/bin
else ifeq ($(SIM),questa)
  CLIBS := $(VIVADO_SIM)/clibs
  ## Questa's own default project-local ini filename is version-dependent
  ## (2025.2 defaults to modelsim.ini, 2026.2 defaults to questa.ini) -- the
  ## MODELSIM environment variable forces every Questa tool invocation,
  ## including compile.sh's own subprocess calls, onto one fixed ini file
  ## regardless of that default.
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

IDE_EN       := $(shell grep -o "IDE_EN = [0-9]*" "$(DEFINES_FILE)" 2>/dev/null | awk '{print $$3}')
TEST         ?= $(if $(filter 1,$(IDE_EN)),test_qdma_ide_basic,test_qdma_h2c_c2h_mm_Mfnc_MQ)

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
# Vivado names the generated cpm6_qdma modules after the IP revision it ships
# (cpm6_qdma_v1_0_<rev>_top_wrapper), and the boundary-probe bind targets that
# module. Set VIVADO_BUILD to the Vivado release the design is generated with.
VIVADO_BUILD ?= 2026.2
CPM6_QDMA_REV_2026.1.1 := 0
CPM6_QDMA_REV_2026.2   := 1
CPM6_QDMA_REV := $(CPM6_QDMA_REV_$(VIVADO_BUILD))
ifeq ($(CPM6_QDMA_REV),)
  $(error VIVADO_BUILD=$(VIVADO_BUILD) has no cpm6_qdma revision; add a CPM6_QDMA_REV_$(VIVADO_BUILD) entry)
endif

## ----------------------------------------------------------------------------
## Compilation defines
## ----------------------------------------------------------------------------
# With VIVADO_BUILD=2026.1.1 the block design sets VFG0_FIRST_VF_OFFSET=4 and
# VF_OFFSET_OVERRIDE=4 is defined below; otherwise VF_OFFSET is NUM_PF.
CDEF := +define+CPM6_VIVADO         \
        +define+PCIE_LINK_PIPE       \
        +define+APCI_MAX_DATA_WIDTH=8

## +define+VCS_SIM / +define+QUESTA_SIM select simulator-specific code in the
## testbench (aximon_agent.sv, tb_env.sv, ctrl1_st qdma_base_test.sv).
ifeq ($(SIM),vcs)
  CDEF += +define+VCS_SIM
else ifeq ($(SIM),questa)
  CDEF += +define+QUESTA_SIM
endif

ifeq ($(VIVADO_BUILD),2026.1.1)
  CDEF += +define+VF_OFFSET_OVERRIDE=4
endif

CDEF += +define+CPM6_QDMA_TOP_WRAPPER=cpm6_qdma_v1_0_$(CPM6_QDMA_REV)_top_wrapper

# Logical NoC sim model connection. Vivado generates xlnoc_top.v for this
# project's own NoC, with hierarchical paths that start at the block design
# wrapper (ctrl1_qdma_ep). xlnoc_connect_gen.v is that file with the wrapper
# name replaced by `XLNOC_DUT_INST (the DUT instance in tb_top), so it matches
# whatever NoC the design has (the NoC is larger when DDR_EN is set).
XLNOC_BD_TOP  := ctrl1_qdma_ep
XLNOC_TOP_V   := $(firstword $(wildcard $(PROJ_ROOT)/*.srcs/sources_1/common/hdl/xlnoc_top.v))
XLNOC_CONNECT := xlnoc_connect_gen.v

$(XLNOC_CONNECT): $(XLNOC_TOP_V)
	@if [ -z "$(XLNOC_TOP_V)" ]; then \
	    echo ""; echo "ERROR: xlnoc_top.v not found under $(PROJ_ROOT)/*.srcs/sources_1/common/hdl"; echo ""; exit 1; \
	fi
	sed -e 's/^module xlnoc_top/module xlnoc_connect/' \
	    -e 's/\b$(XLNOC_BD_TOP)\./`XLNOC_DUT_INST./g' $(XLNOC_TOP_V) > $@

# 2026.1.1's launch_simulation generates ctrl1_qdma_ep_sim_wrapper (needed for
# its xlnoc NoC wiring, see verif/dut_inst.sv); 2026.2 no longer generates it,
# so dut_inst.sv instantiates ctrl1_qdma_ep directly and xlnoc_connect_gen.v
# connects the NoC model through XLNOC_DUT_INST instead.
ifeq ($(VIVADO_BUILD),2026.1.1)
  CDEF += +define+QDMA_SIM_WRAPPER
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
PARG  += +SIM_TIMEOUT=5000us
PARG  += +CPM6_VIVADO
PARG  += +PCIE_LINK_PIPE
ifneq ($(PL0_CLK),)
  PARG += +PL0_CLK=$(PL0_CLK)
endif

## ----------------------------------------------------------------------------
## C shared libraries
## ----------------------------------------------------------------------------
## Absolute paths rather than "../lib/..." -- VCS's own `s sim:` target cds
## into a per-run ODIR one level under sim/ (where "../lib" lands correctly),
## but Questa's cds straight into $(VIVADO_SIM) (sim_1/behav/questa, several
## levels deeper), where the same relative reference resolves to the wrong
## directory entirely (Questa then reports vsim-3763, DPI library file not
## found).
SIM_SO := -sv_lib $(abspath lib)/date -sv_lib $(abspath lib)/socket_dpi

## =============================================================================
## TARGETS
## =============================================================================

.PHONY: h help cos c compile o opt s sim smoke clean cln aclean acln fullclean distclean

h help:
	@echo "======================================================="
	@echo " CPM6 QDMA Gen6 PIPE Simulation (CTRL1 EP)"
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
	@echo "   make smoke    - Run the smoke test (test_qdma_h2c_c2h_mm_Mfnc_MQ) only"
	@echo "   make clean    - Clean simulation outputs"
	@echo "   make aclean   - Clean (keeps pre-compiled clibs)"
	@echo "   make fullclean- Factory reset"
	@echo ""
	@echo " Options:"
	@echo "   SIM=<vcs|questa>  Simulator (default: $(SIM))"
	@echo "   TEST=<name>  Test name (default: $(TEST))"
	@echo "   DUMP=<0|1>   Waveform dump: 0=off, 1=on (default: $(DUMP))"
	@echo "   VERDI=<0|1>  Waveform format with DUMP=1: 1=FSDB for Verdi, 0=VPD (default: $(VERDI))"
	@echo "                (DUMP=1 VERDI=1 -> FSDB dump to waves.fsdb (requires DEBUG=1),"
	@echo "                 DUMP=1 VERDI=0 -> VPD dump to inter.vpd)"
	@echo "   DEBUG=<0|1>  -kdb / -debug_access+all: 0=off (faster), 1=on (default: $(DEBUG))"
	@echo "   SEED=<N>     Reproduce an exact prior run's seed (default: $(SEED); empty = automatic)"
	@echo "   PARG_EXTRA=<plusargs>  Additional plusargs appended after the fixed PARG list"
	@echo "                (e.g. \"+NUM_PF_TEST=1 +NUM_Q_TEST=1 +PIDX=50 +DMA_BYTE_CNT=4096 +DIRECTION=BOTH\")"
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
UVM_HOME_QUESTA := $(QUESTA_HOME)/verilog_src/uvm-1.1d/src

## Every vlib/vlog command below runs with `cd $(VIVADO_SIM) &&` first and
## uses bare logical names (work/uvm/avery/uvma_agents/cpm6_secip). Two gaps
## in Vivado's Questa generation are worked around below: the modelsim.ini
## others= chain for the unisim library, and an explicit glbl compile
## (Vivado's Questa compile.sh, unlike its VCS sibling, never compiles the
## glbl module it still generates as a plain source file).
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
	@if [ ! -f $(VIVADO_SIM)/modelsim.ini ]; then \
	    cp $(QUESTA_HOME)/modelsim.ini $(VIVADO_SIM)/modelsim.ini; \
	    chmod u+w $(VIVADO_SIM)/modelsim.ini; \
	    sed -i "/^\[Library\]/a others = $(QUESTA_COMPILED_LIBS)/questa.ini" $(VIVADO_SIM)/modelsim.ini; \
	fi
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
	    work.tb_top work.xlnoc_connect work.pswizard_connect \
	    work.qdma_periph_connect work.qdma_boundary_probe_connect \
	    xil_defaultlib.glbl \
	    +warn=noCNST-PPRW,noRT-NCMUCS,noUNGB \
	    $(DBG_FLAG) \
	    $(AVERY_PLI)/lib.linux/libtb_vcs64.a \
	    -P $(AVERY_PLI)/tb_vcs64.tab +vpi \
	    +warn=noUII-L -reportstats \
	    -pvalue tb_top.LINK0_WIDTH=0 \
	    -pvalue tb_top.LINK1_WIDTH=$(WIDTH)
	@echo "    Optimization complete -- simv created"

else ifeq ($(SIM),questa)
## Unlike VCS -- where every IP/BD library compile.sh creates is implicitly
## searchable through sim_setup.setup's OTHERS= chain -- Questa's vopt only
## resolves a bare module instantiation through a library it was explicitly
## told to search with -L. The list covers both locally-compiled libraries
## (compile.sh's own questa_lib/msim output) and vendor-precompiled ones
## (when the Questa version at generation time matches
## QUESTA_COMPILED_LIBS's own compiled version, Vivado resolves most IP/BD
## libraries straight from there instead of compiling them locally).
o opt: _check_env _check_setup
	@echo ""
	@echo "=== OPTIMIZE: Elaborating ==="
	cd $(VIVADO_SIM) && \
	DUT_LIBS=$$(for d in questa_lib/msim/*/; do echo -n " -L $$(basename $$d)"; done) && \
	VENDOR_LIBS=$$(awk -F= '/^\[/{insec=($$0=="[Library]")} insec && /^[A-Za-z_][A-Za-z0-9_]*[ \t]*=/{gsub(/[ \t]/,"",$$1); if ($$1!="others") print "-L",$$1}' $(QUESTA_COMPILED_LIBS)/questa.ini | tr '\n' ' ') && \
	vopt -64 +noacc -suppress vopt-12003 -suppress vopt-7061 -suppress vopt-7033 \
	     -suppress vopt-10017 -svext=+dmsbw \
	     -L uvm -L avery -L uvma_agents -L cpm6_secip $$DUT_LIBS $$VENDOR_LIBS \
	     -work work tb_top xlnoc_connect pswizard_connect \
	     qdma_periph_connect qdma_boundary_probe_connect glbl \
	     -G tb_top/LINK0_WIDTH=0 -G tb_top/LINK1_WIDTH=$(WIDTH) \
	     -l questa.vopt.log \
	     -o ctrl1_qdma_ep_opt
	@echo "    Optimization complete -- ctrl1_qdma_ep_opt created"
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
	    $(PARG) $(PARG_EXTRA); \
	 echo ""; \
	 echo "//-------------------------------------------//"; \
	 echo "// TEST : $(TEST)"; \
	 grep -E "UVM_ERROR|UVM_FATAL|\[TEST_DONE\]" vcs.sim.log | tail -5; \
	 echo "// LOG  : sim/$$ODIR/vcs.sim.log"; \
	 echo "//-------------------------------------------//"

else ifeq ($(SIM),questa)
## Runs directly in $(VIVADO_SIM) (no separate per-run ODIR, unlike the VCS
## target above). dut_config.sv's create_test_cdo()/resolve_gt_config()
## hardcode their Vivado-generated-file copies as "../<name>" -> "<name>",
## assuming a directory one level below where the real .cdo/.mem files live
## (satisfied for VCS by its ODIR-under-sim/ convention); Vivado exports those
## files directly into $(VIVADO_SIM) itself here, so they are staged one level
## up before launching vsim.
s sim: _check_env _check_simv _check_setup
	@echo ""
	@echo "=== SIMULATE: Running $(TEST) ==="
	@echo "    Width   : $(WIDTH)"
	@echo "    PL0_CLK : $(PL0_CLK)"
	@cp $(VIVADO_SIM)/*.cdo $(VIVADO_SIM)/.. 2>/dev/null || true
	@cp $(VIVADO_SIM)/*.mem $(VIVADO_SIM)/.. 2>/dev/null || true
	cd $(VIVADO_SIM) && \
	CDOUTIL_PATH="$${XILINX_VIVADO}/bin/unwrapped/lnx64.o" \
	vsim -64 -batch \
	    -suppress vsim-7033 -suppress vsim-3839 \
	    -work work ctrl1_qdma_ep_opt \
	    -l questa.vsim.log \
	    $(SEED_ARG) \
	    $(SIM_SO) \
	    +UVM_TESTNAME=$(TEST) \
	    +UVM_VERBOSITY=UVM_MEDIUM \
	    -pli $(AVERY_PLI)/lib.linux/libtb_ms64.a \
	    -permit_unmatched_virtual_intf \
	    -do "run -all" -do "quit" \
	    $(PARG) $(PARG_EXTRA); \
	 echo ""; \
	 echo "//-------------------------------------------//"; \
	 echo "// TEST : $(TEST)"; \
	 grep -E "UVM_ERROR|UVM_FATAL|\[TEST_DONE\]" $(VIVADO_SIM)/questa.vsim.log | tail -5; \
	 echo "// LOG  : $(VIVADO_SIM)/questa.vsim.log"; \
	 echo "//-------------------------------------------//"
endif

## ---------------------------------------------------------------------------
## SMOKE
## ---------------------------------------------------------------------------
smoke:
	@$(MAKE) --no-print-directory s TEST=test_qdma_h2c_c2h_mm_Mfnc_MQ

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

_check_simv:
	@if [ ! -d "$(VIVADO_SIM)/work/ctrl1_qdma_ep_opt" ]; then \
	    echo ""; echo "ERROR: ctrl1_qdma_ep_opt not found in $(VIVADO_SIM)/work. Run 'make c o' first."; echo ""; exit 1; fi

## No separate setup/bridging file for Questa -- this check instead confirms
## the work library Vivado's own compile.sh creates (and the Makefile's own
## testbench vlog step populates) actually exists, which is the real
## precondition for `o`/`s` to run.
_check_setup:
	@if [ ! -d "$(VIVADO_SIM)/questa_lib/work" ]; then \
	    echo ""; echo "ERROR: $(VIVADO_SIM)/questa_lib/work not found. Run 'make c' first."; echo ""; exit 1; fi
endif

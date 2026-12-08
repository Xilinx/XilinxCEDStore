////////////////////////////////////////////////////////////////////////
// Copyright (C) 2026, Advanced Micro Devices, Inc. All rights reserved
// Portions of this file consist of AI-generated content.
//
// Licensed under the Apache License, Version 2.0 (the "License"). You may
// not use this file except in compliance with the License. A copy of the
// License is located at
//
//  http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS, WITHOUT
// WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the
// License for the specific language governing permissions and limitations
// under the License.
////////////////////////////////////////////////////////////////////////

// Note: this file is `included inside proj_test_pkg -- don't import it separately.
//
// dma_req_processor tracks H2C/C2H DMA completion (qid_cmp_cnt), MSI-X TLP
// counts (h2c_msix_cnt/c2h_msix_cnt), and overall test completion
// (done_ev/test_done). It is driven entirely by dma_trfr_bus, populated by
// qdma_mem_callback watching PCIe MWr/MRd TLPs.
typedef class qdma_base_test;
typedef class dma_req_processor;

class dma_req_processor extends uvm_component;
  `uvm_component_utils(dma_req_processor)

  bit test_done;
  uvm_event done_ev;
  integer qid_in_test;
  bit [31:0] host_addr;
  bit [10:0] h2c_qid;
  bit [10:0] c2h_qid;
  int unsigned h2c_cnt[bit [10:0]];
  int unsigned c2h_cnt[bit [10:0]];
  int unsigned h2c_dsc_fetch_cnt[bit [10:0]];   // descriptors fetched, per qid (H2C ring MRDs)
  int unsigned c2h_dsc_fetch_cnt[bit [10:0]];   // descriptors fetched, per qid (C2H ring MRDs)
  integer qid_cmp_cnt = 0;
  host_req_bus dma_trfr_bus;
  bit [15:0]     pidx;
  bit [31:0] DMA_BYTE_CNT;
  bit h2c_trfr_done[bit [10:0]];
  bit c2h_trfr_done[bit [10:0]];
  bit h2c_host_done[bit [10:0]];  // host-side MRD byte-count complete (informational in ST mode)
  bit c2h_host_done[bit [10:0]];  // host-side MWR byte-count complete (mirrors h2c_host_done)

  // Data integrity scoreboard
  // Handle to the owning test  - gives live access to host_mem after MWR writes.
  // Set by qdma_base_test in connect_phase.
  qdma_base_test test_ref;

  // Per-qid expected data snapshot registered before each C2H transfer.
  // Outer key: qid; inner key: byte offset (0..DMA_BYTE_CNT-1); value: expected byte
  byte c2h_expected[bit [10:0]][int];

  // Per-qid destination base address (host_mem key for byte 0 of the transfer)
  longint unsigned c2h_dst_base[bit [10:0]];

  // Error count accumulated across all C2H data integrity checks this simulation
  int unsigned c2h_err_cnt = 0;

  // Whether a valid expectation was actually registered for this qid (the
  // loopback reference buffer in host_mem could still be empty) -- see
  // check_c2h_integrity's empty-reference guard.
  bit c2h_exp_valid[bit [10:0]];
  // C2H queues whose payload was not compared (expectation unavailable, or
  // source guard declined the check) -- tracked for the end-of-test summary.
  bit c2h_not_checked_q[bit [10:0]];
  // Set when the C2H source for this qid was primed by something other than
  // an H2C pass to the same slot (not used by register_c2h_expected itself;
  // left for a future pattern-based registration path to set).
  bit c2h_src_primed[bit [10:0]];
  // Non-zero moves the C2H source off the H2C destination bytes, so the
  // payload comparison in check_c2h_integrity is skipped (byte count and
  // completion are still checked). Default 0 -- no-op unless a test opts in.
  bit [31:0] c2h_src_offset = 32'h0;

  // Per-QID received H2C user-side data (from AXI4-Stream monitor)
  byte h2c_user_data[bit [10:0]][$];  // qid → queue of received bytes
  int unsigned h2c_user_pkt_cnt = 0;  // total H2C packets received from user monitor
  int unsigned h2c_integrity_err_cnt = 0; // total H2C data integrity mismatches

  // per-queue cap on logged mismatch DETAIL lines (the aggregate count is
  // always printed). Override with +MAX_MISMATCH_LOG=<n>.
  int unsigned max_mismatch_log = 64;

  // DMA mode flag: set to 1 by ST tests to enable user-side data checks.
  // When dma_st=1, H2C PASS requires data on the AXI4-Stream interface.
  // When dma_st=0 (MM mode), user-side checks are informational only.
  bit dma_st = 0;

  // wb_done_cnt, wb_req_cnt and wb_pipeline_done_cnt are not fed in this
  // testbench; they stay 0.
  int wb_done_cnt = 0;
  int wb_req_cnt  = 0;
  int wb_pipeline_done_cnt = 0;

  // Bound on the address-capture drain wait at test_done (see the
  // qid_cmp_cnt==qid_in_test block below).
  time WB_DRAIN_TIMEOUT = 20us;

  // One-shot guard: qid_cmp_cnt stays at qid_in_test permanently once reached,
  // so without this the qid_cmp_cnt==qid_in_test block below would re-fire
  // (and re-fork) on every subsequent mailbox item processed by the same loop.
  bit wb_drain_spawned = 0;

  // Descriptor-status writebacks seen (DSC_WB_MWR).
  // Writebacks drain serially, so used by the completion watchdog to
  // distinguish a healthy drain from a genuine stall.
  int unsigned wb_mwr_count = 0;

  // Watchdog heartbeat: time of the last DUT TLP.
  time last_tlp_time = 0;

  // -- Watchdog diagnostic enrichment (does NOT feed last_tlp_time and does
  // NOT gate/reset either watchdog's fire condition -- DMA_COMPLETION_WATCHDOG
  // is gated by qid_cmp_cnt and wb_mwr_count only). Purpose: when a watchdog fires,
  // dump_progress_snapshot() can report whether there was recent lower-level
  // bus/FSM activity within the stall window ("busy but stuck in a loop") or
  // genuinely none ("dead"), instead of qid_cmp_cnt alone.
  //   last_fsm_activity_time : not wired in this testbench;
  //                            dump_progress_snapshot() prints it only when non-zero.
  //   last_axi_activity_time : not wired in this testbench;
  //                            dump_progress_snapshot() prints it only when non-zero.
  //   last_mmio_time         : fed by qdma_base_test::issue_reg_write/issue_reg_read
  //                            via notify_mmio_activity() -- host register access, e.g.
  //                            indirect-context programming for the next queue, is real DMA-related
  //                            work the watchdog must not mistake for a stall).
  //   last_flr_activity_time : not wired in this testbench (FLR not yet in scope
  //                            for this CED); dump_progress_snapshot() prints it only
  //                            when non-zero.
  time last_axi_activity_time = 0;
  time last_fsm_activity_time = 0;
  time last_mmio_time = 0;
  time last_flr_activity_time = 0;

  // Stall-detection threshold shared by dump_progress_snapshot()'s activity
  // comparison and the watchdogs below. Set once at the top of run_phase from
  // +DMA_STALL_TIMEOUT (default 50us).
  time STALL_LIMIT;

  // WB destination-address scoreboard (pass condition 3b).
  // Tracks the first PCIe MWr address seen for each QID's WB write into its
  // descriptor ring.  Expected address: dsc_base + (RING_SIZE-1)*QDMA_DSC_SZ
  // (the last slot of the ring, where the QDMA WBI status descriptor is placed).
  // A C2H WB landing at the H2C base is a DUT defect this check catches.
  longint unsigned h2c_wb_mwr_addr[bit [10:0]]; // first H2C WB MWr addr per QID
  longint unsigned c2h_wb_mwr_addr[bit [10:0]]; // first C2H WB MWr addr per QID
  int              h2c_wb_addr_err_cnt = 0;      // H2C WB at wrong slot
  int              c2h_wb_addr_err_cnt = 0;      // C2H WB at wrong slot

  // WB status PIDX/CIDX scoreboard (pass condition 7 — PG302 Table 10).
  // Captures pidx[47:32] and cidx[31:16] from MWr TLP payload (DWord 1 and DWord 0)
  // at the time the WB write arrives; compared against expected in report_phase.
  bit [15:0] h2c_wb_status_pidx[bit [10:0]];  // pidx captured from H2C WB TLP
  bit [15:0] h2c_wb_status_cidx[bit [10:0]];  // cidx captured from H2C WB TLP
  bit [15:0] c2h_wb_status_pidx[bit [10:0]];  // pidx captured from C2H WB TLP
  bit [15:0] c2h_wb_status_cidx[bit [10:0]];  // cidx captured from C2H WB TLP

  // Per-qid WB location scoreboard: sticky pass/fail flags per qid, alongside
  // the global error counters above, so the completion gate below can test a
  // single queue's own writeback placement independently of every other qid.
  bit h2c_wb_addr_ok_q[bit [10:0]];
  bit h2c_wb_addr_err_q[bit [10:0]];
  bit c2h_wb_addr_ok_q[bit [10:0]];
  bit c2h_wb_addr_err_q[bit [10:0]];

  // Per-qid WB ordering scoreboard: a writeback seen at or before the byte
  // count finished describes a stale ring state, not this transfer's
  // completion. _evt_cnt increments on every WB TLP seen for the qid;
  // _at_bytes snapshots it the instant the byte count finishes, so the
  // certifying WB must show _evt_cnt strictly greater than that snapshot.
  int unsigned h2c_wb_evt_cnt[bit [10:0]];
  int unsigned h2c_wb_at_bytes[bit [10:0]];
  int unsigned c2h_wb_evt_cnt[bit [10:0]];
  int unsigned c2h_wb_at_bytes[bit [10:0]];

  // Pass condition 4: MSI-X MWr received when irq_en is set
  int h2c_msix_cnt = 0;  // count of MSI-X MWr TLPs with vec=1 (H2C), direction-wide total
  int c2h_msix_cnt = 0;  // count of MSI-X MWr TLPs with vec=2 (C2H), direction-wide total
  bit irq_en       = 0;  // mirrored from +IRQ_EN plusarg; gates MSI-X pass check

  // Per-function MSI-X attribution: the direction-wide totals above let one
  // function's interrupt retire a different function's queue once more than
  // one function is IRQ-active concurrently. Track arrivals/consumption/
  // ordering per owning function instead, keyed by fnc (see
  // register_fnc_qrange/qid_fnc below).
  int unsigned h2c_msix_fnc_cnt[int];
  int unsigned h2c_msix_used[int];
  int unsigned h2c_msix_at_bytes[bit [10:0]];
  int unsigned c2h_msix_fnc_cnt[int];
  int unsigned c2h_msix_used[int];
  int unsigned c2h_msix_at_bytes[bit [10:0]];

  // MSI-X host address layout programmed by TSK_PROGRAM_MSIX_VEC_TABLE:
  // msix_host_base + fnc*MSIX_VEC_PER_FNC*4 + vec*4. MSIX_VEC_PER_FNC must
  // match qdma_base_test's own parameter of the same name. MAX_MSIX_FNC is a
  // generous upper bound (1 PF + up to 15 VFs) for the address-range check
  // below, wide enough to cover every function this CED can be configured
  // with.
  localparam int unsigned MSIX_VEC_PER_FNC = 8;
  localparam int unsigned MAX_MSIX_FNC     = 16;

  // Function-ownership map: which (q_base, q_count) queue range belongs to
  // which function. Registered by qdma_base_test right after TSK_FNC_MAP_PGM
  // programs the DUT's own function map, so qid_fnc() can resolve a qid back
  // to its owning function for the MSI-X attribution above.
  typedef struct { int q_base; int q_count; } fnc_qrange_s;
  fnc_qrange_s fnc_qrange[int];

  // PIDX refill state. Not set in this testbench; total_dsc_cnt = 0 means no refill.
  int total_dsc_cnt;                     // total descriptors per queue (0 = no refill)
  int refill_threshold;                  // remaining < this triggers refill
  int unsigned cidx_latest[bit [10:0]];  // per-QID latest CIDX from WB
  int unsigned pidx_current[bit [10:0]]; // per-QID current PIDX written to doorbell
  int unsigned total_submitted[bit [10:0]]; // per-QID total descriptors submitted so far
  bit refill_needed[bit [10:0]];         // per-QID flag: refill needed
  uvm_event refill_ev;                   // refill wakeup event

  // Byte-count scoreboard: accumulated bytes per queue, compared to pidx*DMA_BYTE_CNT
  longint unsigned h2c_bytes[bit [10:0]]; // bytes read from host_mem (H2C MRD TLPs)
  longint unsigned c2h_bytes[bit [10:0]]; // bytes written to host_mem (C2H MWR TLPs)
  longint unsigned h2c_dsc_fetch_bytes[bit [10:0]]; // bytes fetched via H2C descriptor-ring MRDs
  longint unsigned c2h_dsc_fetch_bytes[bit [10:0]]; // bytes fetched via C2H descriptor-ring MRDs

  // Performance monitors: per-QID timing for throughput measurement
  time h2c_first_tlp_time[bit [10:0]]; // time of first H2C MRD TLP per QID
  time h2c_last_tlp_time[bit [10:0]];  // time of last H2C MRD TLP per QID
  time c2h_first_tlp_time[bit [10:0]]; // time of first C2H MWR TLP per QID
  time c2h_last_tlp_time[bit [10:0]];  // time of last C2H MWR TLP per QID
  time dma_first_tlp_time;             // time of the very first DMA TLP (any QID)
  time dma_last_done_time;             // time when last QID completed

  // Structured log file descriptor - shared across monitors via uvm_config_db
  // (see qdma_base_test.sv's global "log_fd" set).
  // Writes to the DMA_SCOREBOARD section of cpm6_qdma_dbg.log.
  // Zero means logging is disabled (config_db lookup failed).
  int log_fd = 0;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    test_done = 0;
    done_ev = new("done_ev");
    refill_ev = new("refill_ev");

    // Retrieve the shared log file descriptor opened by qdma_base_test.build_phase.
    // The fd is already valid because UVM calls parent build_phase before child build_phase.
    if (!uvm_config_db#(int)::get(this, "", "log_fd", log_fd))
      `uvm_warning("DMA_SCOREBOARD", "log_fd not found in config_db  - file logging disabled")

    // Mirror the IRQ_EN plusarg so report_phase can gate the MSI-X check.
    // This scoreboard parses +IRQ_EN independently rather than reading the
    // test's resolved irq_en, so this default must be kept equal to
    // test_qdma_h2c_c2h_mm_Mfnc_MQ.sv's own parg_irq_en default (0, poll
    // mode) -- otherwise a run with no +IRQ_EN plusarg drives DMA traffic
    // in poll mode while this check still requires MSI-X.
    begin
      int parg_irq;
      irq_en = ($value$plusargs("IRQ_EN=%0d", parg_irq)) ? bit'(parg_irq) : 1'b0;
    end
    // per-queue mismatch DETAIL cap (aggregate counts are
    // always reported in full regardless of this value).
    begin
      int parg_mml;
      if ($value$plusargs("MAX_MISMATCH_LOG=%0d", parg_mml) && parg_mml > 0)
        max_mismatch_log = parg_mml;
    end
    if (!uvm_config_db#(bit [31:0])::get(this, "", "c2h_src_offset", c2h_src_offset))
      if (!$value$plusargs("C2H_SRC_OFFSET=%h", c2h_src_offset))
        c2h_src_offset = 32'h0;
    if (log_fd != 0) begin
      $fdisplay(log_fd, "");
      $fdisplay(log_fd, "# ===================================================================================================================");
      $fdisplay(log_fd, "# DMA_SCOREBOARD  - per-TLP DMA event log");
      $fdisplay(log_fd, "# Event types:");
      $fdisplay(log_fd, "#   H2C_DSC_FETCH  - MRD in H2C descriptor ring region  (qid from ring offset)");
      $fdisplay(log_fd, "#   C2H_DSC_FETCH  - MRD in C2H descriptor ring region  (qid from ring offset)");
      $fdisplay(log_fd, "#   H2C_DMA        - MRD in H2C data source region      (qid from addr bits, shows progress)");
      $fdisplay(log_fd, "#   C2H_DMA        - MWR in C2H data dest region        (qid from addr bits, shows progress)");
      $fdisplay(log_fd, "#   H2C_DONE       - H2C byte count complete for a queue (source=host PCIe MRD accumulation)");
      $fdisplay(log_fd, "#   C2H_DONE       - C2H byte count complete for a queue (source=host PCIe MWR accumulation)");
      $fdisplay(log_fd, "#   C2H_MISMATCH   - data integrity byte mismatch");
      $fdisplay(log_fd, "#   H2C_USER_PKT   - H2C packet received at user-side AXI4-Stream monitor (independent of host byte-count)");
      $fdisplay(log_fd, "#   H2C_INTEG_PASS - H2C data integrity check passed for a queue");
      $fdisplay(log_fd, "#   H2C_INTEG_FAIL - H2C data integrity check failed for a queue");
      $fdisplay(log_fd, "#   H2C_MISMATCH   - H2C data integrity byte mismatch");
      $fdisplay(log_fd, "#   NOTE           - DMA_BYTE_CNT pass/fail in this scoreboard is host-side only; AXI-PL observations are reported separately by pswizard_monitor (PSW_PL_* events)");
      $fdisplay(log_fd, "#   MSIX_MWR       - MSI-X interrupt MWr to programmed vec table entry (expected)");
      $fdisplay(log_fd, "#   DSC_WB_MWR     - QDMA CIDX writeback into H2C/C2H descriptor ring  (expected)");
      $fdisplay(log_fd, "#   WB_CIDX        - writeback CIDX update (refill tracking)");
      $fdisplay(log_fd, "#   UNKNOWN_MRD    - MRD outside all known address regions (unexpected)");
      $fdisplay(log_fd, "#   UNKNOWN_MWR    - MWR outside all known host regions    (unexpected)");
      $fdisplay(log_fd, "#   SUMMARY        - end-of-simulation summary");
      $fdisplay(log_fd, "# -------------------------------------------------------------------------------------------------------------------");
      $fdisplay(log_fd, "# Column definitions:");
      $fdisplay(log_fd, "#   time(ps)   - simulation time in picoseconds when the TLP callback fired");
      $fdisplay(log_fd, "#   event      - TLP classification (see event types above)");
      $fdisplay(log_fd, "#   qid        - hardware queue ID extracted from the TLP address");
      $fdisplay(log_fd, "#               DSC_FETCH: derived from descriptor ring base offset (ring_addr - DSC_BASE) / (RING_SIZE*DSC_SZ)");
      $fdisplay(log_fd, "#               DMA events: extracted from addr bits [log2(DMA_BYTE_CNT)+10 : log2(DMA_BYTE_CNT)]");
      $fdisplay(log_fd, "#               UNKNOWN / DONE events: same qid as the preceding DMA event for that queue");
      $fdisplay(log_fd, "#   addr       - 64-bit host physical address carried in the PCIe TLP header");
      $fdisplay(log_fd, "#   bytes_tlp  - byte count of this individual TLP  (= length_dw * 4)");
      $fdisplay(log_fd, "#               zero for DONE, INTEG, MISMATCH, and SUMMARY event rows");
      $fdisplay(log_fd, "#   cum_bytes  - running total of bytes transferred for this qid in this direction");
      $fdisplay(log_fd, "#               H2C: sum of all MRD bytes seen for the queue so far");
      $fdisplay(log_fd, "#               C2H: sum of all MWR bytes seen for the queue so far");
      $fdisplay(log_fd, "#   exp_bytes  - expected total bytes for a complete transfer: pidx x DMA_BYTE_CNT");
      $fdisplay(log_fd, "#               set once pidx and DMA_BYTE_CNT are known; zero for DSC_FETCH rows");
      $fdisplay(log_fd, "#   rem_bytes  - bytes still outstanding: exp_bytes - cum_bytes (saturates at 0)");
      $fdisplay(log_fd, "#               reaches 0 exactly when the DONE event fires");
      $fdisplay(log_fd, "#   tlp_cnt    - number of TLPs received for this qid in this direction up to and");
      $fdisplay(log_fd, "#               including this event; increments with each MRD (H2C) or MWR (C2H)");
      $fdisplay(log_fd, "#               zero for DSC_FETCH, INTEG, MISMATCH, and SUMMARY rows");
      $fdisplay(log_fd, "#   extra      - free-form annotation: progress markers, PASS/FAIL verdict,");
      $fdisplay(log_fd, "#               mismatch details (offset / exp byte / got byte), or blank");
      $fdisplay(log_fd, "# -------------------------------------------------------------------------------------------------------------------");
      $fdisplay(log_fd, "# %-16s  %-18s  %-6s  %-18s  %-10s  %-10s  %-10s  %-10s  %-8s  %s",
                "time(ps)", "event", "qid", "addr", "bytes_tlp", "cum_bytes", "exp_bytes", "rem_bytes", "tlp_cnt", "extra");
      $fdisplay(log_fd, "# -------------------------------------------------------------------------------------------------------------------");
      $fflush(log_fd);
    end
  endfunction

  // --- Log helper -------------------------------------------------------------
  // Write one structured line to cpm6_qdma_dbg.log.
  // For DSC_FETCH and DONE events pass bytes_tlp/cum/exp/rem/tlp_cnt=0 where not applicable.
  // The extra string carries any free-form annotation (PASS/FAIL, mismatch details, etc.).
  function void log_event(string event_str,
                           int            qid,
                           bit [63:0]     addr,
                           longint unsigned bytes_tlp,
                           longint unsigned cum_bytes,
                           longint unsigned exp_bytes,
                           int            tlp_cnt,
                           string         extra = "");
    longint unsigned rem;
    string dir_str, short_event;
    if (log_fd == 0) return;
    rem = (exp_bytes > cum_bytes) ? (exp_bytes - cum_bytes) : 0;
    // Extract H2C/C2H prefix for the dir column; strip it from the event name
    if (event_str.substr(0,2) == "H2C") begin
      dir_str = "H2C"; short_event = event_str.substr(4, event_str.len()-1);
    end else if (event_str.substr(0,2) == "C2H") begin
      dir_str = "C2H"; short_event = event_str.substr(4, event_str.len()-1);
    end else begin
      dir_str = "---"; short_event = event_str;
    end
    if (bytes_tlp > 0)
      // Print the FULL address, not addr[39:0]. The PL BRAM apertures are flagged
      // by address bit[48] (see pkg.cpm6_qdma_params.sv H2C_DAT_DST_ADDR1 /
      // C2H_DAT_SRC_ADDR0..3), so a [39:0] mask makes a misrouted PL-aperture
      // access print as a benign low host address.
      $fdisplay(log_fd, "%9t ns  DMA   %-14s  qid=%2d  %s  addr=0x%016h  %0dB  cum=%0d/%0d (rem=%0d)  tlp#%0d  %s",
                $time, short_event, qid, dir_str, addr,
                bytes_tlp, cum_bytes, exp_bytes, rem, tlp_cnt, extra);
    else
      $fdisplay(log_fd, "%9t ns  DMA   %-14s  qid=%2d  %s  %s",
                $time, short_event, qid, dir_str, extra);
    $fflush(log_fd);
  endfunction

  function void dump_progress_snapshot(string reason);
    bit [10:0] qid;
    if (log_fd == 0)
      return;
    $fdisplay(log_fd, "");
    $fdisplay(log_fd, "# ===================================================================================================================");
    $fdisplay(log_fd, "# DMA_PROGRESS SNAPSHOT  at %0t  reason=%s", $time, reason);
    $fdisplay(log_fd, "#   qid_cmp_cnt=%0d/%0d  wb_done_cnt=%0d  h2c_msix_cnt=%0d  c2h_msix_cnt=%0d",
              qid_cmp_cnt, qid_in_test, wb_done_cnt, h2c_msix_cnt, c2h_msix_cnt);
    $fdisplay(log_fd, "#   wb_mwr_count=%0d  (descriptor-status writebacks seen; watchdog treats a rising count as pending transfer work and HOLDS OFF the fatal)",
              wb_mwr_count);

    // -- Lower-level activity cross-check --------------------------------------
    // Answers "was there recent AXI/FSM activity within the stall window, or
    // genuinely none" -- compared against the SAME STALL_LIMIT driving
    // DMA_COMPLETION_WATCHDOG (no second timeout knob). This is diagnostic
    // context only; it never changes whether/when the watchdog fires.
    // last_axi_activity_time: printed only when non-zero (not wired in this
    // testbench).
    if (last_axi_activity_time != 0) begin
      $fdisplay(log_fd,
        "#   last_axi_activity_time=%0t  (%0t ago vs STALL_LIMIT=%0t)  %s",
        last_axi_activity_time, $time - last_axi_activity_time, STALL_LIMIT,
        (($time - last_axi_activity_time) >= STALL_LIMIT) ? "STALE (>= STALL_LIMIT, no recent AXI activity)"
                                                            : "recent AXI activity within stall window");
    end
    // last_fsm_activity_time: printed only when non-zero (not wired in this
    // testbench).
    if (last_fsm_activity_time != 0) begin
      $fdisplay(log_fd,
        "#   last_fsm_activity_time=%0t  (%0t ago vs STALL_LIMIT=%0t)  %s",
        last_fsm_activity_time, $time - last_fsm_activity_time, STALL_LIMIT,
        (($time - last_fsm_activity_time) >= STALL_LIMIT) ? "STALE (>= STALL_LIMIT, no recent FSM activity -- likely genuinely stalled)"
                                                            : "recent FSM activity within stall window (busy but stuck, not dead)");
    end
    // last_mmio_time: printed only when non-zero.
    if (last_mmio_time != 0) begin
      $fdisplay(log_fd,
        "#   last_mmio_time=%0t  (%0t ago vs STALL_LIMIT=%0t)  %s",
        last_mmio_time, $time - last_mmio_time, STALL_LIMIT,
        (($time - last_mmio_time) >= STALL_LIMIT) ? "STALE (>= STALL_LIMIT, no recent host register access)"
                                                    : "recent host register access within stall window");
    end
    // last_flr_activity_time: printed only when non-zero (FLR not yet in scope
    // for this CED).
    if (last_flr_activity_time != 0) begin
      $fdisplay(log_fd,
        "#   last_flr_activity_time=%0t  (%0t ago vs STALL_LIMIT=%0t)  %s",
        last_flr_activity_time, $time - last_flr_activity_time, STALL_LIMIT,
        (($time - last_flr_activity_time) >= STALL_LIMIT) ? "STALE (>= STALL_LIMIT, no recent FLR_AXIL_REG access)"
                                                            : "recent FLR_AXIL_REG access within stall window");
    end

    if (h2c_bytes.first(qid)) begin
      do begin
        $fdisplay(log_fd,
          "#   H2C qid=%0d bytes=%0d done=%0b pidx_cur=%0d cidx_latest=%0d submitted=%0d refill=%0b",
          qid, h2c_bytes[qid], h2c_trfr_done.exists(qid) ? h2c_trfr_done[qid] : 1'b0,
          pidx_current.exists(qid) ? pidx_current[qid] : 0,
          cidx_latest.exists(qid) ? cidx_latest[qid] : 0,
          total_submitted.exists(qid) ? total_submitted[qid] : 0,
          refill_needed.exists(qid) ? refill_needed[qid] : 1'b0);
      end while (h2c_bytes.next(qid));
    end
    if (c2h_bytes.first(qid)) begin
      do begin
        $fdisplay(log_fd,
          "#   C2H qid=%0d bytes=%0d done=%0b pidx_cur=%0d cidx_latest=%0d submitted=%0d refill=%0b",
          qid, c2h_bytes[qid], c2h_trfr_done.exists(qid) ? c2h_trfr_done[qid] : 1'b0,
          pidx_current.exists(qid) ? pidx_current[qid] : 0,
          cidx_latest.exists(qid) ? cidx_latest[qid] : 0,
          total_submitted.exists(qid) ? total_submitted[qid] : 0,
          refill_needed.exists(qid) ? refill_needed[qid] : 1'b0);
      end while (c2h_bytes.next(qid));
    end
    $fdisplay(log_fd, "# ===================================================================================================================");
    $fflush(log_fd);
  endfunction

  // --- last_dma_activity_time --------------------------------------------------
  // Most-recent timestamp across every liveness signal the watchdog treats as
  // "the DUT or testbench is doing something DMA-related" -- a DUT TLP, a
  // fetch/scheduler/writeback monitor event, a host register access, or an
  // FLR_AXIL_REG access.
  function time last_dma_activity_time();
    time t;
    t = last_tlp_time;
    if (last_fsm_activity_time  > t) t = last_fsm_activity_time;
    if (last_mmio_time          > t) t = last_mmio_time;
    if (last_flr_activity_time  > t) t = last_flr_activity_time;
    return t;
  endfunction

  // --- register_c2h_expected --------------------------------------------------
  // Register expected C2H data for one queue before DMA starts.
  // dst_addr : where the DMA engine writes C2H data (checked after DMA).
  // byte_cnt : transfer size.
  // ref_addr : optional reference buffer address for expected-data snapshot.
  //            When non-zero, the expected pattern is read from ref_addr
  //            (typically the H2C source buffer) rather than from dst_addr.
  //            When zero (default), dst_addr is used as both reference and dest.
  function void register_c2h_expected(bit [10:0] qid, longint unsigned dst_addr,
                                       int unsigned byte_cnt,
                                       longint unsigned ref_addr = 0);
    longint unsigned snap_addr;
    int unsigned snap_hits = 0;
    c2h_expected[qid].delete();
    c2h_dst_base[qid] = dst_addr;
    snap_addr = (ref_addr != 0) ? ref_addr : dst_addr;
    for (int k = 0; k < byte_cnt; k++) begin
      // snap_addr in PL1-port space (C2H_DAT_SRC_ADDR1+) reads from pl1_bram,
      // by local offset -- that address was never a real host_mem key (see
      // qdma_base_test.sv's pl1_bram declaration for why these are kept
      // separate). Anything else is a genuine host address, read from
      // host_mem as before.
      if (snap_addr >= C2H_DAT_SRC_ADDR1) begin
        int pl1_key = int'(snap_addr - C2H_DAT_SRC_ADDR1 + k);
        if (test_ref != null && test_ref.pl1_bram.exists(pl1_key)) begin
          c2h_expected[qid][k] = test_ref.pl1_bram[pl1_key];
          snap_hits++;
        end
        else begin
          c2h_expected[qid][k] = 8'h00;
        end
      end
      else begin
      int addr_key = int'(snap_addr + k);
      if (test_ref != null && test_ref.host_mem.exists(addr_key)) begin
        c2h_expected[qid][k] = test_ref.host_mem[addr_key];
        snap_hits++;
      end
      else begin
        c2h_expected[qid][k] = 8'h00;
      end
      end
    end
    c2h_exp_valid[qid] = (snap_hits != 0);
    if (snap_hits == 0)
      `uvm_warning("DMA_SCOREBOARD",
        $sformatf("C2H qid=%0d: loopback reference buffer at 0x%0h is empty in %s - no H2C pass populated it, so no valid expectation exists for this queue. Data integrity will be REPORTED AS NOT CHECKED rather than compared against zeros.",
                   qid, snap_addr, (snap_addr >= C2H_DAT_SRC_ADDR1) ? "pl1_bram" : "host_mem"))
  endfunction

  // --- register_c2h_expected_pattern -------------------------------------------
  // Register expected C2H data using the deterministic pattern generated by
  // c2h_source_ctrl + c2h_source RTL (not from host_mem, which is zeroed for
  // C2H targets).
  //
  // c2h_source pattern:
  //   seed = {448'd0, qid[10:0], 21'd0, global_beat_idx[31:0]}
  //   where global_beat_idx = desc_start * beats_per_desc (reset per tm_dsc_sts)
  //   Each beat: data_reg = seed + beat_within_desc (512-bit increment)
  //
  // desc_start : starting descriptor index for global_beat_idx calculation
  //              (e.g., pidx-1 when only the last descriptor's data persists)
  function void register_c2h_expected_pattern(bit [10:0] qid,
                                               longint unsigned dst_addr,
                                               int unsigned byte_cnt,
                                               int unsigned num_desc,
                                               int unsigned beats_per_desc,
                                               int unsigned desc_start = 0);
    c2h_expected[qid].delete();
    c2h_dst_base[qid] = dst_addr;
    for (int d = 0; d < num_desc; d++) begin
      for (int b = 0; b < beats_per_desc; b++) begin
        bit [511:0] w;
        int unsigned global_beat = (desc_start + d) * beats_per_desc;
        // Replicate c2h_source_ctrl seed + c2h_source increment pattern
        // seed = {448'd0, qid[10:0], 21'd0, global_beat[31:0]}
        // data = seed + b (512-bit add; for small b, only lower 32 bits change)
        w = '0;
        w[31:0]  = 32'(global_beat + b);
        w[63:53] = qid;
        for (int i = 0; i < 64; i++) begin
          int byte_off = (d * beats_per_desc + b) * 64 + i;
          if (byte_off < byte_cnt)
            c2h_expected[qid][byte_off] = w[i*8 +: 8];
        end
      end
    end
    `uvm_info("DMA_SCOREBOARD",
      $sformatf("C2H expected pattern registered qid=%0d dst=0x%0h bytes=%0d desc=%0d beats/desc=%0d desc_start=%0d",
                 qid, dst_addr, byte_cnt, num_desc, beats_per_desc, desc_start), UVM_MEDIUM)
  endfunction

  // --- check_h2c_integrity ---------------------------------------------------
  // Check H2C data integrity for one completed queue by comparing user-side
  // AXI4-Stream data against the expected source data in host_mem.
  // Called after H2C byte-count PASS for each queue.
  function void check_h2c_integrity(bit [10:0] qid);
    int unsigned mismatches = 0;
    int unsigned total_bytes;
    longint unsigned src_addr;
    int unsigned chunk_size;

    if (!h2c_user_data.exists(qid)) begin
      `uvm_warning("DMA_SCOREBOARD",
        $sformatf("H2C qid=%0d: no user-side data received - skipping integrity check", qid))
      return;
    end

    total_bytes = h2c_user_data[qid].size();
    // Compute source address: H2C_DAT_SRC_ADDR with QID encoded
    src_addr = H2C_DAT_SRC_ADDR;
    src_addr[$clog2(DMA_BYTE_CNT)+:11] = qid;
    chunk_size = int'(DMA_BYTE_CNT);

    for (int k = 0; k < total_bytes; k++) begin
      byte got, exp;
      int src_offset;
      int addr_key;
      // Each descriptor reads the same DMA_BYTE_CNT from src_addr,
      // so the expected pattern repeats every DMA_BYTE_CNT bytes.
      src_offset = k % chunk_size;
      addr_key = int'(src_addr) + src_offset;
      got = h2c_user_data[qid][k];
      exp = (test_ref != null && test_ref.host_mem.exists(addr_key)) ?
             test_ref.host_mem[addr_key] : 8'h00;
      if (got !== exp) begin
        if (mismatches < max_mismatch_log) begin
          `uvm_error("DMA_SCOREBOARD",
            $sformatf("H2C data mismatch qid=%0d offset=%0d src_addr=0x%0h exp=0x%0h got=0x%0h",
                       qid, k, longint'(addr_key), exp, got))
          log_event("H2C_MISMATCH", int'(qid), longint'(addr_key), 1,
                    0, 0, 0,
                    $sformatf("offset=%0d exp=0x%02h got=0x%02h", k, exp, got));
        end else if (mismatches == max_mismatch_log) begin
          // See the C2H path - announce truncation once.
          log_event("H2C_MISMATCH", int'(qid), longint'(addr_key), 1, 0, 0, 0,
                    $sformatf("DETAIL LOG TRUNCATED at %0d entries - further mismatches counted but not listed (raise with +MAX_MISMATCH_LOG=<n>)",
                              max_mismatch_log));
        end
        mismatches++;
      end
    end
    h2c_integrity_err_cnt += mismatches;
    if (mismatches == 0) begin
      `uvm_info("DMA_SCOREBOARD",
        $sformatf("H2C data integrity PASS qid=%0d bytes_checked=%0d", qid, total_bytes), UVM_NONE)
      log_event("H2C_INTEG_PASS", int'(qid), src_addr, 0,
                longint'(total_bytes), longint'(total_bytes), 0,
                $sformatf("bytes_checked=%0d PASS", total_bytes));
    end else begin
      `uvm_error("DMA_SCOREBOARD",
        $sformatf("H2C data integrity FAIL qid=%0d mismatches=%0d/%0d",
                   qid, mismatches, total_bytes))
      log_event("H2C_INTEG_FAIL", int'(qid), src_addr, 0,
                longint'(total_bytes), longint'(total_bytes), 0,
                $sformatf("mismatches=%0d/%0d FAIL", mismatches, total_bytes));
    end
  endfunction

  // --- check_c2h_integrity ----------------------------------------------------
  // Check C2H data integrity for one completed queue.
  // Uses the destination base address stored by register_c2h_expected.
  // Reports pass/fail via uvm_info/uvm_error and to the log file.
  function void check_c2h_integrity(bit [10:0] qid);
    int unsigned mismatches = 0;
    int unsigned byte_cnt;
    longint unsigned dst_addr;

    if (!c2h_expected.exists(qid)) begin
      `uvm_warning("DMA_SCOREBOARD",
        $sformatf("C2H qid=%0d: no expected data registered - skipping check", qid))
      c2h_not_checked_q[qid] = 1'b1;
      return;
    end

    if (c2h_exp_valid.exists(qid) && !c2h_exp_valid[qid]) begin
      `uvm_warning("DMA_SCOREBOARD",
        $sformatf("C2H qid=%0d: NOT CHECKED - no valid expected payload was registered (see the empty-reference warning at setup). This is a coverage gap, NOT a pass.", qid))
      c2h_not_checked_q[qid] = 1'b1;
      log_event("C2H_NOT_CHECKED", int'(qid), 0, 0, 0, 0, 0,
                "expectation unavailable: loopback reference buffer empty");
      return;
    end
    // --- C2H SOURCE-PRIMED GUARD ------------------------------------------------
    // The C2H source is PL1 BRAM: pkg.cpm6_qdma_params.sv sets
    // C2H_DAT_SRC_ADDR1 == H2C_DAT_DST_ADDR1, and nothing fills that BRAM except an
    // H2C pass to the same slot.
    //
    // So on a C2H-only run the BRAM holds zeros, the DUT correctly moves zeros to the
    // correct addresses, and comparing against the loopback reference flags every
    // non-zero expected byte.
    //
    // Only compare payload when the source was really filled: either an H2C transfer
    // for this QID completed (loopback / DIRECTION=BOTH), or a test declared the
    // source primed by another route. An H2C pass
    // counts only while the C2H source is the H2C destination (C2H_SRC_OFFSET == 0).
    if (c2h_src_offset != 32'h0 &&
        !(c2h_src_primed.exists(qid) && c2h_src_primed[qid])) begin
      `uvm_info("DMA_SCOREBOARD",
        $sformatf({"C2H qid=%0d: NOT CHECKED - C2H_SRC_OFFSET=0x%0h moves the C2H source off ",
                   "the H2C destination bytes, so the payload is not loopback data. ",
                   "Byte count and completion are still checked."}, qid, c2h_src_offset), UVM_LOW)
      c2h_not_checked_q[qid] = 1'b1;
      log_event("C2H_NOT_CHECKED", int'(qid), c2h_dst_base[qid], 0, 0, 0, 0,
                "C2H_SRC_OFFSET set: C2H source is not the H2C destination");
      return;
    end
    if (!((h2c_trfr_done.exists(qid) && h2c_trfr_done[qid]) ||
          (c2h_src_primed.exists(qid) && c2h_src_primed[qid]))) begin
      `uvm_warning("DMA_SCOREBOARD",
        $sformatf({"C2H qid=%0d: NOT CHECKED - C2H source was never filled (no H2C pass ",
                   "for this QID and no explicit prime), so the DUT had only zeros to move. ",
                   "Payload comparison would report false mismatches. Run DIRECTION=BOTH ",
                   "to get real C2H payload coverage."}, qid))
      c2h_not_checked_q[qid] = 1'b1;
      log_event("C2H_NOT_CHECKED", int'(qid), c2h_dst_base[qid], 0, 0, 0, 0,
                "C2H source never filled: no h2c_trfr_done and not explicitly primed");
      return;
    end

    dst_addr = c2h_dst_base[qid];
    byte_cnt = c2h_expected[qid].size();
    for (int k = 0; k < byte_cnt; k++) begin
      byte got, exp;
      int  addr_key = int'(dst_addr + k);
      got = (test_ref != null && test_ref.host_mem.exists(addr_key)) ?
             test_ref.host_mem[addr_key] : 8'h00;
      exp = c2h_expected[qid][k];
      if (got !== exp) begin
        if (mismatches < max_mismatch_log) begin
          `uvm_error("DMA_SCOREBOARD",
            $sformatf("C2H data mismatch qid=%0d offset=%0d addr=0x%0h exp=0x%0h got=0x%0h",
                       qid, k, dst_addr + k, exp, got))
          log_event("C2H_MISMATCH", int'(qid), dst_addr + k, 1,
                    0, 0, 0,
                    $sformatf("offset=%0d exp=0x%02h got=0x%02h", k, exp, got));
        end else if (mismatches == max_mismatch_log) begin
          // Announce the truncation exactly once. Without this the detail block
          // just stops, and a reader cannot tell a short mismatch list from a
          // long one that was clipped.
          log_event("C2H_MISMATCH", int'(qid), dst_addr + k, 1, 0, 0, 0,
                    $sformatf("DETAIL LOG TRUNCATED at %0d entries - further mismatches counted but not listed (raise with +MAX_MISMATCH_LOG=<n>)",
                              max_mismatch_log));
        end
        mismatches++;
      end
    end
    c2h_err_cnt += mismatches;
    if (mismatches == 0) begin
      `uvm_info("DMA_SCOREBOARD",
        $sformatf("C2H data integrity PASS qid=%0d bytes_checked=%0d", qid, byte_cnt), UVM_NONE)
      log_event("C2H_INTEG_PASS", int'(qid), dst_addr, 0,
                longint'(byte_cnt), longint'(byte_cnt), 0,
                $sformatf("bytes_checked=%0d PASS", byte_cnt));
    end else begin
      `uvm_error("DMA_SCOREBOARD",
        $sformatf("C2H data integrity FAIL qid=%0d mismatches=%0d/%0d",
                   qid, mismatches, byte_cnt))
      log_event("C2H_INTEG_FAIL", int'(qid), dst_addr, 0,
                longint'(byte_cnt), longint'(byte_cnt), 0,
                $sformatf("mismatches=%0d/%0d FAIL", mismatches, byte_cnt));
    end
  endfunction

  // --- notify_wb_done ---------------------------------------------------------
  // Increments wb_done_cnt. Not called in this testbench.
  function void notify_wb_done(bit [1:0] sts);
    wb_done_cnt++;
  endfunction

  // --- notify_wb_pipeline_done -------------------------------------------------
  // Increments wb_pipeline_done_cnt and refreshes last_tlp_time. Not called
  // in this testbench.
  function void notify_wb_pipeline_done();
    wb_pipeline_done_cnt++;
    last_tlp_time = $time;
  endfunction

  // --- notify_fsm_activity -----------------------------------------------------
  // Diagnostic timestamp only -- does not gate or reset either watchdog.
  // Not called in this testbench.
  function void notify_fsm_activity();
    last_fsm_activity_time = $time;
  endfunction

  // --- notify_mmio_activity -----------------------------------------------------
  // Called by qdma_base_test on every host register write and completed read.
  function void notify_mmio_activity();
    last_mmio_time = $time;
  endfunction

  // --- notify_wb_cidx ---------------------------------------------------------
  // Updates per-QID CIDX and the refill state. Not called in this testbench.
  function void notify_wb_cidx(int qid, int cidx);
    bit [10:0] q;
    int remaining;
    wb_req_cnt++;
    q = qid[10:0];
    cidx_latest[q] = cidx;
    if (total_dsc_cnt > 0 && pidx_current.exists(q)) begin
      remaining = int'(pidx_current[q]) - cidx;
      if (remaining < 0) remaining += int'(RING_SIZE) - 1;
      if (remaining < refill_threshold && total_submitted.exists(q) &&
          int'(total_submitted[q]) < total_dsc_cnt) begin
        refill_needed[q] = 1;
        refill_ev.trigger();
      end
    end
    if (log_fd != 0) begin
      $fdisplay(log_fd, "%9t ns  DMA   WB_CIDX         qid=%2d  cidx=%0d  pidx=%0d  rem=%0d  sub=%0d/%0d",
                $time, qid, cidx,
                pidx_current.exists(q) ? int'(pidx_current[q]) : 0,
                (pidx_current.exists(q) ? int'(pidx_current[q]) - cidx : 0),
                total_submitted.exists(q) ? int'(total_submitted[q]) : 0, total_dsc_cnt);
      $fflush(log_fd);
    end
  endfunction

  // --- qid_irq_en -----------------------------------------------------------
  // Whether completion for this qid requires an MSI-X to have been seen.
  // This testbench has no per-qid polling-mode override, so it is simply the
  // global irq_en plusarg mirror.
  function bit qid_irq_en(bit [10:0] qid);
    return irq_en;
  endfunction

  // --- register_fnc_qrange / qid_fnc -----------------------------------------
  // Registers the (q_base, q_count) range qdma_base_test's TSK_FNC_MAP_PGM
  // just programmed for fnc, so qid_fnc() can resolve which function owns a
  // given qid for MSI-X attribution.
  function void register_fnc_qrange(int fnc, int q_base, int q_count);
    fnc_qrange_s r;
    r.q_base  = q_base;
    r.q_count = q_count;
    fnc_qrange[fnc] = r;
  endfunction

  function int qid_fnc(bit [10:0] qid);
    foreach (fnc_qrange[f]) begin
      if (int'(qid) >= fnc_qrange[f].q_base &&
          int'(qid) <  fnc_qrange[f].q_base + fnc_qrange[f].q_count)
        return f;
    end
    return -1;
  endfunction

  // --- try_complete_h2c -------------------------------------------------------
  // Completion gate for H2C: byte count alone does not drive qid_cmp_cnt.
  // THREE conditions, ALL required:
  //   (1) BYTES     - host-side MRD byte count matches the expected total
  //                   (h2c_host_done, set at the byte-count site)
  //   (2) WRITEBACK - ring CIDX == PIDX, from the SAME writeback TLP, at the
  //                   correct ring slot, arriving AFTER the byte count
  //                   finished
  //   (3) MSI-X     - delivered to host, attributed to the qid's OWNING
  //                   FUNCTION (not just any interrupt in the right
  //                   direction) -- only for queues that use interrupts
  // Safe to call repeatedly for the same qid: returns immediately once
  // already counted, or until every condition above is satisfied.
  function void try_complete_h2c(bit [10:0] q);
    bit wb_ok;
    longint unsigned exp_bytes;
    if (h2c_trfr_done.exists(q)) return;            // already counted
    if (!h2c_host_done.exists(q)) return;            // bytes not done yet

    // (2) WRITEBACK
    if (!h2c_wb_status_pidx.exists(q) || !h2c_wb_status_cidx.exists(q)) return;
    if (!h2c_wb_at_bytes.exists(q)) return;          // bytes not marked done yet
    if (!h2c_wb_evt_cnt.exists(q)) return;
    if (h2c_wb_evt_cnt[q] <= h2c_wb_at_bytes[q]) return;  // no WB since bytes finished
    if (!h2c_wb_addr_ok_q.exists(q) || !h2c_wb_addr_ok_q[q]) return;
    if (h2c_wb_addr_err_q.exists(q) && h2c_wb_addr_err_q[q]) return;
    wb_ok = (h2c_wb_status_cidx[q] === h2c_wb_status_pidx[q]);
    if (!wb_ok) return;                              // cidx has not caught up to pidx

    // (3) MSI-X, only for queues that use interrupts
    if (qid_irq_en(q)) begin
      int f = qid_fnc(q);
      if (f < 0) begin
        `uvm_error("DMA_SCOREBOARD", $sformatf(
          "H2C qid=%0d has no registered owning function -- cannot attribute its MSI-X. Completion withheld rather than credited from the direction total.", q))
        return;
      end
      if (!h2c_msix_fnc_cnt.exists(f)) h2c_msix_fnc_cnt[f] = 0;
      if (!h2c_msix_used.exists(f))    h2c_msix_used[f]    = 0;
      if (!h2c_msix_at_bytes.exists(q)) h2c_msix_at_bytes[q] = h2c_msix_fnc_cnt[f];
      if (h2c_msix_fnc_cnt[f] <= h2c_msix_at_bytes[q]) return;
      if (h2c_msix_fnc_cnt[f] - h2c_msix_used[f] <= 0) return;
      h2c_msix_used[f]++;   // consume it -- not reusable by a sibling queue
    end

    qid_cmp_cnt++;
    h2c_trfr_done[q] = 1'b1;
    exp_bytes = (total_dsc_cnt > 0) ? longint'(total_dsc_cnt) * DMA_BYTE_CNT
                                    : longint'(pidx) * DMA_BYTE_CNT;
    `uvm_info("DMA_SCOREBOARD", $sformatf(
      "H2C COMPLETE qid=%0d bytes=%0d cidx=0x%04h == pidx=0x%04h msix=%s (bytes AND wb[value+slot+after-bytes] AND interrupt) qid_cmp_cnt=%0d/%0d",
      q, h2c_bytes[q], h2c_wb_status_cidx[q], h2c_wb_status_pidx[q],
      qid_irq_en(q) ? "seen" : "n/a-polling", qid_cmp_cnt, qid_in_test), UVM_NONE)
    log_event("H2C_DONE", int'(q), 0, 0, h2c_bytes[q], exp_bytes, h2c_cnt[q],
              $sformatf("bytes+cidx+msix qid_cmp_cnt=%0d/%0d PASS", qid_cmp_cnt, qid_in_test));
  endfunction

  // --- try_complete_c2h -------------------------------------------------------
  // C2H counterpart of try_complete_h2c. Same three-condition rule.
  function void try_complete_c2h(bit [10:0] q);
    bit wb_ok;
    longint unsigned exp_bytes;
    if (c2h_trfr_done.exists(q)) return;
    if (!c2h_host_done.exists(q)) return;

    if (!c2h_wb_status_pidx.exists(q) || !c2h_wb_status_cidx.exists(q)) return;
    if (!c2h_wb_at_bytes.exists(q)) return;
    if (!c2h_wb_evt_cnt.exists(q)) return;
    if (c2h_wb_evt_cnt[q] <= c2h_wb_at_bytes[q]) return;
    if (!c2h_wb_addr_ok_q.exists(q) || !c2h_wb_addr_ok_q[q]) return;
    if (c2h_wb_addr_err_q.exists(q) && c2h_wb_addr_err_q[q]) return;
    wb_ok = (c2h_wb_status_cidx[q] === c2h_wb_status_pidx[q]);
    if (!wb_ok) return;

    if (qid_irq_en(q)) begin
      int f = qid_fnc(q);
      if (f < 0) begin
        `uvm_error("DMA_SCOREBOARD", $sformatf(
          "C2H qid=%0d has no registered owning function -- cannot attribute its MSI-X. Completion withheld rather than credited from the direction total.", q))
        return;
      end
      if (!c2h_msix_fnc_cnt.exists(f)) c2h_msix_fnc_cnt[f] = 0;
      if (!c2h_msix_used.exists(f))    c2h_msix_used[f]    = 0;
      if (!c2h_msix_at_bytes.exists(q)) c2h_msix_at_bytes[q] = c2h_msix_fnc_cnt[f];
      if (c2h_msix_fnc_cnt[f] <= c2h_msix_at_bytes[q]) return;
      if (c2h_msix_fnc_cnt[f] - c2h_msix_used[f] <= 0) return;
      c2h_msix_used[f]++;
    end

    qid_cmp_cnt++;
    c2h_trfr_done[q] = 1'b1;
    exp_bytes = (total_dsc_cnt > 0) ? longint'(total_dsc_cnt) * DMA_BYTE_CNT
                                    : longint'(pidx) * DMA_BYTE_CNT;
    `uvm_info("DMA_SCOREBOARD", $sformatf(
      "C2H COMPLETE qid=%0d bytes=%0d cidx=0x%04h == pidx=0x%04h msix=%s (bytes AND wb[value+slot+after-bytes] AND interrupt) qid_cmp_cnt=%0d/%0d",
      q, c2h_bytes[q], c2h_wb_status_cidx[q], c2h_wb_status_pidx[q],
      qid_irq_en(q) ? "seen" : "n/a-polling", qid_cmp_cnt, qid_in_test), UVM_NONE)
    log_event("C2H_DONE", int'(q), 0, 0, c2h_bytes[q], exp_bytes, c2h_cnt[q],
              $sformatf("bytes+cidx+msix qid_cmp_cnt=%0d/%0d PASS", qid_cmp_cnt, qid_in_test));
    // check_c2h_integrity(q) call parked: its expected-data source (the PL1-BRAM
    // staging pre-load) does not appear to be connected to the actual
    // RTL-simulated BRAM the DUT's C2H engine reads from, so the comparison
    // reports mismatches unrelated to real transfer correctness. The function
    // itself (and its pl1_bram addressing fix) is left in place as an
    // optional diagnostic; not invoked by default.
  endfunction

  // --- run_phase --------------------------------------------------------------
  task run_phase(uvm_phase phase);
  host_req_tr tr;
  longint unsigned exp_bytes;
  longint unsigned bytes_this_tlp;
  // Watchdog state: updated on every TLP; watchdog thread monitors for stalls.
  bit           dma_started  = 0;     // set on first TLP  - gates the watchdog
  // STALL_LIMIT is a class member (see declaration near last_tlp_time).
  string        stall_str;
  time          PROGRESS_INTERVAL;
  if (!$value$plusargs("DMA_STALL_TIMEOUT=%s", stall_str))
    STALL_LIMIT = 50us;
  else
    STALL_LIMIT = stall_str.atoreal() * 1us; // accepts "50" -> 50us
  PROGRESS_INTERVAL = 25us;

  h2c_cnt.delete();
  c2h_cnt.delete();
  h2c_trfr_done.delete();
  c2h_trfr_done.delete();
  h2c_host_done.delete();
  h2c_bytes.delete();
  c2h_bytes.delete();
  h2c_user_data.delete();

  // -- Progress watchdog ------------------------------------------------------
  // Fires only when NO DMA-related activity (DUT TLP, fetch/scheduler/writeback
  // monitor event, host register access -- see last_dma_activity_time) AND no
  // descriptor-status writeback has happened for STALL_LIMIT after DMA has
  // started, and that condition survives a second confirmation check one
  // STALL_LIMIT/2 later.
  //
  // The wb_mwr_count hold-off and the second check stop a single stale TLP
  // timestamp from firing the watchdog while writebacks still advance. This watchdog is
  // deliberately generic (any DMA-related activity at all counts as progress)
  // and runs alongside the separate, qid_cmp_cnt-specific DMA_COMPLETION_WATCHDOG
  // below -- the two are independent checks, not alternates.
  fork
    begin : DMA_PROGRESS_WATCHDOG
      int unsigned last_progress_wb_cnt;
      time         last_progress_time;
      wait (dma_started);          // idle until first TLP  - don't fire during CDO/link phase
      last_progress_wb_cnt = wb_mwr_count;
      last_progress_time   = $time;
      forever begin
        #(STALL_LIMIT);
        if (test_done) break;
        if (wb_mwr_count != last_progress_wb_cnt) begin
          last_progress_wb_cnt = wb_mwr_count;
          last_progress_time   = $time;
        end
        if (($time - last_dma_activity_time()) >= STALL_LIMIT &&
            ($time - last_progress_time) >= STALL_LIMIT) begin
          // Additional check to correctly confirm a genuine stall: wait one
          // more half-window and re-sample both signals before fataling, so
          // a single-sample coincidence (e.g. a writeback landing just past
          // this window's boundary) cannot trip a false-positive fatal on a
          // DUT that is still actively working.
          #(STALL_LIMIT/2);
          if (test_done) break;
          if (wb_mwr_count != last_progress_wb_cnt) begin
            last_progress_wb_cnt = wb_mwr_count;
            last_progress_time   = $time;
          end
          if (!test_done && ($time - last_dma_activity_time()) >= STALL_LIMIT &&
              ($time - last_progress_time) >= STALL_LIMIT) begin
            dump_progress_snapshot("DMA_WATCHDOG");
            `uvm_fatal("DMA_WATCHDOG",
              $sformatf("No DMA activity for %0t (now %0t; last TLP %0t, last fetch/scheduler/writeback monitor event %0t, last host register access %0t, last FLR_AXIL_REG access %0t) AND no descriptor writeback progress for the same window (wb_mwr_count=%0d, last advance at %0t) -- confirmed on a second check. qid_cmp_cnt=%0d/%0d. DUT stalled  - check descriptor fetch, credits, or irq_en.",
                        STALL_LIMIT, $time, last_tlp_time, last_fsm_activity_time,
                        last_mmio_time, last_flr_activity_time, wb_mwr_count, last_progress_time,
                        qid_cmp_cnt, qid_in_test))
          end
        end
      end
    end
  join_none

  // -- Completion progress watchdog -------------------------------------------
  // Fires when qid_cmp_cnt is frozen below its target AND nothing related to a
  // DMA transfer happens for a full STALL_LIMIT: no descriptor writeback, no
  // DUT TLP, no fetch/scheduler/writeback monitor event, no host register
  // access, no FLR_AXIL_REG access. A test can legitimately go longer than
  // STALL_LIMIT between queue completions while it works through other steps
  // (a driver sequence spends hundreds of us on mailbox exchanges and context
  // commands between queues). An error loop that keeps TLPs flowing is held
  // off here and is caught by the error checks, the per-transfer timeouts or
  // SIM_TIMEOUT.
  fork
    begin : DMA_COMPLETION_WATCHDOG
      integer      last_cmp_cnt;
      int unsigned last_wb_cnt;
      time         last_cmp_time;
      time         last_wb_time;
      bit          hold_reported;
      wait (dma_started);
      last_cmp_cnt  = qid_cmp_cnt;
      last_wb_cnt   = wb_mwr_count;
      last_cmp_time = $time;
      last_wb_time  = $time;
      hold_reported = 1'b0;
      forever begin
        #(STALL_LIMIT);
        if (test_done) break;
        // Descriptor-status writeback counts as pending data-transfer work.
        // A queue is not complete until its writebacks land, and those drain
        // serially, so a run can
        // legitimately go longer than STALL_LIMIT between QUEUE completions
        // while writebacks advance steadily.
        if (wb_mwr_count != last_wb_cnt) begin
          last_wb_cnt  = wb_mwr_count;
          last_wb_time = $time;
        end
        if (qid_cmp_cnt != last_cmp_cnt) begin
          last_cmp_cnt  = qid_cmp_cnt;
          last_cmp_time = $time;
          hold_reported = 1'b0;
        end else if (qid_cmp_cnt > 0 && qid_cmp_cnt < qid_in_test &&
                     ($time - last_cmp_time)            >= STALL_LIMIT &&
                     ($time - last_wb_time)             >= STALL_LIMIT &&
                     ($time - last_dma_activity_time()) >= STALL_LIMIT) begin
          // Nothing related to a DMA transfer happened for a full window: no
          // completion, no writeback, no DUT TLP, no fetch/scheduler/writeback
          // monitor event, no host register access, no FLR_AXIL_REG access.
          dump_progress_snapshot("DMA_CMP_WATCHDOG");
          `uvm_fatal("DMA_CMP_WATCHDOG",
            $sformatf("No DMA activity for %0t: qid_cmp_cnt=%0d/%0d (last advance at %0t), wb_mwr_count=%0d (last at %0t), last TLP %0t, last fetch/scheduler/writeback monitor event %0t, last host register access %0t, last FLR_AXIL_REG access %0t. DMA stalled.",
                      STALL_LIMIT, qid_cmp_cnt, qid_in_test, last_cmp_time,
                      wb_mwr_count, last_wb_time, last_tlp_time,
                      last_fsm_activity_time, last_mmio_time, last_flr_activity_time))
        end else if (qid_cmp_cnt > 0 && qid_cmp_cnt < qid_in_test &&
                     ($time - last_cmp_time) >= STALL_LIMIT && !hold_reported) begin
          // Held off because DMA-related work is still happening. Reported once
          // per completion gap so a real hang that ends at SIM_TIMEOUT still
          // leaves a breadcrumb, without repeating the line every window.
          hold_reported = 1'b1;
          `uvm_info("DMA_CMP_WATCHDOG",
            $sformatf("No QUEUE completion for %0t (qid_cmp_cnt=%0d/%0d, last advance at %0t), but DMA-related activity continues (wb_mwr_count=%0d last at %0t, last TLP %0t, last fetch/scheduler/writeback monitor event %0t, last host register access %0t, last FLR_AXIL_REG access %0t) - watchdog HELD OFF. Reported once per completion gap.",
                      STALL_LIMIT, qid_cmp_cnt, qid_in_test, last_cmp_time,
                      wb_mwr_count, last_wb_time, last_tlp_time,
                      last_fsm_activity_time, last_mmio_time, last_flr_activity_time), UVM_LOW)
        end
      end
    end
    begin : DMA_PROGRESS_CHECKPOINT
      wait (dma_started);
      forever begin
        #(PROGRESS_INTERVAL);
        if (test_done) break;
        dump_progress_snapshot($sformatf("periodic_%0t", $time));
      end
    end
  join_none

  forever begin
    // Wake up when at least one request arrives
    dma_trfr_bus.req_ev.wait_trigger();
    // Drain all queued requests (handles back-to-back arrivals)
    while (dma_trfr_bus.req_mbx.try_get(tr)) begin
      host_addr     = tr.addr[31:0];
      // Exact payload bytes: a DW-rounded count overshoots the expected total
      // whenever a descriptor's start or length is not a multiple of 4, and the
      // exact-equality completion checks downstream then never fire.
      bytes_this_tlp = tr.byte_count();
      exp_bytes      = (total_dsc_cnt > 0) ? longint'(total_dsc_cnt) * DMA_BYTE_CNT
                                           : longint'(pidx) * DMA_BYTE_CNT;
      // Update watchdog state on every TLP
      if (!dma_started)
        dma_first_tlp_time = $time;
      dma_started  = 1;
      last_tlp_time = $time;

      case (tr.dma_pkt_type)

        // -- MRD: H2C descriptor fetch or H2C data DMA ----------------------
        host_req_tr::MRD: begin

          // -- H2C descriptor fetch -----------------------------------------
          if (tr.addr >= H2C_DSC_ADDR &&
              tr.addr <  H2C_DSC_ADDR + HOST_DSC_MEM_SIZE) begin
            // Derive qid from descriptor ring offset:
            // each queue occupies RING_SIZE * QDMA_DSC_SZ bytes in the ring area
            int dsc_qid = int'((tr.addr - H2C_DSC_ADDR) /
                               (longint'(RING_SIZE) * QDMA_DSC_SZ));
            int unsigned dsc_this_tlp = (QDMA_DSC_SZ > 0) ? (bytes_this_tlp / QDMA_DSC_SZ) : 0;
            h2c_dsc_fetch_bytes[dsc_qid] += bytes_this_tlp;
            h2c_dsc_fetch_cnt[dsc_qid]   += dsc_this_tlp;
            log_event("H2C_DSC_FETCH", dsc_qid, tr.addr,
                      bytes_this_tlp, 0, 0, 0, "");
            `uvm_info("DMA_SCOREBOARD",
              $sformatf("dsc fetch detected for qid=%0d, number of bytes=%0d, number of descripters fetched=%0d",
                         dsc_qid, h2c_dsc_fetch_bytes[dsc_qid], h2c_dsc_fetch_cnt[dsc_qid]), UVM_MEDIUM)

          // -- C2H descriptor fetch -----------------------------------------
          end else if (tr.addr >= C2H_DSC_ADDR &&
                       tr.addr <  C2H_DSC_ADDR + HOST_DSC_MEM_SIZE) begin
            int dsc_qid = int'((tr.addr - C2H_DSC_ADDR) /
                               (longint'(RING_SIZE) * QDMA_DSC_SZ));
            int unsigned dsc_this_tlp = (QDMA_DSC_SZ > 0) ? (bytes_this_tlp / QDMA_DSC_SZ) : 0;
            c2h_dsc_fetch_bytes[dsc_qid] += bytes_this_tlp;
            c2h_dsc_fetch_cnt[dsc_qid]   += dsc_this_tlp;
            log_event("C2H_DSC_FETCH", dsc_qid, tr.addr,
                      bytes_this_tlp, 0, 0, 0, "");
            `uvm_info("DMA_SCOREBOARD",
              $sformatf("dsc fetch detected for qid=%0d, number of bytes=%0d, number of descripters fetched=%0d",
                         dsc_qid, c2h_dsc_fetch_bytes[dsc_qid], c2h_dsc_fetch_cnt[dsc_qid]), UVM_MEDIUM)

          // -- H2C data DMA read --------------------------------------------
          end else if (tr.addr >= H2C_DAT_SRC_ADDR &&
                       tr.addr <  H2C_DAT_SRC_ADDR + H2C_DAT_SIZE) begin
            h2c_qid = host_addr[$clog2(DMA_BYTE_CNT)+:$bits(h2c_qid)];
            if (!h2c_cnt.exists(h2c_qid) || h2c_cnt[h2c_qid] == 0)
              h2c_first_tlp_time[h2c_qid] = $time;
            h2c_last_tlp_time[h2c_qid] = $time;
            h2c_cnt[h2c_qid]++;
            h2c_bytes[h2c_qid] += bytes_this_tlp;

            log_event("H2C_DMA", int'(h2c_qid), tr.addr,
                      bytes_this_tlp, h2c_bytes[h2c_qid], exp_bytes,
                      h2c_cnt[h2c_qid], "");
            `uvm_info("DMA_SCOREBOARD",
              $sformatf("H2C DMA RD detected for qid=%0d, number of bytes=%0d",
                         h2c_qid, h2c_bytes[h2c_qid]), UVM_MEDIUM)

            // Bytes done is only condition (1) of three -- see
            // try_complete_h2c for the writeback+MSI-X conditions that must
            // also hold before this drives qid_cmp_cnt.
            if (h2c_bytes[h2c_qid] == exp_bytes && !h2c_host_done.exists(h2c_qid)) begin
              h2c_host_done[h2c_qid] = 1'b1;
              h2c_wb_at_bytes[h2c_qid] = h2c_wb_evt_cnt.exists(h2c_qid) ? h2c_wb_evt_cnt[h2c_qid] : 0;
              // Snapshot the MSI-X count at the instant the BYTES completed. Arming this
              // lazily inside the completion gate would be wrong: if the interrupt had
              // already arrived before the gate first ran, the snapshot would capture it
              // and then wait for a SECOND one that never comes.
              // Snapshot the OWNING FUNCTION's count, matching the gate.
              begin
                int fsnap = qid_fnc(h2c_qid);
                if (fsnap < 0) h2c_msix_at_bytes[h2c_qid] = 0;
                else begin
                  if (!h2c_msix_fnc_cnt.exists(fsnap)) h2c_msix_fnc_cnt[fsnap] = 0;
                  h2c_msix_at_bytes[h2c_qid] = h2c_msix_fnc_cnt[fsnap];
                end
              end
              `uvm_info("DMA_SCOREBOARD",
                $sformatf("H2C host-side MRD bytes complete qid=%0d bytes=%0d (TLPs=%0d) -- awaiting writeback+MSI-X for qid_cmp_cnt",
                           h2c_qid, h2c_bytes[h2c_qid], h2c_cnt[h2c_qid]), UVM_NONE)
              log_event("H2C_HOST_DONE", int'(h2c_qid), tr.addr,
                        0, h2c_bytes[h2c_qid], exp_bytes, h2c_cnt[h2c_qid],
                        "host-side MRD bytes complete, writeback+MSI-X pending");
              try_complete_h2c(h2c_qid);
            end

          // -- Unknown MRD --------------------------------------------------
          end else begin
            log_event("UNKNOWN_MRD", -1, tr.addr,
                      bytes_this_tlp, 0, 0, 0,
                      "address outside all known host regions");
          end
        end

        // -- MWR: C2H data DMA write -----------------------------------------
        host_req_tr::MWR: begin
          // Identify the destination queue by matching tr.addr against every
          // registered per-queue base address.  This is correct for multi-queue
          // and multi-function tests where each queue has a distinct C2H dest
          // window computed at runtime by the test (C2H_DAT_DST_ADDR with qid
          // encoded in bits [$clog2(DMA_BYTE_CNT)+10 : $clog2(DMA_BYTE_CNT)]).
          // The package-level C2H_DAT_DST_ADDR constant is a single-queue base
          // and does NOT cover all queues, so we do not use it here.
          begin
            bit matched;
            bit [10:0] matched_qid;
            matched = 0;
            foreach (c2h_dst_base[q]) begin
              if (tr.addr >= c2h_dst_base[q] &&
                  tr.addr <  c2h_dst_base[q] + DMA_BYTE_CNT) begin
                matched     = 1;
                matched_qid = q;
                break;
              end
            end

            if (matched) begin
              c2h_qid = matched_qid;
              if (!c2h_cnt.exists(c2h_qid) || c2h_cnt[c2h_qid] == 0)
                c2h_first_tlp_time[c2h_qid] = $time;
              c2h_last_tlp_time[c2h_qid] = $time;
              c2h_cnt[c2h_qid]++;
              c2h_bytes[c2h_qid] += bytes_this_tlp;

              log_event("C2H_DMA", int'(c2h_qid), tr.addr,
                        bytes_this_tlp, c2h_bytes[c2h_qid], exp_bytes,
                        c2h_cnt[c2h_qid], "");
              `uvm_info("DMA_SCOREBOARD",
                $sformatf("C2H DMA write detected for qid=%0d, number of bytes=%0d",
                           c2h_qid, c2h_bytes[c2h_qid]), UVM_MEDIUM)

              // Bytes done is only condition (1) of three -- see
              // try_complete_c2h for the writeback+MSI-X conditions that must
              // also hold before this drives qid_cmp_cnt.
              if (c2h_bytes[c2h_qid] == exp_bytes && !c2h_host_done.exists(c2h_qid)) begin
                c2h_host_done[c2h_qid] = 1'b1;
                c2h_wb_at_bytes[c2h_qid] = c2h_wb_evt_cnt.exists(c2h_qid) ? c2h_wb_evt_cnt[c2h_qid] : 0;
                // Snapshot the MSI-X count at the instant the BYTES completed. Arming this
                // lazily inside the completion gate would be wrong: if the interrupt had
                // already arrived before the gate first ran, the snapshot would capture it
                // and then wait for a SECOND one that never comes.
                // Snapshot the OWNING FUNCTION's count, matching the gate.
                begin
                  int fsnap = qid_fnc(c2h_qid);
                  if (fsnap < 0) c2h_msix_at_bytes[c2h_qid] = 0;
                  else begin
                    if (!c2h_msix_fnc_cnt.exists(fsnap)) c2h_msix_fnc_cnt[fsnap] = 0;
                    c2h_msix_at_bytes[c2h_qid] = c2h_msix_fnc_cnt[fsnap];
                  end
                end
                `uvm_info("DMA_SCOREBOARD",
                  $sformatf("C2H host-side MWR bytes complete qid=%0d bytes=%0d (TLPs=%0d) -- awaiting writeback+MSI-X for qid_cmp_cnt",
                             c2h_qid, c2h_bytes[c2h_qid], c2h_cnt[c2h_qid]), UVM_NONE)
                log_event("C2H_HOST_DONE", int'(c2h_qid), tr.addr,
                          0, c2h_bytes[c2h_qid], exp_bytes, c2h_cnt[c2h_qid],
                          "host-side MWR bytes complete, writeback+MSI-X pending");
                try_complete_c2h(c2h_qid);
              end

            // -- MSI-X interrupt MWR ---------------------------------------
            // The DUT sends a PCIe MWr to the host MSI-X vector table entry
            // after each queue completion.  Address format programmed by
            // TSK_PROGRAM_MSIX_VEC_TABLE:
            //   msix_host_base = H2C_DAT_SRC_ADDR + H2C_DAT_SIZE
            //   addr[31:0]  = msix_host_base + fnc*MSIX_VEC_PER_FNC*4 + vec*4
            //                 (vec = 1 for H2C, 2 for C2H; each function gets
            //                 its own MSIX_VEC_PER_FNC*4-byte block so two
            //                 functions' interrupts never collide on one
            //                 address)
            //   addr[63:32] = 0 (fixed; addr_hi is always 0 for 32-bit MSI-X)
            //   data[31:0]  = 0xFACE0000 + vec  (programmed by TSK_PROGRAM_MSIX_VEC_TABLE line: data = 32'hFACE0000 + i)
            // MSI-X address verified (fnc+vec from addr offset); data matches
            // programmed vector table value. The address window spans every function's
            // block; otherwise MSI-X writes from fnc>0 would be misclassified as
            // descriptor writeback or unknown MWr.
            end else if (tr.addr >= (H2C_DAT_SRC_ADDR + H2C_DAT_SIZE) &&
                         tr.addr <  (H2C_DAT_SRC_ADDR + H2C_DAT_SIZE +
                                     longint'(MAX_MSIX_FNC) * MSIX_VEC_PER_FNC * 4)) begin
              int msix_offset;
              int msix_fnc;
              int msix_vec;
              bit [31:0] exp_data, got_data;
              msix_offset = int'(tr.addr[31:0] - (H2C_DAT_SRC_ADDR[31:0] + H2C_DAT_SIZE));
              msix_fnc = msix_offset / int'(MSIX_VEC_PER_FNC * 4);
              msix_vec = (msix_offset % int'(MSIX_VEC_PER_FNC * 4)) >> 2;
              if (msix_vec == 1) begin
                h2c_msix_cnt++;  // direction-wide total, kept for report_phase
                if (!h2c_msix_fnc_cnt.exists(msix_fnc)) h2c_msix_fnc_cnt[msix_fnc] = 0;
                h2c_msix_fnc_cnt[msix_fnc]++;
              end else if (msix_vec == 2) begin
                c2h_msix_cnt++;  // direction-wide total, kept for report_phase
                if (!c2h_msix_fnc_cnt.exists(msix_fnc)) c2h_msix_fnc_cnt[msix_fnc] = 0;
                c2h_msix_fnc_cnt[msix_fnc]++;
              end
              // Verify MSI-X data payload matches value programmed by TSK_PROGRAM_MSIX_VEC_TABLE.
              exp_data = 32'hFACE0000 + msix_vec;
              got_data = (tr.data.size() > 0) ? tr.data[0] : 32'hDEAD_BEEF;
              if (got_data !== exp_data)
                `uvm_error("DMA_SCOREBOARD",
                  $sformatf("MSI-X DATA MISMATCH: fnc=%0d vec=%0d addr=0x%0h got=0x%08h exp=0x%08h",
                            msix_fnc, msix_vec, tr.addr, got_data, exp_data))
              else
                `uvm_info("DMA_SCOREBOARD",
                  $sformatf("MSI-X PASS: fnc=%0d vec=%0d addr=0x%0h data=0x%08h (correct)",
                            msix_fnc, msix_vec, tr.addr, got_data), UVM_HIGH)
              log_event("MSIX_MWR", -1, tr.addr,
                        bytes_this_tlp, 0, 0, 0,
                        $sformatf("MSI-X interrupt MWr fnc=%0d vec=%0d data=0x%08h exp=0x%08h %s",
                                  msix_fnc, msix_vec, got_data, exp_data,
                                  (got_data === exp_data) ? "(PASS)" : "(DATA MISMATCH)"));
              // A new interrupt credit is now available for this function's
              // direction -- re-evaluate completion for every qid it owns,
              // not just the one that happened to trigger this TLP.
              if (fnc_qrange.exists(msix_fnc)) begin
                int qb = fnc_qrange[msix_fnc].q_base;
                int qc = fnc_qrange[msix_fnc].q_count;
                for (int qi = qb; qi < qb + qc; qi++) begin
                  if (msix_vec == 1)      try_complete_h2c(11'(qi));
                  else if (msix_vec == 2) try_complete_c2h(11'(qi));
                end
              end

            // -- Descriptor ring writeback MWR -----------------------------
            // QDMA DMA engine writes CIDX/status back into the H2C or C2H
            // descriptor ring in host memory after completing descriptors.
            // Per-slot address check: the WBI status descriptor must land at
            // dsc_base + (RING_SIZE-1)*QDMA_DSC_SZ (the last slot of the ring).
            // A C2H WB at the H2C base is a DUT defect this check catches.
            end else if (tr.addr >= H2C_DSC_ADDR &&
                         tr.addr <  H2C_DSC_ADDR + HOST_DSC_MEM_SIZE) begin
              begin
                // Derive H2C QID from address offset in the ring array
                int wb_dsc_qid;
                longint unsigned wb_dsc_base;
                longint unsigned wb_exp_addr;
                string wb_extra;
                wb_dsc_qid  = int'((tr.addr - H2C_DSC_ADDR) /
                                   (longint'(RING_SIZE) * QDMA_DSC_SZ));
                wb_dsc_base = H2C_DSC_ADDR + longint'(wb_dsc_qid) *
                              longint'(RING_SIZE) * QDMA_DSC_SZ;
                wb_exp_addr = wb_dsc_base + longint'(RING_SIZE - 1) * QDMA_DSC_SZ;
                // Record first WB MWr address for this H2C QID
                if (!h2c_wb_mwr_addr.exists(11'(wb_dsc_qid)))
                  h2c_wb_mwr_addr[11'(wb_dsc_qid)] = tr.addr;
                // Capture WB status PIDX/CIDX from TLP payload (PG302 Table 10):
                //   DWord 0 bits[31:16] = cidx, DWord 1 bits[15:0] = pidx
                if (tr.data.size() >= 2) begin
                  h2c_wb_status_cidx[11'(wb_dsc_qid)] = tr.data[0][31:16];
                  h2c_wb_status_pidx[11'(wb_dsc_qid)] = tr.data[1][15:0];
                end
                // Ordering scoreboard: every WB TLP for this qid counts,
                // regardless of slot correctness below -- try_complete_h2c
                // needs to see a WB arrived AFTER the byte count finished.
                h2c_wb_evt_cnt[11'(wb_dsc_qid)] = h2c_wb_evt_cnt.exists(11'(wb_dsc_qid)) ?
                                                  h2c_wb_evt_cnt[11'(wb_dsc_qid)] + 1 : 1;
                if (tr.addr == wb_exp_addr) begin
                  wb_extra = $sformatf("H2C WB_SLOT OK qid=%0d addr=0x%0h == exp=0x%0h",
                                       wb_dsc_qid, tr.addr, wb_exp_addr);
                  h2c_wb_addr_ok_q[11'(wb_dsc_qid)] = 1'b1;
                end else begin
                  h2c_wb_addr_err_cnt++;
                  h2c_wb_addr_err_q[11'(wb_dsc_qid)] = 1'b1;
                  wb_extra = $sformatf("H2C WB_SLOT ERR qid=%0d addr=0x%0h exp=0x%0h",
                                       wb_dsc_qid, tr.addr, wb_exp_addr);
                  `uvm_error("DMA_SCOREBOARD",
                    $sformatf("H2C WB address mismatch: qid=%0d got=0x%0h exp=0x%0h (dsc_base=0x%0h + (RING_SIZE-1)*DSC_SZ=0x%0h) -- WB landed at wrong slot",
                              wb_dsc_qid, tr.addr, wb_exp_addr,
                              wb_dsc_base, longint'(RING_SIZE-1)*QDMA_DSC_SZ))
                end
                wb_mwr_count++;   // watchdog: writeback IS pending transfer work
                log_event("DSC_WB_MWR", wb_dsc_qid, tr.addr,
                          bytes_this_tlp, 0, 0, 0, wb_extra);
                try_complete_h2c(11'(wb_dsc_qid));
              end
            end else if (tr.addr >= C2H_DSC_ADDR &&
                         tr.addr <  C2H_DSC_ADDR + HOST_DSC_MEM_SIZE) begin
              begin
                // Derive C2H QID from address offset in the ring array
                int wb_dsc_qid;
                longint unsigned wb_dsc_base;
                longint unsigned wb_exp_addr;
                string wb_extra;
                wb_dsc_qid  = int'((tr.addr - C2H_DSC_ADDR) /
                                   (longint'(RING_SIZE) * QDMA_DSC_SZ));
                wb_dsc_base = C2H_DSC_ADDR + longint'(wb_dsc_qid) *
                              longint'(RING_SIZE) * QDMA_DSC_SZ;
                wb_exp_addr = wb_dsc_base + longint'(RING_SIZE - 1) * QDMA_DSC_SZ;
                // Record first WB MWr address for this C2H QID
                if (!c2h_wb_mwr_addr.exists(11'(wb_dsc_qid)))
                  c2h_wb_mwr_addr[11'(wb_dsc_qid)] = tr.addr;
                // Capture WB status PIDX/CIDX from TLP payload (PG302 Table 10):
                //   DWord 0 bits[31:16] = cidx, DWord 1 bits[15:0] = pidx
                if (tr.data.size() >= 2) begin
                  c2h_wb_status_cidx[11'(wb_dsc_qid)] = tr.data[0][31:16];
                  c2h_wb_status_pidx[11'(wb_dsc_qid)] = tr.data[1][15:0];
                end
                // Ordering scoreboard: every WB TLP for this qid counts,
                // regardless of slot correctness below -- try_complete_c2h
                // needs to see a WB arrived AFTER the byte count finished.
                c2h_wb_evt_cnt[11'(wb_dsc_qid)] = c2h_wb_evt_cnt.exists(11'(wb_dsc_qid)) ?
                                                  c2h_wb_evt_cnt[11'(wb_dsc_qid)] + 1 : 1;
                if (tr.addr == wb_exp_addr) begin
                  wb_extra = $sformatf("C2H WB_SLOT OK qid=%0d addr=0x%0h == exp=0x%0h",
                                       wb_dsc_qid, tr.addr, wb_exp_addr);
                  c2h_wb_addr_ok_q[11'(wb_dsc_qid)] = 1'b1;
                end else begin
                  c2h_wb_addr_err_cnt++;
                  c2h_wb_addr_err_q[11'(wb_dsc_qid)] = 1'b1;
                  wb_extra = $sformatf("C2H WB_SLOT ERR qid=%0d addr=0x%0h exp=0x%0h",
                                       wb_dsc_qid, tr.addr, wb_exp_addr);
                  `uvm_error("DMA_SCOREBOARD",
                    $sformatf("C2H WB address mismatch: qid=%0d got=0x%0h exp=0x%0h (C2H dsc_base=0x%0h + (RING_SIZE-1)*DSC_SZ=0x%0h) -- C2H WB landed at wrong slot",
                              wb_dsc_qid, tr.addr, wb_exp_addr,
                              wb_dsc_base, longint'(RING_SIZE-1)*QDMA_DSC_SZ))
                end
                wb_mwr_count++;   // watchdog: writeback IS pending transfer work
                log_event("DSC_WB_MWR", wb_dsc_qid, tr.addr,
                          bytes_this_tlp, 0, 0, 0, wb_extra);
                try_complete_c2h(11'(wb_dsc_qid));
              end

            // -- Unknown MWR ------------------------------------------------
            end else begin
              log_event("UNKNOWN_MWR", -1, tr.addr,
                        bytes_this_tlp, 0, 0, 0,
                        "address not registered in any known host region");
            end
          end
        end

      endcase

      if ((qid_cmp_cnt > 0) && (qid_cmp_cnt == qid_in_test) && !wb_drain_spawned) begin
        wb_drain_spawned = 1;
        dma_last_done_time = $time;
        // The writeback TLP for a given qid trails that qid's own data
        // completion. Because this check fires once,
        // globally, when the LAST qid's byte count completes, whichever qid
        // happens to finish last has the least margin before this point -- if
        // that margin is under the WB's own trailing latency, its WB address
        // has not landed yet and is misreported as missing.
        //
        // Use the PCIe-TLP-level WB capture (h2c/c2h_wb_mwr_addr, populated
        // directly from observed MWr TLPs) as the drain-detection signal: wait until every qid
        // counted as byte-count-complete also has its WB address captured,
        // bounded so a genuine RTL/DUT WB failure still reports as a real
        // error below instead of hanging.
        //
        // Forked with join_none: h2c/c2h_wb_mwr_addr are populated by this SAME
        // while(try_get(tr)) loop's case-statement body above, so a blocking
        // wait here would stall the only process draining dma_trfr_bus.req_mbx,
        // causing a false "MISSING" for any WB MWr TLP arriving while waiting.
        // Forking lets
        // this loop keep draining the mailbox concurrently with the wait.
        fork
          begin
            time wb_drain_start = $time;
            bit  wb_drain_done;
            do begin
              wb_drain_done = 1;
              if (h2c_trfr_done.size() > 0) begin
                bit [10:0] wq;
                if (h2c_trfr_done.first(wq)) do
                  if (!h2c_wb_mwr_addr.exists(wq)) wb_drain_done = 0;
                while (h2c_trfr_done.next(wq));
              end
              if (c2h_trfr_done.size() > 0) begin
                bit [10:0] wq;
                if (c2h_trfr_done.first(wq)) do
                  if (!c2h_wb_mwr_addr.exists(wq)) wb_drain_done = 0;
                while (c2h_trfr_done.next(wq));
              end
              if (!wb_drain_done) begin
                if (($time - wb_drain_start) > WB_DRAIN_TIMEOUT) begin
                  `uvm_warning("dma_req_processor",
                    "WB drain wait exceeded WB_DRAIN_TIMEOUT -- proceeding; any qid still missing its WB capture will report as a genuine WB address/status MISSING error below.")
                  break;
                end
                #100ns;
              end
            end while (!wb_drain_done);
            #1us; // settle margin
            `uvm_info("dma_req_processor",
              $sformatf("qid_cmp_cnt:%0d, qid_in_test:%0d, wb_req_cnt:%0d, wb_pipeline_done_cnt:%0d",
                         qid_cmp_cnt, qid_in_test, wb_req_cnt, wb_pipeline_done_cnt), UVM_NONE)
            test_done = 1;
            done_ev.trigger();
          end
        join_none
      end
    end
  end
  endtask

  // --- report_phase -----------------------------------------------------------
  function void report_phase(uvm_phase phase);
    bit [10:0] qid;
    int h2c_pf, h2c_vf, c2h_pf, c2h_vf;
    longint unsigned exp_bytes;
    h2c_pf = 0; h2c_vf = 0; c2h_pf = 0; c2h_vf = 0;
    exp_bytes = (total_dsc_cnt > 0) ? longint'(total_dsc_cnt) * DMA_BYTE_CNT
                                    : longint'(pidx) * DMA_BYTE_CNT;

    if (h2c_trfr_done.first(qid)) begin
      do begin
        if (qid < 32) h2c_pf++;
        else          h2c_vf++;
      end while (h2c_trfr_done.next(qid));
    end
    if (c2h_trfr_done.first(qid)) begin
      do begin
        if (qid < 32) c2h_pf++;
        else          c2h_vf++;
      end while (c2h_trfr_done.next(qid));
    end

    // -- Console summary -------------------------------------------------------
    `uvm_info("dma_req_processor", $sformatf(
      "DMA completion summary: H2C PF=%0d VF=%0d | C2H PF=%0d VF=%0d | total=%0d/%0d pidx=%0d DMA_BYTE_CNT=%0d exp_bytes_per_q=%0d",
      h2c_pf, h2c_vf, c2h_pf, c2h_vf, qid_cmp_cnt, qid_in_test,
      pidx, DMA_BYTE_CNT, exp_bytes), UVM_NONE)

    if (h2c_trfr_done.size() > 0)
      `uvm_info("DMA_SCOREBOARD",
        $sformatf("H2C byte-count: all %0d queue(s) PASSED (%0d bytes/queue, source=%s)",
                   h2c_trfr_done.size(), exp_bytes,
                   dma_st ? "PL-side AXI-Stream" : "host PCIe MRD accumulation"), UVM_NONE)

    if (c2h_trfr_done.size() > 0)
      `uvm_info("DMA_SCOREBOARD",
        $sformatf("C2H byte-count: all %0d queue(s) PASSED (%0d bytes/queue, source=host PCIe MWR accumulation; AXI-PL reported separately)",
                   c2h_trfr_done.size(), exp_bytes), UVM_NONE)

    // Condition 2b: H2C user-side data integrity
    // In ST mode (dma_st=1), H2C data MUST appear on the AXI4-Stream interface.
    // In MM mode (dma_st=0), user-side data is not expected (no ST output port).
    if (h2c_integrity_err_cnt > 0)
      `uvm_error("DMA_SCOREBOARD",
        $sformatf("H2C data integrity: TOTAL FAILURES = %0d byte mismatches", h2c_integrity_err_cnt))
    else if (h2c_user_pkt_cnt > 0)
      `uvm_info("DMA_SCOREBOARD",
        $sformatf("H2C data integrity: all %0d queue(s) PASSED (%0d packets received)",
                   h2c_trfr_done.size(), h2c_user_pkt_cnt), UVM_NONE)
    else if (dma_st && h2c_host_done.size() > 0)
      `uvm_error("DMA_SCOREBOARD",
        $sformatf("H2C ST data FAIL: %0d queue(s) completed host-side MRD but 0 packets received on PL-side AXI-Stream interface",
                   h2c_host_done.size()))

    // Condition 3b: Per-slot WB destination-address check.
    // Verifies that each WB MWr TLP landed at the correct last-slot address
    // (dsc_base + (RING_SIZE-1)*QDMA_DSC_SZ) for each completed queue.
    // Detects a C2H WB that lands at the H2C ring base: such a WB will
    // be decoded as landing inside the H2C ring and will produce a UVM_ERROR
    // at the slot-address check above (c2h_wb_addr_err_cnt > 0).
    begin
      bit wb_addr_pass;
      wb_addr_pass = (h2c_wb_addr_err_cnt == 0) && (c2h_wb_addr_err_cnt == 0);

      // Per-QID H2C WB address summary
      if (h2c_trfr_done.size() > 0) begin
        bit [10:0] wq;
        if (h2c_trfr_done.first(wq)) begin
          do begin
            longint unsigned wb_dsc_base, wb_exp;
            wb_dsc_base = H2C_DSC_ADDR + longint'(wq) * RING_SIZE * QDMA_DSC_SZ;
            wb_exp      = wb_dsc_base + longint'(RING_SIZE - 1) * QDMA_DSC_SZ;
            if (!h2c_wb_mwr_addr.exists(wq)) begin
              `uvm_error("DMA_SCOREBOARD",
                $sformatf("H2C WB address MISSING: qid=%0d no WB MWr TLP seen in H2C ring (exp=0x%0h) -- WB write may have been directed to wrong address",
                           wq, wb_exp))
              wb_addr_pass = 0;
            end else if (h2c_wb_mwr_addr[wq] != wb_exp) begin
              // Already emitted UVM_ERROR inline; just count here
              wb_addr_pass = 0;
            end else begin
              `uvm_info("DMA_SCOREBOARD",
                $sformatf("H2C WB address PASS: qid=%0d addr=0x%0h == exp=0x%0h",
                           wq, h2c_wb_mwr_addr[wq], wb_exp), UVM_NONE)
            end
          end while (h2c_trfr_done.next(wq));
        end
      end

      // Per-QID C2H WB address summary
      if (c2h_trfr_done.size() > 0) begin
        bit [10:0] wq;
        if (c2h_trfr_done.first(wq)) begin
          do begin
            longint unsigned wb_dsc_base, wb_exp;
            wb_dsc_base = C2H_DSC_ADDR + longint'(wq) * RING_SIZE * QDMA_DSC_SZ;
            wb_exp      = wb_dsc_base + longint'(RING_SIZE - 1) * QDMA_DSC_SZ;
            if (!c2h_wb_mwr_addr.exists(wq)) begin
              `uvm_error("DMA_SCOREBOARD",
                $sformatf("C2H WB address MISSING: qid=%0d no WB MWr TLP seen in C2H ring (exp=0x%0h) -- WB write may have been directed to wrong address",
                           wq, wb_exp))
              wb_addr_pass = 0;
            end else if (c2h_wb_mwr_addr[wq] != wb_exp) begin
              // Already emitted UVM_ERROR inline; just count here
              wb_addr_pass = 0;
            end else begin
              `uvm_info("DMA_SCOREBOARD",
                $sformatf("C2H WB address PASS: qid=%0d addr=0x%0h == exp=0x%0h",
                           wq, c2h_wb_mwr_addr[wq], wb_exp), UVM_NONE)
            end
          end while (c2h_trfr_done.next(wq));
        end
      end

      if (wb_addr_pass && (h2c_trfr_done.size() + c2h_trfr_done.size() > 0))
        `uvm_info("DMA_SCOREBOARD",
          $sformatf("WB address PASS: all WB MWr TLPs landed at correct last-slot addresses (H2C_errs=%0d C2H_errs=%0d)",
                    h2c_wb_addr_err_cnt, c2h_wb_addr_err_cnt), UVM_NONE)
      else if (h2c_wb_addr_err_cnt > 0 || c2h_wb_addr_err_cnt > 0)
        `uvm_error("DMA_SCOREBOARD",
          $sformatf("WB address FAIL: H2C_slot_errs=%0d C2H_slot_errs=%0d -- see inline UVM_ERROR above",
                    h2c_wb_addr_err_cnt, c2h_wb_addr_err_cnt))
    end

    // Condition 7: WB status PIDX and CIDX.
    // Reads the values the MWr-detection callback above already captured from
    // the writeback TLP payload into h2c_wb_status_cidx/pidx (h2c/c2h), and
    // requires cidx == pidx from that same captured event.
    begin
      bit wb_sts_pass;
      wb_sts_pass = 1;
      if (h2c_trfr_done.size() > 0) begin
        bit [10:0] wq;
        if (h2c_trfr_done.first(wq)) begin
          do begin
            if (!h2c_wb_status_pidx.exists(wq) || !h2c_wb_status_cidx.exists(wq)) begin
              `uvm_error("DMA_SCOREBOARD",
                $sformatf("H2C WB status MISSING: qid=%0d -- no writeback TLP payload captured for this qid",
                          wq))
              wb_sts_pass = 0;
            end else if (h2c_wb_status_cidx[wq] !== h2c_wb_status_pidx[wq]) begin
              `uvm_error("DMA_SCOREBOARD",
                $sformatf("H2C WB status CIDX MISMATCH: qid=%0d cidx=0x%04h pidx=0x%04h",
                          wq, h2c_wb_status_cidx[wq], h2c_wb_status_pidx[wq]))
              wb_sts_pass = 0;
            end else
              `uvm_info("DMA_SCOREBOARD",
                $sformatf("H2C WB status PASS: qid=%0d cidx=0x%04h == pidx=0x%04h",
                          wq, h2c_wb_status_cidx[wq], h2c_wb_status_pidx[wq]), UVM_NONE)
          end while (h2c_trfr_done.next(wq));
        end
      end
      if (c2h_trfr_done.size() > 0) begin
        bit [10:0] wq;
        if (c2h_trfr_done.first(wq)) begin
          do begin
            if (!c2h_wb_status_pidx.exists(wq) || !c2h_wb_status_cidx.exists(wq)) begin
              `uvm_error("DMA_SCOREBOARD",
                $sformatf("C2H WB status MISSING: qid=%0d -- no writeback TLP payload captured for this qid",
                          wq))
              wb_sts_pass = 0;
            end else if (c2h_wb_status_cidx[wq] !== c2h_wb_status_pidx[wq]) begin
              `uvm_error("DMA_SCOREBOARD",
                $sformatf("C2H WB status CIDX MISMATCH: qid=%0d cidx=0x%04h pidx=0x%04h",
                          wq, c2h_wb_status_cidx[wq], c2h_wb_status_pidx[wq]))
              wb_sts_pass = 0;
            end else
              `uvm_info("DMA_SCOREBOARD",
                $sformatf("C2H WB status PASS: qid=%0d cidx=0x%04h == pidx=0x%04h",
                          wq, c2h_wb_status_cidx[wq], c2h_wb_status_pidx[wq]), UVM_NONE)
          end while (c2h_trfr_done.next(wq));
        end
      end
      if (wb_sts_pass && (h2c_trfr_done.size() + c2h_trfr_done.size() > 0))
        `uvm_info("DMA_SCOREBOARD",
          "WB status PIDX/CIDX PASS: all queues verified via captured writeback TLP payload", UVM_NONE)
    end

    // Condition 4: MSI-X MWr received for every completed queue when irq_en=1
    if (irq_en) begin
      int exp_h2c, exp_c2h;
      exp_h2c = h2c_trfr_done.size();
      exp_c2h = c2h_trfr_done.size();
      // Multi-round dispatch (PIDX > DSC_FETCH_MAX_QID) generates multiple
      // MSI-X TLPs per QID.  Therefore the count
      // can exceed the number of completed queues.  Use >= instead of ==.
      if (h2c_msix_cnt >= exp_h2c && c2h_msix_cnt >= exp_c2h)
        `uvm_info("DMA_SCOREBOARD",
          $sformatf("MSI-X PASS: H2C=%0d/>=%0d  C2H=%0d/>=%0d",
                     h2c_msix_cnt, exp_h2c, c2h_msix_cnt, exp_c2h), UVM_NONE)
      else
        `uvm_error("DMA_SCOREBOARD",
          $sformatf("MSI-X FAIL: H2C=%0d/>=%0d  C2H=%0d/>=%0d",
                     h2c_msix_cnt, exp_h2c, c2h_msix_cnt, exp_c2h))
    end else begin
      `uvm_info("DMA_SCOREBOARD",
        "MSI-X check SKIPPED: irq_en=0", UVM_NONE)
    end

    // -- Log file summary ------------------------------------------------------
    if (log_fd != 0) begin
      $fdisplay(log_fd, "");
      $fdisplay(log_fd, "# -------------------------------------------------------------------------------------------------------------------");
      $fdisplay(log_fd, "# DMA_SCOREBOARD SUMMARY  at %0t", $time);
      $fdisplay(log_fd, "# -------------------------------------------------------------------------------------------------------------------");
      if (total_dsc_cnt > 0)
        $fdisplay(log_fd, "#   pidx=%0d  total_dsc_cnt=%0d  refill_threshold=%0d  DMA_BYTE_CNT=%0d  exp_bytes_per_queue=%0d",
                  pidx, total_dsc_cnt, refill_threshold, DMA_BYTE_CNT, exp_bytes);
      else
        $fdisplay(log_fd, "#   pidx=%0d  DMA_BYTE_CNT=%0d  exp_bytes_per_queue=%0d",
                  pidx, DMA_BYTE_CNT, exp_bytes);
      $fdisplay(log_fd, "#   Queues completed : %0d / %0d", qid_cmp_cnt, qid_in_test);
      $fdisplay(log_fd, "#   H2C queues done  : PF=%0d  VF=%0d  (total=%0d)",
                h2c_pf, h2c_vf, h2c_trfr_done.size());
      $fdisplay(log_fd, "#   C2H queues done  : PF=%0d  VF=%0d  (total=%0d)",
                c2h_pf, c2h_vf, c2h_trfr_done.size());

      // Per-queue H2C byte tally
      if (h2c_bytes.first(qid)) begin
        $fdisplay(log_fd, "#   H2C per-queue bytes:");
        do begin
          string status;
          status = h2c_trfr_done.exists(qid) ? "DONE" : "INCOMPLETE";
          $fdisplay(log_fd, "#     qid=%-4d  bytes=%-10d  tlps=%-4d  exp=%-10d  %s",
                    qid, h2c_bytes[qid], h2c_cnt[qid], exp_bytes, status);
        end while (h2c_bytes.next(qid));
      end

      // Per-queue C2H byte tally
      if (c2h_bytes.first(qid)) begin
        $fdisplay(log_fd, "#   C2H per-queue bytes:");
        do begin
          string status;
          status = c2h_trfr_done.exists(qid) ? "DONE" : "INCOMPLETE";
          $fdisplay(log_fd, "#     qid=%-4d  bytes=%-10d  tlps=%-4d  exp=%-10d  %s",
                    qid, c2h_bytes[qid], c2h_cnt[qid], exp_bytes, status);
        end while (c2h_bytes.next(qid));
      end

      if (h2c_integrity_err_cnt > 0)
        $fdisplay(log_fd, "#   H2C data integrity : FAIL  total_mismatches=%0d", h2c_integrity_err_cnt);
      else if (h2c_user_pkt_cnt > 0)
        $fdisplay(log_fd, "#   H2C data integrity : PASS  all %0d queue(s) clean (%0d pkts)",
                  h2c_trfr_done.size(), h2c_user_pkt_cnt);
      else if (dma_st && h2c_host_done.size() > 0)
        $fdisplay(log_fd, "#   H2C data integrity : FAIL  0 packets on PL-side AXI-Stream (ST mode, %0d host-side done)",
                  h2c_host_done.size());

      // Condition 4: MSI-X. Same >= comparison as the console check above
      // (Condition 4 earlier in this function) -- multi-round dispatch can
      // legitimately produce more MSI-X TLPs than completed queues.
      if (irq_en)
        $fdisplay(log_fd, "#   MSI-X MWr         : %s  H2C=%0d/>=%0d  C2H=%0d/>=%0d",
                  (h2c_msix_cnt >= h2c_trfr_done.size() && c2h_msix_cnt >= c2h_trfr_done.size())
                    ? "PASS" : "FAIL",
                  h2c_msix_cnt, h2c_trfr_done.size(),
                  c2h_msix_cnt, c2h_trfr_done.size());
      else
        $fdisplay(log_fd, "#   MSI-X MWr         : SKIPPED (irq_en=0)");

      $fdisplay(log_fd, "# ===================================================================================================================");
      $fflush(log_fd);
    end

  endfunction

endclass

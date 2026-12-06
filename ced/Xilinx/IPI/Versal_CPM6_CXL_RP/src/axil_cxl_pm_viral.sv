// axil_cxl_pm_viral.sv
// AXI-Lite slave register file bridging CPM6 PM and viral signals.
//
// Register map (4 KB, 12-bit address):
//   0x000  PM_IN_LO  [31:0]  cpm6_pm_in[31:0]      WO   (write pulses cpm6_pm_in[31:0]
//                                                         high for one cycle on the bits
//                                                         written as 1; reads return 0.
//                                                         When bit 0 or 1 is written,
//                                                         cpm6_pm_in[32:2] carry the
//                                                         matching PMREQ_*_LTR register
//                                                         instead of the written bits.
//                                                         Writing bits 0 and 1 together
//                                                         is rejected: SLVERR, no pulse)
//   0x004  PM_IN_HI  [1:0]   cpm6_pm_in[33:32]     WO   (bits [31:2] reserved; reads return 0)
//   0x008  PM_OUT_STICKY_LO [31:0] sticky latch of cpm6_pm_out[31:0]   R/WC
//                                  (each bit sets as soon as the matching
//                                  cpm6_pm_out bit pulses; stays set until
//                                  cleared by writing 1 to that bit; a
//                                  coincident hardware pulse wins over a
//                                  same-cycle clear)
//   0x00C  PM_OUT_STICKY_HI [0]    sticky latch of cpm6_pm_out[32]     R/WC
//                                  (bits [31:1] reserved; same semantics
//                                  as PM_OUT_STICKY_LO)
//                                  While cpm6_pm_out[0] (rcvd_pmreq) is high,
//                                  cpm6_pm_out[32:1] carry the PMREQ LTR
//                                  rather than status, so those bits are not
//                                  latched into the sticky bits [32:1]; only
//                                  sticky bit 0 sets (the LTR is captured in
//                                  PM_OUT_LTR instead).
//   0x010  PM_OUT_LO [31:0]  cpm6_pm_out[31:0]     RO
//   0x014  PM_OUT_HI [0]     cpm6_pm_out[32]       RO   (bits [31:1] reserved)
//   0x018  VIRAL     [0]     cpm6_tx_viral         R/W
//                    [1]     cpm6_tx_viral_sent    RO
//                    [4]     cpm6_rx_viral_rcvd    RO
//   0x01C  VIRAL_IRQ_STATUS [0] sticky latch of cpm6_rx_viral_rcvd   R/WC
//                                  (bits [31:1] reserved; set by hardware,
//                                  cleared by writing 1; a coincident
//                                  hardware set wins over a same-cycle clear)
//   0x020  VIRAL_IRQ_EN [0]  enable for rx_viral_irq               R/W
//                                  (bits [31:1] reserved)
//   0x024  PM_IRQ_EN_LO [31:0] per-bit enable of PM_OUT_STICKY_LO
//                                  into pm_out_msg_irq            R/W
//   0x028  PM_IRQ_EN_HI [0]  per-bit enable of PM_OUT_STICKY_HI
//                                  into pm_out_msg_irq            R/W
//                                  (bits [31:1] reserved)
//   0x02C  PM_OUT_LTR [31:0] LTR of the most recent received PMREQ
//                                  (cpm6_pm_out[32:1] captured when
//                                  cpm6_pm_out[0] is high); reads return 0
//                                  while PM_OUT_STICKY_LO[0] is clear   RO
//   0x030  PMREQ_RSP_LTR [30:0] LTR driven on cpm6_pm_in[32:2] with a
//                                  PMREQ RESPONSE_N (PM_IN_LO[0])  R/W
//                                  (bit 31 reserved)
//   0x034  PMREQ_GO_LTR [30:0]  LTR driven on cpm6_pm_in[32:2] with a
//                                  PMREQ GO (PM_IN_LO[1])          R/W
//                                  (bit 31 reserved)
//
// Interrupts (level, active-high, registered; one cycle after the cause):
//   rx_viral_irq   = VIRAL_IRQ_STATUS[0] & VIRAL_IRQ_EN[0]
//   pm_out_msg_irq = |(PM_OUT_STICKY & PM_IRQ_EN)
// Software clears an interrupt by writing 1 to the sticky status bit(s)
// that caused it, or by masking it in the corresponding enable register.
// Enables reset to 0 (interrupts disabled).
//
// Out-of-range or reads to WO regs return 0xDEAD_DEAD; out-of-range writes are silently dropped.
// All responses are OKAY (2'b00), except a PM_IN_LO write that sets bits 0 and
// 1 together, which returns SLVERR (2'b10) and has no effect.

module axil_cxl_pm_viral (
  input  logic        s_axi_aclk,
  input  logic        s_axi_aresetn,   // synchronous, active-low

  // Write address channel
  input  logic [11:0] s_axil_awaddr,
  input  logic [2:0]  s_axil_awprot,
  input  logic        s_axil_awvalid,
  output logic        s_axil_awready,

  // Write data channel
  input  logic [31:0] s_axil_wdata,
  input  logic [3:0]  s_axil_wstrb,
  input  logic        s_axil_wvalid,
  output logic        s_axil_wready,

  // Write response channel
  output logic [1:0]  s_axil_bresp,
  output logic        s_axil_bvalid,
  input  logic        s_axil_bready,

  // Read address channel
  input  logic [11:0] s_axil_araddr,
  input  logic [2:0]  s_axil_arprot,
  input  logic        s_axil_arvalid,
  output logic        s_axil_arready,

  // Read data channel
  output logic [31:0] s_axil_rdata,
  output logic [1:0]  s_axil_rresp,
  output logic        s_axil_rvalid,
  input  logic        s_axil_rready,

  // CPM6 PM status — read-only via AXI-Lite
  input  logic [32:0] cpm6_pm_out,

  // CPM6 PM control — read-write via AXI-Lite
  output logic [33:0] cpm6_pm_in,

  // Viral signaling
  output logic        cpm6_tx_viral,
  input  logic        cpm6_tx_viral_sent,
  input  logic        cpm6_rx_viral_rcvd,

  // Interrupts
  output logic        rx_viral_irq,
  output logic        pm_out_msg_irq
);

  // -------------------------------------------------------------------------
  // Address constants
  // -------------------------------------------------------------------------
  localparam logic [11:0] ADDR_PM_IN_LO         = 12'h000;
  localparam logic [11:0] ADDR_PM_IN_HI         = 12'h004;
  localparam logic [11:0] ADDR_PM_OUT_STICKY_LO = 12'h008;
  localparam logic [11:0] ADDR_PM_OUT_STICKY_HI = 12'h00C;
  localparam logic [11:0] ADDR_PM_OUT_LO        = 12'h010;
  localparam logic [11:0] ADDR_PM_OUT_HI        = 12'h014;
  localparam logic [11:0] ADDR_VIRAL            = 12'h018;
  localparam logic [11:0] ADDR_VIRAL_IRQ_STATUS = 12'h01C;
  localparam logic [11:0] ADDR_VIRAL_IRQ_EN     = 12'h020;
  localparam logic [11:0] ADDR_PM_IRQ_EN_LO     = 12'h024;
  localparam logic [11:0] ADDR_PM_IRQ_EN_HI     = 12'h028;
  localparam logic [11:0] ADDR_PM_OUT_LTR       = 12'h02C;
  localparam logic [11:0] ADDR_PMREQ_RSP_LTR    = 12'h030;
  localparam logic [11:0] ADDR_PMREQ_GO_LTR     = 12'h034;

  // -------------------------------------------------------------------------
  // R/W register storage
  // -------------------------------------------------------------------------
  logic [31:0] reg_pm_in_lo_pulse;   // one-cycle pulse of bits written to PM_IN_LO
  logic [1:0]  reg_pm_in_hi;
  logic        reg_tx_viral;
  logic [32:0] reg_pm_out_sticky;   // R/W1C latch for cpm6_pm_out[32:0]
  logic        reg_viral_irq_sts;   // R/W1C latch for cpm6_rx_viral_rcvd
  logic        reg_viral_irq_en;
  logic [32:0] reg_pm_irq_en;
  logic [30:0] reg_pmreq_rsp_ltr;   // LTR for PMREQ RESPONSE_N (pm_in[32:2])
  logic [30:0] reg_pmreq_go_ltr;    // LTR for PMREQ GO         (pm_in[32:2])
  logic [31:0] reg_pm_out_ltr;      // LTR captured from cpm6_pm_out[32:1]

  // While a PMREQ RESPONSE_N (bit 0) or GO (bit 1) is being sent,
  // cpm6_pm_in[32:2] carry that command's LTR register; otherwise they carry
  // the other pulsed fields.
  assign cpm6_pm_in[1:0]  = reg_pm_in_lo_pulse[1:0];
  assign cpm6_pm_in[32:2] = reg_pm_in_lo_pulse[0] ? reg_pmreq_rsp_ltr :
                            reg_pm_in_lo_pulse[1] ? reg_pmreq_go_ltr  :
                            {reg_pm_in_hi[0], reg_pm_in_lo_pulse[31:2]};
  assign cpm6_pm_in[33]   = reg_pm_in_hi[1];
  assign cpm6_tx_viral    = reg_tx_viral;

  // cpm6_pm_out[0] (rcvd_pmreq) makes cpm6_pm_out[32:1] carry the LTR rather
  // than status, so only bit 0 is a status event in that case.
  logic [32:0] pm_out_evt;
  assign pm_out_evt = {cpm6_pm_out[32:1] & {32{~cpm6_pm_out[0]}},
                       cpm6_pm_out[0]};

  // -------------------------------------------------------------------------
  // Write path — AW and W channels captured independently
  //
  // awready/wready are deasserted while a BRESP is outstanding so that at
  // most one write transaction is in flight at a time.
  // -------------------------------------------------------------------------
  logic        aw_pend, w_pend;
  logic [11:0] aw_addr_q;
  logic [31:0] w_data_q;
  logic [3:0]  w_strb_q;
  logic        bvalid_r;
  logic [1:0]  bresp_r;

  logic        wr_exec;
  logic        pm_in_both;

  assign wr_exec = aw_pend & w_pend;

  // PMREQ RESPONSE_N and GO cannot be sent together: both would claim
  // cpm6_pm_in[32:2] for their LTR. Such a write gets SLVERR and no pulse.
  assign pm_in_both = wr_exec && aw_addr_q == ADDR_PM_IN_LO && w_strb_q[0] &&
                      w_data_q[0] && w_data_q[1];

  assign s_axil_awready = ~aw_pend & ~bvalid_r;
  assign s_axil_wready  = ~w_pend  & ~bvalid_r;
  assign s_axil_bvalid  = bvalid_r;
  assign s_axil_bresp   = bresp_r;

  always_ff @(posedge s_axi_aclk) begin
    if (!s_axi_aresetn) begin
      aw_pend   <= 1'b0;
      w_pend    <= 1'b0;
      bvalid_r  <= 1'b0;
    end else begin
      // AW channel
      if (s_axil_awvalid && s_axil_awready) begin
        aw_pend   <= 1'b1;
        aw_addr_q <= s_axil_awaddr;
      end
      else if (wr_exec)
        aw_pend <= 1'b0;

      // W channel
      if (s_axil_wvalid && s_axil_wready) begin
        w_pend   <= 1'b1;
        w_data_q <= s_axil_wdata;
        w_strb_q <= s_axil_wstrb;
      end
      else if (wr_exec)
        w_pend <= 1'b0;

      // B channel
      if (wr_exec)
        bvalid_r <= 1'b1;
      else if (s_axil_bready)
        bvalid_r <= 1'b0;
    end
  end

  // BRESP is only observed while bvalid_r is high, so it needs no reset.
  always_ff @(posedge s_axi_aclk) begin
    if (wr_exec)
      bresp_r <= pm_in_both ? 2'b10 : 2'b00;
  end

  // -------------------------------------------------------------------------
  // PM_IN_LO pulse generation — reg_pm_in_lo_pulse is high for exactly one
  // cycle after a write, reflecting only the bits written as 1 (masked by
  // wstrb); it self-clears every cycle that isn't itself a PM_IN_LO write.
  // A rejected write (bits 0 and 1 together) produces no pulse.
  // -------------------------------------------------------------------------
  always_ff @(posedge s_axi_aclk) begin
    if (!s_axi_aresetn) begin
      reg_pm_in_lo_pulse <= '0;
    end
    else if (wr_exec && aw_addr_q == ADDR_PM_IN_LO && !pm_in_both) begin
      reg_pm_in_lo_pulse[7:0]   <= w_strb_q[0] ? w_data_q[7:0]   : 8'h00;
      reg_pm_in_lo_pulse[15:8]  <= w_strb_q[1] ? w_data_q[15:8]  : 8'h00;
      reg_pm_in_lo_pulse[23:16] <= w_strb_q[2] ? w_data_q[23:16] : 8'h00;
      reg_pm_in_lo_pulse[31:24] <= w_strb_q[3] ? w_data_q[31:24] : 8'h00;
    end else begin
      reg_pm_in_lo_pulse <= '0;
    end
  end

  // -------------------------------------------------------------------------
  // PM_OUT_STICKY_LO/HI R/WC sticky latch — each bit sets as soon as the
  // matching cpm6_pm_out bit pulses and holds until software writes a 1 to
  // that bit to clear it. A hardware set on the same cycle as a software
  // clear takes priority, so a new event can never be silently swallowed by
  // a racing clear.
  // -------------------------------------------------------------------------
  always_ff @(posedge s_axi_aclk) begin
    if (!s_axi_aresetn) begin
      reg_pm_out_sticky[31:0] <= '0;
    end else begin
      for (int i = 0; i < 32; i++) begin
        if (pm_out_evt[i])
          reg_pm_out_sticky[i] <= 1'b1;
        else if (wr_exec && aw_addr_q == ADDR_PM_OUT_STICKY_LO &&
                 w_strb_q[i/8] && w_data_q[i])
          reg_pm_out_sticky[i] <= 1'b0;
      end
    end
  end

  always_ff @(posedge s_axi_aclk) begin
    if (!s_axi_aresetn)
      reg_pm_out_sticky[32] <= 1'b0;
    else if (pm_out_evt[32])
      reg_pm_out_sticky[32] <= 1'b1;
    else if (wr_exec && aw_addr_q == ADDR_PM_OUT_STICKY_HI && w_strb_q[0] && w_data_q[0])
      reg_pm_out_sticky[32] <= 1'b0;
  end

  // -------------------------------------------------------------------------
  // PM_OUT_LTR capture — the LTR of the most recent PMREQ. It is only read
  // while PM_OUT_STICKY_LO[0] is set (see the read mux), which is the valid
  // qualifier, so it needs no reset.
  // -------------------------------------------------------------------------
  always_ff @(posedge s_axi_aclk) begin
    if (cpm6_pm_out[0])
      reg_pm_out_ltr <= cpm6_pm_out[32:1];
  end

  // -------------------------------------------------------------------------
  // VIRAL_IRQ_STATUS R/WC sticky latch — sets when cpm6_rx_viral_rcvd is
  // seen high and holds until software writes a 1 to bit 0. Hardware set
  // wins over a same-cycle clear.
  // -------------------------------------------------------------------------
  always_ff @(posedge s_axi_aclk) begin
    if (!s_axi_aresetn)
      reg_viral_irq_sts <= 1'b0;
    else if (cpm6_rx_viral_rcvd)
      reg_viral_irq_sts <= 1'b1;
    else if (wr_exec && aw_addr_q == ADDR_VIRAL_IRQ_STATUS &&
             w_strb_q[0] && w_data_q[0])
      reg_viral_irq_sts <= 1'b0;
  end

  // -------------------------------------------------------------------------
  // Interrupt outputs — registered so the wide PM reduction does not sit on
  // the output path; costs one cycle of latency.
  // -------------------------------------------------------------------------
  always_ff @(posedge s_axi_aclk) begin
    if (!s_axi_aresetn) begin
      rx_viral_irq   <= 1'b0;
      pm_out_msg_irq <= 1'b0;
    end
    else begin
      rx_viral_irq   <= reg_viral_irq_sts & reg_viral_irq_en;
      pm_out_msg_irq <= |(reg_pm_out_sticky & reg_pm_irq_en);
    end
  end

  // -------------------------------------------------------------------------
  // Register write execution (fires one cycle after both AW and W captured)
  // -------------------------------------------------------------------------
  always_ff @(posedge s_axi_aclk) begin
    if (!s_axi_aresetn) begin
      reg_pm_in_hi     <= '0;
      reg_tx_viral     <= 1'b0;
      reg_viral_irq_en <= 1'b0;
      reg_pm_irq_en    <= '0;
      reg_pmreq_rsp_ltr <= '0;
      reg_pmreq_go_ltr  <= '0;
    end
    else if (wr_exec) begin
      case (aw_addr_q)
        ADDR_PM_IN_HI: begin
          if (w_strb_q[0]) reg_pm_in_hi <= w_data_q[1:0];
        end
        ADDR_VIRAL: begin
          if (w_strb_q[0]) reg_tx_viral <= w_data_q[0];
        end
        ADDR_VIRAL_IRQ_EN: begin
          if (w_strb_q[0]) reg_viral_irq_en <= w_data_q[0];
        end
        ADDR_PM_IRQ_EN_LO: begin
          for (int i = 0; i < 4; i++) begin
            if (w_strb_q[i])
              reg_pm_irq_en[i*8 +: 8] <= w_data_q[i*8 +: 8];
          end
        end
        ADDR_PM_IRQ_EN_HI: begin
          if (w_strb_q[0]) reg_pm_irq_en[32] <= w_data_q[0];
        end
        ADDR_PMREQ_RSP_LTR: begin
          if (w_strb_q[0]) reg_pmreq_rsp_ltr[7:0]   <= w_data_q[7:0];
          if (w_strb_q[1]) reg_pmreq_rsp_ltr[15:8]  <= w_data_q[15:8];
          if (w_strb_q[2]) reg_pmreq_rsp_ltr[23:16] <= w_data_q[23:16];
          if (w_strb_q[3]) reg_pmreq_rsp_ltr[30:24] <= w_data_q[30:24];
        end
        ADDR_PMREQ_GO_LTR: begin
          if (w_strb_q[0]) reg_pmreq_go_ltr[7:0]   <= w_data_q[7:0];
          if (w_strb_q[1]) reg_pmreq_go_ltr[15:8]  <= w_data_q[15:8];
          if (w_strb_q[2]) reg_pmreq_go_ltr[23:16] <= w_data_q[23:16];
          if (w_strb_q[3]) reg_pmreq_go_ltr[30:24] <= w_data_q[30:24];
        end
        default: ; // RO, WO-pulse (PM_IN_LO handled above), and unknown addresses
      endcase
    end
  end

  // -------------------------------------------------------------------------
  // Read path
  // -------------------------------------------------------------------------
  logic [31:0] rd_data_mux;

  always_comb begin
    case (s_axil_araddr)
      ADDR_PM_IN_LO:         rd_data_mux = 32'h0000_0000; // write-only
      ADDR_PM_IN_HI:         rd_data_mux = 32'h0000_0000; // write-only
      ADDR_PM_OUT_STICKY_LO: rd_data_mux = reg_pm_out_sticky[31:0];
      ADDR_PM_OUT_STICKY_HI: rd_data_mux = {31'b0, reg_pm_out_sticky[32]};
      ADDR_PM_OUT_LO:        rd_data_mux = cpm6_pm_out[31:0];
      ADDR_PM_OUT_HI:        rd_data_mux = {31'b0, cpm6_pm_out[32]};
      ADDR_VIRAL:            rd_data_mux = {27'b0, cpm6_rx_viral_rcvd, 2'b0,
                                             cpm6_tx_viral_sent, reg_tx_viral};
      ADDR_VIRAL_IRQ_STATUS: rd_data_mux = {31'b0, reg_viral_irq_sts};
      ADDR_VIRAL_IRQ_EN:     rd_data_mux = {31'b0, reg_viral_irq_en};
      ADDR_PM_IRQ_EN_LO:     rd_data_mux = reg_pm_irq_en[31:0];
      ADDR_PM_IRQ_EN_HI:     rd_data_mux = {31'b0, reg_pm_irq_en[32]};
      ADDR_PM_OUT_LTR:       rd_data_mux = reg_pm_out_sticky[0] ?
                                           reg_pm_out_ltr : 32'h0000_0000;
      ADDR_PMREQ_RSP_LTR:    rd_data_mux = {1'b0, reg_pmreq_rsp_ltr};
      ADDR_PMREQ_GO_LTR:     rd_data_mux = {1'b0, reg_pmreq_go_ltr};
      default:               rd_data_mux = 32'hDEAD_DEAD;
    endcase
  end

  assign s_axil_arready = ~s_axil_rvalid;
  assign s_axil_rresp   = 2'b00;

  always_ff @(posedge s_axi_aclk) begin
    if (!s_axi_aresetn) begin
      s_axil_rvalid <= 1'b0;
      s_axil_rdata  <= '0;
    end
    else if (s_axil_arvalid && s_axil_arready) begin
      s_axil_rvalid <= 1'b1;
      s_axil_rdata  <= rd_data_mux;
    end
    else if (s_axil_rready) begin
      s_axil_rvalid <= 1'b0;
    end
  end

endmodule

// AUTHOR : -REDACTED-
/* DESCRIPTION 
 * This class configures the DUT as RP and VIP as EP and instructs both to 
 * link up in PCIe mode so tests need not worry about these common settings.
|*/

class base_rp_test extends test_enum;

  `uvm_component_utils(base_rp_test)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  logic [1:0] dut_ctrlr_en;

  virtual function void end_of_elaboration_phase(uvm_phase phase);
    int          parg_en;
    logic [47:0] parg_ecam;
    super.end_of_elaboration_phase(phase);
    // Default each DUT controller to enabled, which affects CDO programming
    // Extended tests should set these members before this phase
    if ($value$plusargs("CTRLR0_EN=%b", parg_en)) dut_ctrlr_en[0] = parg_en;
    else if (dut_ctrlr_en[0]===1'bx)              dut_ctrlr_en[0] = 1'b1;
    if ($value$plusargs("CTRLR1_EN=%b", parg_en)) dut_ctrlr_en[1] = parg_en;
    else if (dut_ctrlr_en[1]===1'bx)              dut_ctrlr_en[1] = 1'b1;
    // ECAM base priority: +ECAM_BASE=0x<hex> plusarg, then a value set by an
    // extended test before this phase, then the common default
    if ($value$plusargs("ECAM_BASE=0x%h", parg_ecam)) bus_enum.ecam_base = parg_ecam;
    else if (bus_enum.ecam_base==='x)                 bus_enum.ecam_base = 'hE000_0000;
    // Basic setup
    for (int ii=0; ii<2; ii++) begin
      // DUT as RP
      dut_cfg.ctrlr_en[ii] = dut_ctrlr_en[ii];
      dut_cfg.port_ctl[ii] = generic_config::PCIE;
      dut_cfg.pcie_cfg[ii].pcie_cap.pcie_cap.dev_port_type = pcie_config::RP;
      // VIP as EP
      vip_cfg.ctrlr_en[ii] = 1'b1;
      vip_cfg.port_ctl[ii] = generic_config::PCIE;
      vip_cfg.pcie_cfg[ii].pcie_cap.pcie_cap.dev_port_type = pcie_config::EP;
    end
    if (&dut_ctrlr_en)
      `uvm_fatal(get_type_name, "Dual controller RP DUT not supported yet")
  endfunction

endclass

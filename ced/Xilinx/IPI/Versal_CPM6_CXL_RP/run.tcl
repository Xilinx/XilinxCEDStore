# ########################################################################
# Copyright (C) 2026, Advanced Micro Devices, Inc. All rights reserved

# Licensed under the Apache License, Version 2.0 (the "License"). You may
# not use this file except in compliance with the License. A copy of the
# License is located at

 # http://www.apache.org/licenses/LICENSE-2.0

# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS, WITHOUT
# WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the
# License for the specific language governing permissions and limitations
# under the License.
# ########################################################################
proc createDesign {design_name options} {  

  variable currentDir

  ##################################################################
  # PERSONA (CED's "Design Persona" dropdown, PERSONA)
  ##################################################################
  # HW_Designer    : JTAG/xsdb-driven design, optional simulation (default,
  #                  the behavior before personas existed).
  # Embedded_Linux : AMD EDF base design with this CED layered on top; boots
  #                  Linux on the APU. No simulation, no xsdb scripts.
  set persona "HW_Designer"
  if { [dict exists $options PERSONA.VALUE] } {
    set persona [dict get $options PERSONA.VALUE]
  }
  if { $persona ni {HW_Designer Embedded_Linux} } {
    error "Unknown PERSONA \"$persona\" (expected HW_Designer or Embedded_Linux)"
  }
  set is_linux [expr {$persona eq "Embedded_Linux"}]
  puts "INFO: PERSONA $persona is selected"

  ##################################################################
  # RTL MODULEs
  ##################################################################
  set rtl_files [glob $currentDir/src/*.sv]
  if { $is_linux } {
    # The board LEDs/pushbuttons/DIP switches are driven by the EDF base's
    # axi_gpio blocks, so the custom external GPIO block is not used.
    set rtl_files [lsearch -all -inline -not -glob $rtl_files */gpio_ext_*.sv]
  }
  add_files -norecurse $rtl_files
  update_compile_order -fileset sources_1

  ##################################################################
  # CONSTRAINTS
  ##################################################################
  # The only constraints are the VPK360 external GPIO pins (HW_Designer only;
  # the EDF base's board flow constrains its own pins).
  if { !$is_linux } {
    add_files -fileset constrs_1 -norecurse [glob $currentDir/src/constr/*.xdc]
  }

  ##################################################################
  # IP REPOs
  ##################################################################
  set_property ip_repo_paths [list $currentDir/src/ip_repo] [current_project]
  update_ip_catalog -rebuild

  ##################################################################
  # DESIGN PROCs													 
  ##################################################################
  
  set_property target_language Verilog [current_project]

  set bCheckIPsPassed 1
  ##################################################################
  # CHECK IPs
  ##################################################################
  set bCheckIPs 1
  if { $bCheckIPs == 1 } {
     set list_check_ips "\
  xilinx.com:ip:ps_wizard:*\
  xilinx.com:ip:xpm_cdc_gen:*\
  xilinx.com:ip:axi_noc2:*\
  xilinx.com:ip:smartconnect:*\
  xilinx.com:user:pl_axi_cpi_bridge:*\
  xilinx.com:user:custom_axi_tg:*\
  xilinx.com:inline_hdl:ilconstant:*\
  "

     set list_ips_missing ""
     common::send_gid_msg -ssname BD::TCL -id 2011 -severity "INFO" "Checking if the following IPs exist in the project's IP catalog: $list_check_ips ."

     foreach ip_vlnv $list_check_ips {
        set ip_obj [get_ipdefs -all $ip_vlnv]
        if { $ip_obj eq "" } {
           lappend list_ips_missing $ip_vlnv
        }
     }

     if { $list_ips_missing ne "" } {
        catch {common::send_gid_msg -ssname BD::TCL -id 2012 -severity "ERROR" "The following IPs are not found in the IP Catalog:\n  $list_ips_missing\n\nResolution: Please add the repository containing the IP(s) to the project." }
        set bCheckIPsPassed 0
     }

  }

  ##################################################################
  # CHECK Modules
  ##################################################################
  set bCheckModules 1
  if { $bCheckModules == 1 } {
     set list_check_mods "\
  axil_gpio4\
  gpio_ext_axil_slave\
  freerun_cnt32\
  uram_sdp_4Kx44\
  cpi_f2a_req_passthrough\
  cpi_f2a_data_passthrough\
  cpi_a2f_data_passthrough\
  cpi_a2f_rsp_passthrough\
  cpi_perf_snapshot\
  axil_cxl_pm_viral\
  "
     if { $is_linux } {
       set list_check_mods [lsearch -all -inline -not -exact $list_check_mods gpio_ext_axil_slave]
     }

     set list_mods_missing ""
     common::send_gid_msg -ssname BD::TCL -id 2020 -severity "INFO" "Checking if the following modules exist in the project's sources: $list_check_mods ."

     foreach mod_vlnv $list_check_mods {
        if { [can_resolve_reference $mod_vlnv] == 0 } {
           lappend list_mods_missing $mod_vlnv
        }
     }

     if { $list_mods_missing ne "" } {
        catch {common::send_gid_msg -ssname BD::TCL -id 2021 -severity "ERROR" "The following module(s) are not found in the project: $list_mods_missing" }
        common::send_gid_msg -ssname BD::TCL -id 2022 -severity "INFO" "Please add source files for the missing module(s) above."
        set bCheckIPsPassed 0
     }
  }

  if { $bCheckIPsPassed != 1 } {
    common::send_gid_msg -ssname BD::TCL -id 2023 -severity "WARNING" "Will not continue with creation of design due to the error(s) above."
    return 3
  }

  # Hierarchical cell: cxl_datapath_<brdg_id> (one per active CPI interface,
  # brdg_id 0..NUM_CPI-1)
  proc create_hier_cell_cxl_datapath { parentCell nameHier brdg_id } {

    variable script_folder

    if { $parentCell eq "" || $nameHier eq "" } {
       catch {common::send_gid_msg -ssname BD::TCL -id 2092 -severity "ERROR" "create_hier_cell_cxl_datapath() - Empty argument(s)!"}
       return
    }

    # Get object for parentCell
    set parentObj [get_bd_cells $parentCell]
    if { $parentObj == "" } {
       catch {common::send_gid_msg -ssname BD::TCL -id 2090 -severity "ERROR" "Unable to find parent cell <$parentCell>!"}
       return
    }

    # Make sure parentObj is hier blk
    set parentType [get_property TYPE $parentObj]
    if { $parentType ne "hier" } {
       catch {common::send_gid_msg -ssname BD::TCL -id 2091 -severity "ERROR" "Parent <$parentObj> has TYPE = <$parentType>. Expected to be <hier>."}
       return
    }

    # Save current instance; Restore later
    set oldCurInst [current_bd_instance .]

    # Set parent object as current
    current_bd_instance $parentObj

    # Create cell and set as current instance
    set hier_obj [create_bd_cell -type hier $nameHier]
    current_bd_instance $hier_obj

    # Create interface pins
    create_bd_intf_pin -mode Master -vlnv xilinx.com:display_cpm6:cpi_req_rtl:1.0 f2a_req

    create_bd_intf_pin -mode Master -vlnv xilinx.com:display_cpm6:cpi_data_rtl:1.0 f2a_dat

    create_bd_intf_pin -mode Slave -vlnv xilinx.com:display_cpm6:cpi_rsp_rtl:1.0 a2f_rsp

    create_bd_intf_pin -mode Slave -vlnv xilinx.com:display_cpm6:cpi_data_rtl:1.0 a2f_dat

    create_bd_intf_pin -mode Slave -vlnv xilinx.com:interface:aximm_rtl:1.0 s_axil


    # Create pins
    create_bd_pin -dir I -type clk m_axi_aclk
    create_bd_pin -dir I -type rst s_axi_aresetn
    create_bd_pin -dir I -type clk axil_clk
    create_bd_pin -dir I -type rst axil_rstn
    create_bd_pin -dir I           tg_start

    # Create instance: pl_axi_cpi_bridge_<brdg_id>, and set properties
    set pl_axi_cpi_bridge [ create_bd_cell -type ip -vlnv xilinx.com:user:pl_axi_cpi_bridge pl_axi_cpi_bridge_${brdg_id} ]
    set_property -dict [list \
      CONFIG.AXI_ID_WIDTH {2} \
      CONFIG.BRDG_ID $brdg_id \
      CONFIG.RROB_DEPTH {16} \
      CONFIG.WROB_DEPTH {16} \
    ] $pl_axi_cpi_bridge

    # Create instance: ilconstant_0, and set properties (ties off the
    # unused a2f_dat_emd metadata input on the bridge)
    set ilconstant_0 [ create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconstant ilconstant_0 ]
    set_property -dict [list \
      CONFIG.CONST_VAL {0} \
      CONFIG.CONST_WIDTH {32} \
    ] $ilconstant_0

    # Create instance: custom_axi_tg_<brdg_id>, and set properties
    set custom_axi_tg [ create_bd_cell -type ip -vlnv xilinx.com:user:custom_axi_tg custom_axi_tg_${brdg_id} ]
    set_property -dict [list \
      CONFIG.AXI_ID_WIDTH {2} \
      CONFIG.EXTERNAL_START_EN {1} \
    ] $custom_axi_tg

    # Create interface connections
    connect_bd_intf_net -intf_net custom_axi_tg_${brdg_id}_m_axi [get_bd_intf_pins custom_axi_tg_${brdg_id}/m_axi] [get_bd_intf_pins pl_axi_cpi_bridge_${brdg_id}/s_axi]
    connect_bd_intf_net -intf_net custom_axi_tg_${brdg_id}_s_axil [get_bd_intf_pins s_axil] [get_bd_intf_pins custom_axi_tg_${brdg_id}/s_axil]
    connect_bd_intf_net -intf_net pl_axi_cpi_bridge_${brdg_id}_f2a_dat [get_bd_intf_pins f2a_dat] [get_bd_intf_pins pl_axi_cpi_bridge_${brdg_id}/f2a_dat]
    connect_bd_intf_net -intf_net pl_axi_cpi_bridge_${brdg_id}_f2a_req [get_bd_intf_pins f2a_req] [get_bd_intf_pins pl_axi_cpi_bridge_${brdg_id}/f2a_req]
    connect_bd_intf_net -intf_net ps_wizard_0_cxl1_cpi${brdg_id}_a2f_data [get_bd_intf_pins a2f_dat] [get_bd_intf_pins pl_axi_cpi_bridge_${brdg_id}/a2f_dat]
    connect_bd_intf_net -intf_net ps_wizard_0_cxl1_cpi${brdg_id}_a2f_rsp [get_bd_intf_pins a2f_rsp] [get_bd_intf_pins pl_axi_cpi_bridge_${brdg_id}/a2f_rsp]

    # Create port connections
    connect_bd_net -net cxl1_clk  [get_bd_pins m_axi_aclk] \
    [get_bd_pins custom_axi_tg_${brdg_id}/m_axi_aclk] \
    [get_bd_pins pl_axi_cpi_bridge_${brdg_id}/s_axi_aclk]
    connect_bd_net -net cxl1_rstn  [get_bd_pins s_axi_aresetn] \
    [get_bd_pins pl_axi_cpi_bridge_${brdg_id}/s_axi_aresetn] \
    [get_bd_pins custom_axi_tg_${brdg_id}/m_axi_aresetn]
    connect_bd_net -net axil_clk  [get_bd_pins axil_clk] \
    [get_bd_pins custom_axi_tg_${brdg_id}/s_axil_aclk]
    connect_bd_net -net axil_rstn  [get_bd_pins axil_rstn] \
    [get_bd_pins custom_axi_tg_${brdg_id}/s_axil_aresetn]
    connect_bd_net -net ilconstant_0_dout  [get_bd_pins ilconstant_0/dout] \
    [get_bd_pins pl_axi_cpi_bridge_${brdg_id}/a2f_dat_emd]
    connect_bd_net -net tg_start  [get_bd_pins tg_start] \
    [get_bd_pins custom_axi_tg_${brdg_id}/i_start]

    # Restore current instance
    current_bd_instance $oldCurInst
  }

  # Adds a module-reference cell, reporting the same errors the
  # Vivado-generated instantiation blocks do on failure.
  proc add_module_ref { block_name cell_name } {
    if { [catch {set cell [create_bd_cell -type module -reference $block_name $cell_name] } errmsg] } {
       catch {common::send_gid_msg -ssname BD::TCL -id 2095 -severity "ERROR" "Unable to add referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
       return ""
    } elseif { $cell eq "" } {
       catch {common::send_gid_msg -ssname BD::TCL -id 2096 -severity "ERROR" "Unable to referenced block <$block_name>. Please add the files for ${block_name}'s definition into the project."}
       return ""
    }
    return $cell
  }

  # Hierarchical cell: perf_measurement
  # The whole CPI perf-monitor pipeline: cpi_passthrough (tap valid/tag)
  # -> cpi_perf_snapshot ({cnt,tag} concat) -> uram_sdp_4Kx44, fed by
  # smartconnect_1 on the AXI-Lite side. Each passthrough's two interface
  # sides are exposed at this hierarchy's own boundary as cpiN_<iface>_ps
  # (connects up to ps_wizard_0) and cpiN_<iface>_cxl (connects up to
  # cxl_datapath_N), so root only has to wire this hierarchy in between
  # the two, same as it always did directly.
  proc create_hier_cell_perf_measurement { parentCell nameHier num_cpi } {

    variable script_folder

    if { $parentCell eq "" || $nameHier eq "" } {
       catch {common::send_gid_msg -ssname BD::TCL -id 2092 -severity "ERROR" "create_hier_cell_perf_measurement() - Empty argument(s)!"}
       return
    }

    # Get object for parentCell
    set parentObj [get_bd_cells $parentCell]
    if { $parentObj == "" } {
       catch {common::send_gid_msg -ssname BD::TCL -id 2090 -severity "ERROR" "Unable to find parent cell <$parentCell>!"}
       return
    }

    # Make sure parentObj is hier blk
    set parentType [get_property TYPE $parentObj]
    if { $parentType ne "hier" } {
       catch {common::send_gid_msg -ssname BD::TCL -id 2091 -severity "ERROR" "Parent <$parentObj> has TYPE = <$parentType>. Expected to be <hier>."}
       return
    }

    # Save current instance; Restore later
    set oldCurInst [current_bd_instance .]

    # Set parent object as current
    current_bd_instance $parentObj

    # Create cell and set as current instance
    set hier_obj [create_bd_cell -type hier $nameHier]
    current_bd_instance $hier_obj

    # iface -> {passthrough_module vlnv intf_tag naming_offset cxl_is_master}
    #   naming_offset picks uram_sdp_4Kx44_<idx> (idx = cpi*4 + offset)
    #   cxl_is_master: cxl_datapath_N's own pin is -mode Master for
    #   f2a_req/f2a_data (bridge drives them) and -mode Slave for
    #   a2f_data/a2f_rsp (bridge receives them). This hierarchy's own
    #   boundary pins connect internally, not to cxl_datapath_N directly,
    #   so their mode must match the passthrough port wired to them
    #   (S_<tag> is always Slave, M_<tag> is always Master) - see below.
    set perf_iface_map {
      f2a_req  {cpi_f2a_req_passthrough  xilinx.com:display_cpm6:cpi_req_rtl:1.0  F2A_REQ  0 1}
      f2a_data {cpi_f2a_data_passthrough xilinx.com:display_cpm6:cpi_data_rtl:1.0 F2A_DATA 1 1}
      a2f_data {cpi_a2f_data_passthrough xilinx.com:display_cpm6:cpi_data_rtl:1.0 A2F_DATA 2 0}
      a2f_rsp  {cpi_a2f_rsp_passthrough  xilinx.com:display_cpm6:cpi_rsp_rtl:1.0  A2F_RSP  3 0}
    }

    # Create interface pins
    create_bd_intf_pin -mode Slave -vlnv xilinx.com:interface:aximm_rtl:1.0 S00_AXI

    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      foreach {iface spec} $perf_iface_map {
        lassign $spec pt_block vlnv intf_tag naming_offset cxl_is_master
        # Boundary pin mode must match whatever it's wired to internally
        # below: cxl_is_master -> _cxl gets S_<tag> (Slave), _ps gets
        # M_<tag> (Master); otherwise the reverse.
        set cxl_mode [expr {$cxl_is_master ? "Slave" : "Master"}]
        set ps_mode  [expr {$cxl_is_master ? "Master" : "Slave"}]
        create_bd_intf_pin -mode $cxl_mode -vlnv $vlnv "cpi${cpi}_${iface}_cxl"
        create_bd_intf_pin -mode $ps_mode  -vlnv $vlnv "cpi${cpi}_${iface}_ps"
      }
    }

    # Create pins
    create_bd_pin -dir I -type clk clk
    create_bd_pin -dir I -type clk axil_clk

    # Create instance: freerun_cnt32_0
    set freerun_cnt32_0 [add_module_ref freerun_cnt32 freerun_cnt32_0]

    # Create instance: smartconnect_1, and set properties
    set smartconnect_1 [ create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect smartconnect_1 ]
    set_property -dict [list \
      CONFIG.HAS_ARESETN {0} \
      CONFIG.NUM_CLKS {2} \
      CONFIG.NUM_MI [expr {$num_cpi * 4}] \
      CONFIG.NUM_SI {1} \
    ] $smartconnect_1

    # Create instance: uram_sdp_4Kx44_0..15
    for {set i 0} {$i < [expr {$num_cpi * 4}]} {incr i} {
      add_module_ref uram_sdp_4Kx44 "uram_sdp_4Kx44_${i}"
    }

    # Create instance: cpiN_<iface>_passthrough / _snapshot
    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      foreach {iface spec} $perf_iface_map {
        lassign $spec pt_block vlnv intf_tag naming_offset cxl_is_master
        add_module_ref $pt_block "cpi${cpi}_${iface}_passthrough"
        add_module_ref cpi_perf_snapshot "cpi${cpi}_${iface}_snapshot"
      }
    }

    # Create interface connections
    connect_bd_intf_net -intf_net perf_measurement_S00_AXI [get_bd_intf_pins S00_AXI] [get_bd_intf_pins smartconnect_1/S00_AXI]
    for {set i 0} {$i < [expr {$num_cpi * 4}]} {incr i} {
      connect_bd_intf_net -intf_net uram_sdp_4Kx44_${i}_s_axil \
        [get_bd_intf_pins smartconnect_1/M[format %02d $i]_AXI] \
        [get_bd_intf_pins uram_sdp_4Kx44_${i}/s_axil]
    }

    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      foreach {iface spec} $perf_iface_map {
        lassign $spec pt_block vlnv intf_tag naming_offset cxl_is_master
        set pt_name "cpi${cpi}_${iface}_passthrough"

        if { $cxl_is_master } {
          connect_bd_intf_net -intf_net ${pt_name}_s \
            [get_bd_intf_pins cpi${cpi}_${iface}_cxl] \
            [get_bd_intf_pins ${pt_name}/S_${intf_tag}]
          connect_bd_intf_net -intf_net ${pt_name}_m \
            [get_bd_intf_pins ${pt_name}/M_${intf_tag}] \
            [get_bd_intf_pins cpi${cpi}_${iface}_ps]
        } else {
          connect_bd_intf_net -intf_net ${pt_name}_s \
            [get_bd_intf_pins cpi${cpi}_${iface}_ps] \
            [get_bd_intf_pins ${pt_name}/S_${intf_tag}]
          connect_bd_intf_net -intf_net ${pt_name}_m \
            [get_bd_intf_pins ${pt_name}/M_${intf_tag}] \
            [get_bd_intf_pins cpi${cpi}_${iface}_cxl]
        }
      }
    }

    # Create port connections
    # aclk = AXI-Lite (peripheral) side, aclk1 = URAM (cxl) side
    connect_bd_net [get_bd_pins axil_clk] [get_bd_pins smartconnect_1/aclk]
    connect_bd_net [get_bd_pins clk]      [get_bd_pins smartconnect_1/aclk1]
    connect_bd_net [get_bd_pins clk] [get_bd_pins freerun_cnt32_0/clk]
    for {set i 0} {$i < [expr {$num_cpi * 4}]} {incr i} {
      connect_bd_net [get_bd_pins clk] [get_bd_pins uram_sdp_4Kx44_${i}/clk]
    }

    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      foreach {iface spec} $perf_iface_map {
        lassign $spec pt_block vlnv intf_tag naming_offset cxl_is_master
        set uram_idx [expr {$cpi * 4 + $naming_offset}]

        set pt_name   "cpi${cpi}_${iface}_passthrough"
        set snap_name "cpi${cpi}_${iface}_snapshot"
        set uram_name "uram_sdp_4Kx44_${uram_idx}"

        connect_bd_net [get_bd_pins ${pt_name}/is_valid] [get_bd_pins ${snap_name}/valid]
        connect_bd_net [get_bd_pins ${pt_name}/HDRtag]    [get_bd_pins ${snap_name}/tag]
        connect_bd_net [get_bd_pins freerun_cnt32_0/cnt]  [get_bd_pins ${snap_name}/cnt]
        connect_bd_net [get_bd_pins ${snap_name}/write]   [get_bd_pins ${uram_name}/write]
        connect_bd_net [get_bd_pins ${snap_name}/concat]  [get_bd_pins ${uram_name}/wdata]
      }
    }

    # Restore current instance
    current_bd_instance $oldCurInst
  }


  # Root design for the HW_Designer persona (standalone, no DDR, JTAG/xsdb
  # driven). The Embedded_Linux persona uses create_root_design_linux below.
  proc create_root_design_hw { parentCell design_name temp_options} {

    puts "INFO: Start of create_root_design_hw"
    set board_name [get_property BOARD_NAME [current_board]]
    set board_part [get_property NAME [current_board_part]]
    set fpga_part  [get_property PART_NAME [current_board_part]]
    set board_rev  [get_property COMPATIBLE_BOARD_REVISIONS [get_boards -of_objects [current_board_part]]]
    puts "INFO: BOARD_NAME $board_name is selected"
    puts "INFO: BOARD_PART $board_part is selected"
    puts "INFO: PART_NAME $fpga_part is selected"

    # Number of active CPI (CXL protocol agent) interfaces, driven by the
    # CED's "Number of CPI Interfaces" dropdown (NUM_CPI). Defaults to 4
    # (the prior fixed behavior) when not supplied.
    set num_cpi 4
    if { [dict exists $temp_options NUM_CPI.VALUE] } {
      set num_cpi [dict get $temp_options NUM_CPI.VALUE]
    }
    puts "INFO: NUM_CPI $num_cpi is selected"

    # CXL revision, driven by the CED's "CXL Revision" dropdown (CXL_REV).
    # Defaults to 3.1 (the prior fixed behavior) when not supplied. CXL 2.0
    # caps the link at Gen5x8 and needs a slower PL0/PL2 reference clock to
    # match the reduced link bandwidth and ease timing.
    set cxl_rev "3.1"
    if { [dict exists $temp_options CXL_REV.VALUE] } {
      set cxl_rev [dict get $temp_options CXL_REV.VALUE]
    }
    if { $cxl_rev eq "2.0" } {
      set cxl_protocol CXL_2_0
      set cxl_clk_mhz 250
    } else {
      set cxl_protocol CXL_3_1
      set cxl_clk_mhz 333.333
    }
    puts "INFO: CXL_REV $cxl_rev is selected ($cxl_protocol)"

  	set proj_dir  [get_property DIRECTORY [current_project]]
  	set proj_name [get_property NAME [current_project]]

    if { $parentCell eq "" } {
       set parentCell [get_bd_cells /]
    }

    # Get object for parentCell
    set parentObj [get_bd_cells $parentCell]
    if { $parentObj == "" } {
       catch {common::send_gid_msg -ssname BD::TCL -id 2090 -severity "ERROR" "Unable to find parent cell <$parentCell>!"}
       return
    }

    # Make sure parentObj is hier blk
    set parentType [get_property TYPE $parentObj]
    if { $parentType ne "hier" } {
       catch {common::send_gid_msg -ssname BD::TCL -id 2091 -severity "ERROR" "Parent <$parentObj> has TYPE = <$parentType>. Expected to be <hier>."}
       return
    }

    # Save current instance; Restore later
    set oldCurInst [current_bd_instance .]

    # Set parent object as current
    current_bd_instance $parentObj


    # Create interface ports
    set CTRL1_GT_0 [ create_bd_intf_port -mode Master -vlnv xilinx.com:interface:gt_rtl:1.0 CTRL1_GT_0 ]

    set ctrl1_gt_refclk_0 [ create_bd_intf_port -mode Slave -vlnv xilinx.com:interface:diff_clock_rtl:1.0 ctrl1_gt_refclk_0 ]


    # Create ports

    # Create instance: ps_wizard_0, and set properties.
    #   Clocks: PL0 = peripheral/CSR clock (100 MHz), PL1 = pcie1_clk
    #   (200 MHz), PL2 = CXL clock (cxl1_clk). The PL peripherals are reached
    #   from the PS through FPD_AXI_PL (no NoC).
    set ps_wizard_0 [ create_bd_cell -type ip -vlnv xilinx.com:ip:ps_wizard ps_wizard_0 ]
    set_property -dict [list \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_LINK_WIDTH) {X8} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_MODE) {BRIDGE} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_NUM_INBOUND_REGIONS) {0} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_NUM_MMIO_APERTURES) {0} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_NUM_OUTBOUND_REGIONS) {6} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_NUM_PS_APERTURES) {5} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION0_BASEADDR) {0x0006_0000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION0_LIMITADDR) {0x0006_000F_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION0_MSG_CODE) {0x00} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION0_TARGET) {CFG_TYPE1} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION1_BASEADDR) {0x0006_0010_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION1_LIMITADDR) {0x0006_0FFF_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION1_TARGET) {CFG_TYPE0} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION2_BASEADDR) {0x0006_1000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION2_LIMITADDR) {0x0006_FFFF_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION2_TRGTADDR) {0x0006_1000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION3_BASEADDR) {0x0007_0000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION3_LIMITADDR) {0x0007_FFFF_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION3_TARGET) {MEM} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION3_TRGTADDR) {0x0007_0000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION4_BASEADDR) {0x0080_0000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION4_LIMITADDR) {0x008F_FFFF_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION4_TRGTADDR) {0x0080_0000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION5_BASEADDR) {0x0000_E000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION5_LIMITADDR) {0x0000_EFFF_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION5_TRGTADDR) {0x0000_E000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PERST) {PS_MIO_19} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PERST_DIR) {out} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PF0_BASE_CLASS) {Bridge_device} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PF0_SUB_CLASS_INTF) {PCI_to_PCI_bridge} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PF0_USE_CODE_ASSISTANT) {1} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PORT_TYPE) {CXL_RP_T3} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PROTOCOL) $cxl_protocol \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE0_BASEADDR) {0x0006_0000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE0_DEST) {ECAM} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE0_LIMITADDR) {0x0006_0FFF_FFFF} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE1_BASEADDR) {0x0006_1000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE1_DEST) {DMA} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE1_LIMITADDR) {0x0006_FFFF_FFFF} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE2_BASEADDR) {0x0007_0000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE2_DEST) {DMA} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE2_LIMITADDR) {0x0007_FFFF_FFFF} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE3_BASEADDR) {0x0080_0000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE3_DEST) {DMA} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE3_LIMITADDR) {0x008F_FFFF_FFFF} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE4_BASEADDR) {0x0000_E000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE4_DEST) {DMA} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE4_LIMITADDR) {0x0000_EFFF_FFFF} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_TYPE1_MEMBASE_MEMLIMIT_EN) {1} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_TYPE1_PREFETCHABLE_MEMBASE_MEMLIMIT) {64bit_Enabled} \
      CONFIG.CPM6_CONFIG(CPM6_CXL1_INTF) {CPI} \
      CONFIG.CPM6_CONFIG(CPM6_CXL1_NUM_AGENTS) $num_cpi \
      CONFIG.CPM6_CONFIG(PS_USE_NOC_AXI_PCIE0) {0} \
      CONFIG.PS_PMC_CONFIG(CPM6_CTRL1_LINK_WIDTH) {X8} \
      CONFIG.PS_PMC_CONFIG(CPM6_CTRL1_MODE) {BRIDGE} \
      CONFIG.PS_PMC_CONFIG(CPM6_CTRL1_PERST) {PS_MIO_19} \
      CONFIG.PS_PMC_CONFIG(CPM6_CTRL1_PERST_DIR) {out} \
      CONFIG.PS_PMC_CONFIG(CPM6_CTRL1_PROTOCOL) $cxl_protocol \
      CONFIG.PS_PMC_CONFIG(PMC_CRP_PL0_REF_CTRL_FREQMHZ) {100} \
      CONFIG.PS_PMC_CONFIG(PMC_CRP_PL1_REF_CTRL_FREQMHZ) {200} \
      CONFIG.PS_PMC_CONFIG(PMC_CRP_PL2_REF_CTRL_FREQMHZ) $cxl_clk_mhz \
      CONFIG.PS_PMC_CONFIG(PMC_MIO41) {DRIVE_STRENGTH 8mA SLEW slow PULL pullup SCHMITT 0 AUX_IO 0 USAGE GPIO OUTPUT_DATA low DIRECTION out} \
      CONFIG.PS_PMC_CONFIG(PMC_MIO40) {DRIVE_STRENGTH 8mA SLEW slow PULL pullup SCHMITT 0 AUX_IO 0 USAGE GPIO OUTPUT_DATA high DIRECTION out} \
      CONFIG.PS_PMC_CONFIG(PS_NUM_FABRIC_RESETS) {3} \
      CONFIG.PS_PMC_CONFIG(PS_SLR_ID) {0} \
      CONFIG.PS_PMC_CONFIG(PS_USE_FPD_AXI_PL) {1} \
      CONFIG.PS_PMC_CONFIG(PS_USE_NOC_AXI_PCIE0) {0} \
      CONFIG.PS_PMC_CONFIG(PS_USE_PMCPL_CLK0) {1} \
      CONFIG.PS_PMC_CONFIG(PS_USE_PMCPL_CLK1) {1} \
      CONFIG.PS_PMC_CONFIG(PS_USE_PMCPL_CLK2) {1} \
    ] $ps_wizard_0

    # Create instance: xpm_cdc_gen_0 (PL2 reset synchronized into the CXL
    # clock domain, cxl1_rstn) and xpm_cdc_gen_1 (PL0 reset synchronized into
    # the peripheral clock domain, periph_rstn)
    foreach cdc {xpm_cdc_gen_0 xpm_cdc_gen_1} {
      set c [ create_bd_cell -type ip -vlnv xilinx.com:ip:xpm_cdc_gen $cdc ]
      set_property -dict [list \
        CONFIG.CDC_TYPE {xpm_cdc_async_rst} \
        CONFIG.DEST_SYNC_FF {2} \
        CONFIG.INIT_SYNC_FF {true} \
        CONFIG.RST_ACTIVE_HIGH {false} \
      ] $c
    }

    # Create instance: ctrl_smc, the AXI-Lite crossbar fed by FPD_AXI_PL on
    # the peripheral clock. Masters:
    #   M00..M<N-1>  custom_axi_tg_N/s_axil (cxl_datapath_N)
    #   M<N>         axil_gpio4_0 (tg start triggers)
    #   M<N+1>       perf_measurement/S00_AXI
    #   M<N+2>       axil_cxl_pm_viral_0 (through smartconnect_pmv)
    #   M<N+3>       gpio_ext_axil_0
    #   M<N+4>       axi_bram_ctrl_0 (8 KB scratch BRAM)
    set ctrl_smc [ create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect ctrl_smc ]
    set_property -dict [list \
      CONFIG.NUM_CLKS {1} \
      CONFIG.NUM_MI [expr {$num_cpi + 5}] \
      CONFIG.NUM_SI {1} \
    ] $ctrl_smc

    # Create instance: smartconnect_pmv (peripheral clock -> CXL clock
    # crossing for the PM/viral block)
    set smartconnect_pmv [ create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect smartconnect_pmv ]
    set_property -dict [list \
      CONFIG.HAS_ARESETN {0} \
      CONFIG.NUM_CLKS {2} \
      CONFIG.NUM_MI {1} \
      CONFIG.NUM_SI {1} \
    ] $smartconnect_pmv

    # Create instance: cxl_datapath_0..<num_cpi-1>
    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      create_hier_cell_cxl_datapath [current_bd_instance .] cxl_datapath_${cpi} $cpi
    }

    # Create instance: axil_gpio4_0 (one individual output bit per
    # custom_axi_tg_N)
    set axil_gpio4_0 [add_module_ref axil_gpio4 axil_gpio4_0]

    # Create instance: gpio_ext_axil_0 (board LEDs, pushbuttons and DIP
    # switches; CLK_FREQ_HZ must match its clock, the 100 MHz PL0 clock)
    set gpio_ext_axil_0 [add_module_ref gpio_ext_axil_slave gpio_ext_axil_0]
    set_property -dict [list CONFIG.CLK_FREQ_HZ {100000000}] $gpio_ext_axil_0
    # Board GPIO ports (pin locations are in src/constr/gpio_ext_pins.xdc)
    create_bd_port -dir O -from 7 -to 0 gpio_led
    create_bd_port -dir I -from 4 -to 0 gpio_btn
    create_bd_port -dir I -from 3 -to 0 gpio_sw

    # Create instance: axi_bram_ctrl_0 + its BRAM (8 KB dual-port scratch
    # memory on the peripheral clock, same configuration as the EDF base's)
    set axi_bram_ctrl_0 [ create_bd_cell -type ip -vlnv xilinx.com:ip:axi_bram_ctrl axi_bram_ctrl_0 ]
    set_property -dict [list \
      CONFIG.DATA_WIDTH {32} \
      CONFIG.SINGLE_PORT_BRAM {0} \
    ] $axi_bram_ctrl_0
    apply_bd_automation -rule xilinx.com:bd_rule:bram_cntlr -config {BRAM "Auto"} [get_bd_intf_pins axi_bram_ctrl_0/BRAM_PORTA]
    apply_bd_automation -rule xilinx.com:bd_rule:bram_cntlr -config {BRAM "/axi_bram_ctrl_0_bram"} [get_bd_intf_pins axi_bram_ctrl_0/BRAM_PORTB]

    # Create instance: axil_cxl_pm_viral_0, and set properties
    set axil_cxl_pm_viral_0 [add_module_ref axil_cxl_pm_viral axil_cxl_pm_viral_0]
    set_property -dict [list \
      CONFIG.ASSOCIATED_BUSIF {s_axil} \
    ] [get_bd_pins $axil_cxl_pm_viral_0/s_axi_aclk]

    # Create instance: perf_measurement (the whole CPI perf-monitor
    # pipeline - see create_hier_cell_perf_measurement)
    create_hier_cell_perf_measurement [current_bd_instance .] perf_measurement $num_cpi

    # perf_measurement exposes two interface pins per cpi x {f2a_req,
    # f2a_data, a2f_data, a2f_rsp}: cpiN_<iface>_ps (wire to ps_wizard_0)
    # and cpiN_<iface>_cxl (wire to cxl_datapath_N's own boundary pin,
    # named differently for the *_dat interfaces below).
    set perf_cxl_pin_map {
      f2a_req  f2a_req
      f2a_data f2a_dat
      a2f_data a2f_dat
      a2f_rsp  a2f_rsp
    }

    # Create interface connections
    connect_bd_intf_net [get_bd_intf_pins ps_wizard_0/FPD_AXI_PL] [get_bd_intf_pins ctrl_smc/S00_AXI]
    connect_bd_intf_net [get_bd_intf_ports ctrl1_gt_refclk_0] [get_bd_intf_pins ps_wizard_0/ctrl1_gt_refclk]
    connect_bd_intf_net [get_bd_intf_pins ps_wizard_0/CTRL1_GT] [get_bd_intf_ports CTRL1_GT_0]
    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      connect_bd_intf_net [get_bd_intf_pins ctrl_smc/M[format %02d $cpi]_AXI] \
                          [get_bd_intf_pins cxl_datapath_${cpi}/s_axil]
    }
    connect_bd_intf_net [get_bd_intf_pins ctrl_smc/M[format %02d $num_cpi]_AXI] \
                        [get_bd_intf_pins axil_gpio4_0/S_AXI]
    connect_bd_intf_net [get_bd_intf_pins ctrl_smc/M[format %02d [expr {$num_cpi + 1}]]_AXI] \
                        [get_bd_intf_pins perf_measurement/S00_AXI]
    connect_bd_intf_net [get_bd_intf_pins ctrl_smc/M[format %02d [expr {$num_cpi + 2}]]_AXI] \
                        [get_bd_intf_pins smartconnect_pmv/S00_AXI]
    connect_bd_intf_net [get_bd_intf_pins smartconnect_pmv/M00_AXI] \
                        [get_bd_intf_pins axil_cxl_pm_viral_0/s_axil]
    connect_bd_intf_net [get_bd_intf_pins ctrl_smc/M[format %02d [expr {$num_cpi + 3}]]_AXI] \
                        [get_bd_intf_pins gpio_ext_axil_0/S_AXI]

    connect_bd_intf_net [get_bd_intf_pins ctrl_smc/M[format %02d [expr {$num_cpi + 4}]]_AXI] \
                        [get_bd_intf_pins axi_bram_ctrl_0/S_AXI]

    # Wire perf_measurement in between ps_wizard_0 and cxl_datapath_N
    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      foreach {iface cxl_pin} $perf_cxl_pin_map {
        connect_bd_intf_net [get_bd_intf_pins ps_wizard_0/cxl1_cpi${cpi}_${iface}] \
                            [get_bd_intf_pins perf_measurement/cpi${cpi}_${iface}_ps]
        connect_bd_intf_net [get_bd_intf_pins cxl_datapath_${cpi}/${cxl_pin}] \
                            [get_bd_intf_pins perf_measurement/cpi${cpi}_${iface}_cxl]
      }
    }

    # Create port connections
    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      connect_bd_net [get_bd_pins axil_gpio4_0/gpio_out_${cpi}] \
                     [get_bd_pins cxl_datapath_${cpi}/tg_start]
    }
    connect_bd_net [get_bd_pins gpio_ext_axil_0/gpio_led] [get_bd_ports gpio_led]
    connect_bd_net [get_bd_ports gpio_btn] [get_bd_pins gpio_ext_axil_0/gpio_btn]
    connect_bd_net [get_bd_ports gpio_sw]  [get_bd_pins gpio_ext_axil_0/gpio_sw]

    # Peripheral domain: PL0 (100 MHz), reset xpm_cdc_gen_1 (periph_rstn)
    set periph_clk_pins [list \
      [get_bd_pins ps_wizard_0/pl0_ref_clk] \
      [get_bd_pins ps_wizard_0/fpd_axi_pl_aclk] \
      [get_bd_pins xpm_cdc_gen_1/dest_clk] \
      [get_bd_pins ctrl_smc/aclk] \
      [get_bd_pins smartconnect_pmv/aclk] \
      [get_bd_pins perf_measurement/axil_clk] \
      [get_bd_pins axil_gpio4_0/s_axi_aclk] \
      [get_bd_pins gpio_ext_axil_0/s_axi_aclk] \
      [get_bd_pins axi_bram_ctrl_0/s_axi_aclk] \
    ]
    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      lappend periph_clk_pins [get_bd_pins cxl_datapath_${cpi}/axil_clk]
    }
    connect_bd_net -net periph_clk {*}$periph_clk_pins

    set periph_rstn_pins [list \
      [get_bd_pins xpm_cdc_gen_1/dest_arst] \
      [get_bd_pins ctrl_smc/aresetn] \
      [get_bd_pins axil_gpio4_0/s_axi_aresetn] \
      [get_bd_pins gpio_ext_axil_0/s_axi_aresetn] \
      [get_bd_pins axi_bram_ctrl_0/s_axi_aresetn] \
    ]
    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      lappend periph_rstn_pins [get_bd_pins cxl_datapath_${cpi}/axil_rstn]
    }
    connect_bd_net -net periph_rstn {*}$periph_rstn_pins
    connect_bd_net -net pl0_rstn [get_bd_pins ps_wizard_0/pl0_resetn] [get_bd_pins xpm_cdc_gen_1/src_arst]

    # PCIe clock: PL1 (200 MHz)
    connect_bd_net -net pcie1_clk [get_bd_pins ps_wizard_0/pl1_ref_clk] [get_bd_pins ps_wizard_0/pcie1_clk]

    # CXL domain: PL2 (cxl1_clk), reset xpm_cdc_gen_0 (cxl1_rstn)
    set cxl1_clk_pins [list \
      [get_bd_pins ps_wizard_0/pl2_ref_clk] \
      [get_bd_pins ps_wizard_0/cxl1_clk] \
      [get_bd_pins xpm_cdc_gen_0/dest_clk] \
      [get_bd_pins smartconnect_pmv/aclk1] \
      [get_bd_pins perf_measurement/clk] \
      [get_bd_pins axil_cxl_pm_viral_0/s_axi_aclk] \
    ]
    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      lappend cxl1_clk_pins [get_bd_pins cxl_datapath_${cpi}/m_axi_aclk]
    }
    connect_bd_net -net cxl1_clk {*}$cxl1_clk_pins

    set cxl1_rstn_pins [list \
      [get_bd_pins xpm_cdc_gen_0/dest_arst] \
      [get_bd_pins axil_cxl_pm_viral_0/s_axi_aresetn] \
    ]
    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      lappend cxl1_rstn_pins [get_bd_pins cxl_datapath_${cpi}/s_axi_aresetn]
    }
    connect_bd_net -net cxl1_rstn {*}$cxl1_rstn_pins
    connect_bd_net -net pl2_rstn [get_bd_pins ps_wizard_0/pl2_resetn] [get_bd_pins xpm_cdc_gen_0/src_arst]

    # PM / viral sideband to the CPM6
    connect_bd_net [get_bd_pins axil_cxl_pm_viral_0/cpm6_pm_in]       [get_bd_pins ps_wizard_0/cxl1_pm_pm_in]
    connect_bd_net [get_bd_pins ps_wizard_0/cxl1_pm_pm_out]           [get_bd_pins axil_cxl_pm_viral_0/cpm6_pm_out]
    connect_bd_net [get_bd_pins axil_cxl_pm_viral_0/cpm6_tx_viral]    [get_bd_pins ps_wizard_0/cxl1_tl_ip_tx_viral]
    connect_bd_net [get_bd_pins ps_wizard_0/cxl1_tl_ip_tx_viral_sent] [get_bd_pins axil_cxl_pm_viral_0/cpm6_tx_viral_sent]
    connect_bd_net [get_bd_pins ps_wizard_0/cxl1_tl_ip_rx_viral_rcvd] [get_bd_pins axil_cxl_pm_viral_0/cpm6_rx_viral_rcvd]

    # Create address segments (FPD_AXI_PL window 0xA400_0000..0xAFFF_FFFF)
    #   custom_axi_tg_N/s_axil     -> 0xA800_0000 + N * 0x10_0000   64 KB
    #   axil_gpio4_0/S_AXI         -> 0xA900_0000                    4 KB
    #   perf URAM idx              -> 0xAA00_0000 + (idx/4) * 0x10_0000
    #                                             + (idx%4) * 0x1_0000  32 KB
    #   axil_cxl_pm_viral_0/s_axil -> 0xAB00_0000                    4 KB
    #   gpio_ext_axil_0/S_AXI      -> 0xAC00_0000                    4 KB
    #   axi_bram_ctrl_0/S_AXI      -> 0xA400_0000                    8 KB
    # psv_cpm_0 cannot reach the PL peripherals, so they are excluded from it.
    set ps_addr_spaces {
      ps_wizard_0/pmcps_0_psv_cortexa72_0
      ps_wizard_0/pmcps_0_psv_cortexa72_1
      ps_wizard_0/pmcps_0_psv_cortexr5_0
      ps_wizard_0/pmcps_0_psv_cortexr5_1
      ps_wizard_0/pmcps_0_psv_dpc_0
      ps_wizard_0/pmcps_0_psv_pmc_0
      ps_wizard_0/pmcps_0_psv_psm_0
    }
    set pl_segs {}
    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      lappend pl_segs [list cxl_datapath_${cpi}/custom_axi_tg_${cpi}/s_axil/reg0 \
        [expr {0xA8000000 + $cpi * 0x100000}] 0x00010000]
      # traffic generator -> CPI bridge
      assign_bd_address -offset 0x00000000 -range 0x0001000000000000 \
        -target_address_space [get_bd_addr_spaces cxl_datapath_${cpi}/custom_axi_tg_${cpi}/m_axi] \
        [get_bd_addr_segs cxl_datapath_${cpi}/pl_axi_cpi_bridge_${cpi}/s_axi/reg0] -force
    }
    lappend pl_segs [list axil_gpio4_0/S_AXI/reg0 0xA9000000 0x00001000]
    lappend pl_segs [list axil_cxl_pm_viral_0/s_axil/reg0 0xAB000000 0x00001000]
    lappend pl_segs [list gpio_ext_axil_0/S_AXI/reg0 0xAC000000 0x00001000]
    lappend pl_segs [list axi_bram_ctrl_0/S_AXI/Mem0 0xA4000000 0x00002000]
    for {set idx 0} {$idx < $num_cpi * 4} {incr idx} {
      lappend pl_segs [list perf_measurement/uram_sdp_4Kx44_${idx}/s_axil/reg0 \
        [expr {0xAA000000 + ($idx / 4) * 0x100000 + ($idx % 4) * 0x10000}] 0x00008000]
    }
    foreach s $pl_segs {
      lassign $s seg_name offset range
      set seg [get_bd_addr_segs $seg_name]
      exclude_bd_addr_seg -target_address_space [get_bd_addr_spaces ps_wizard_0/pmcps_0_psv_cpm_0] $seg
      foreach asp $ps_addr_spaces {
        assign_bd_address -offset $offset -range $range \
          -target_address_space [get_bd_addr_spaces $asp] $seg -force
      }
    }
    # Anything still unassigned gets Vivado's automatic assignment
    assign_bd_address

    # Restore current instance
    current_bd_instance $oldCurInst

    puts "INFO: End of create_root_design_hw"
  } ;# END: proc create_root_design_hw

  # ================================================================
  # Embedded_Linux persona
  #
  # The design is built by instantiating the AMD EDF base (edf_base_pl) and
  # then layering this CED on top of it. Everything below is straight-line
  # Tcl executed in order; each layer is marked with a banner. Nothing here
  # is shared with the HW_Designer persona except add_module_ref and the
  # RTL sources.
  # ================================================================

  # CXL datapath for the Embedded_Linux persona: pl_axi_cpi_bridge +
  # custom_axi_tg with the external start pin (tg_start) always present.
  proc create_hier_cell_cxl_datapath_linux { parentCell nameHier brdg_id } {
    set parentObj [get_bd_cells $parentCell]
    if { $parentObj == "" } { error "Unable to find parent cell <$parentCell>" }
    set oldCurInst [current_bd_instance .]
    current_bd_instance $parentObj
    set hier_obj [create_bd_cell -type hier $nameHier]
    current_bd_instance $hier_obj

    create_bd_intf_pin -mode Master -vlnv xilinx.com:display_cpm6:cpi_req_rtl:1.0 f2a_req
    create_bd_intf_pin -mode Master -vlnv xilinx.com:display_cpm6:cpi_data_rtl:1.0 f2a_dat
    create_bd_intf_pin -mode Slave  -vlnv xilinx.com:display_cpm6:cpi_rsp_rtl:1.0 a2f_rsp
    create_bd_intf_pin -mode Slave  -vlnv xilinx.com:display_cpm6:cpi_data_rtl:1.0 a2f_dat
    create_bd_intf_pin -mode Slave  -vlnv xilinx.com:interface:aximm_rtl:1.0 s_axil

    create_bd_pin -dir I -type clk m_axi_aclk
    create_bd_pin -dir I -type rst s_axi_aresetn
    create_bd_pin -dir I -type clk axil_clk
    create_bd_pin -dir I -type rst axil_rstn
    create_bd_pin -dir I tg_start

    set pl_axi_cpi_bridge [create_bd_cell -type ip -vlnv xilinx.com:user:pl_axi_cpi_bridge pl_axi_cpi_bridge_${brdg_id}]
    set_property -dict [list \
      CONFIG.AXI_ID_WIDTH {2} \
      CONFIG.BRDG_ID $brdg_id \
      CONFIG.RROB_DEPTH {16} \
      CONFIG.WROB_DEPTH {16} \
    ] $pl_axi_cpi_bridge

    # Ties off the unused a2f_dat_emd metadata input on the bridge
    set ilconstant_0 [create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconstant ilconstant_0]
    set_property -dict [list CONFIG.CONST_VAL {0} CONFIG.CONST_WIDTH {32}] $ilconstant_0

    set custom_axi_tg [create_bd_cell -type ip -vlnv xilinx.com:user:custom_axi_tg custom_axi_tg_${brdg_id}]
    set_property -dict [list \
      CONFIG.AXI_ID_WIDTH {2} \
      CONFIG.EXTERNAL_START_EN {1} \
    ] $custom_axi_tg

    connect_bd_intf_net [get_bd_intf_pins custom_axi_tg_${brdg_id}/m_axi] [get_bd_intf_pins pl_axi_cpi_bridge_${brdg_id}/s_axi]
    connect_bd_intf_net [get_bd_intf_pins s_axil]  [get_bd_intf_pins custom_axi_tg_${brdg_id}/s_axil]
    connect_bd_intf_net [get_bd_intf_pins f2a_dat] [get_bd_intf_pins pl_axi_cpi_bridge_${brdg_id}/f2a_dat]
    connect_bd_intf_net [get_bd_intf_pins f2a_req] [get_bd_intf_pins pl_axi_cpi_bridge_${brdg_id}/f2a_req]
    connect_bd_intf_net [get_bd_intf_pins a2f_dat] [get_bd_intf_pins pl_axi_cpi_bridge_${brdg_id}/a2f_dat]
    connect_bd_intf_net [get_bd_intf_pins a2f_rsp] [get_bd_intf_pins pl_axi_cpi_bridge_${brdg_id}/a2f_rsp]

    connect_bd_net [get_bd_pins m_axi_aclk] \
      [get_bd_pins custom_axi_tg_${brdg_id}/m_axi_aclk] \
      [get_bd_pins pl_axi_cpi_bridge_${brdg_id}/s_axi_aclk]
    connect_bd_net [get_bd_pins s_axi_aresetn] \
      [get_bd_pins pl_axi_cpi_bridge_${brdg_id}/s_axi_aresetn] \
      [get_bd_pins custom_axi_tg_${brdg_id}/m_axi_aresetn]
    connect_bd_net [get_bd_pins axil_clk]  [get_bd_pins custom_axi_tg_${brdg_id}/s_axil_aclk]
    connect_bd_net [get_bd_pins axil_rstn] [get_bd_pins custom_axi_tg_${brdg_id}/s_axil_aresetn]
    connect_bd_net [get_bd_pins ilconstant_0/dout] [get_bd_pins pl_axi_cpi_bridge_${brdg_id}/a2f_dat_emd]
    connect_bd_net [get_bd_pins tg_start] [get_bd_pins custom_axi_tg_${brdg_id}/i_start]

    current_bd_instance $oldCurInst
  }

  # CPI perf-monitor hierarchy for the Embedded_Linux persona. The monitor
  # (counter, CPI passthroughs, snapshot logic, URAMs) runs on the CXL clock
  # (clk); the AXI-Lite read path arrives on the peripheral clock (axil_clk pin)
  # and crosses in a 2-clock SmartConnect.
  proc create_hier_cell_perf_measurement_linux { parentCell nameHier num_cpi } {
    set parentObj [get_bd_cells $parentCell]
    if { $parentObj == "" } { error "Unable to find parent cell <$parentCell>" }
    set oldCurInst [current_bd_instance .]
    current_bd_instance $parentObj
    set hier_obj [create_bd_cell -type hier $nameHier]
    current_bd_instance $hier_obj

    # iface -> {passthrough_module vlnv intf_tag uram_offset cxl_is_master}
    set perf_iface_map {
      f2a_req  {cpi_f2a_req_passthrough  xilinx.com:display_cpm6:cpi_req_rtl:1.0  F2A_REQ  0 1}
      f2a_data {cpi_f2a_data_passthrough xilinx.com:display_cpm6:cpi_data_rtl:1.0 F2A_DATA 1 1}
      a2f_data {cpi_a2f_data_passthrough xilinx.com:display_cpm6:cpi_data_rtl:1.0 A2F_DATA 2 0}
      a2f_rsp  {cpi_a2f_rsp_passthrough  xilinx.com:display_cpm6:cpi_rsp_rtl:1.0  A2F_RSP  3 0}
    }
    set num_uram [expr {$num_cpi * 4}]

    create_bd_intf_pin -mode Slave -vlnv xilinx.com:interface:aximm_rtl:1.0 S00_AXI
    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      foreach {iface spec} $perf_iface_map {
        lassign $spec pt_block vlnv intf_tag uram_ofs cxl_is_master
        create_bd_intf_pin -mode [expr {$cxl_is_master ? "Slave"  : "Master"}] -vlnv $vlnv "cpi${cpi}_${iface}_cxl"
        create_bd_intf_pin -mode [expr {$cxl_is_master ? "Master" : "Slave"}]  -vlnv $vlnv "cpi${cpi}_${iface}_ps"
      }
    }
    create_bd_pin -dir I -type clk clk
    create_bd_pin -dir I -type clk axil_clk

    add_module_ref freerun_cnt32 freerun_cnt32_0

    set smartconnect_1 [create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect smartconnect_1]
    set_property -dict [list \
      CONFIG.HAS_ARESETN {0} \
      CONFIG.NUM_CLKS {2} \
      CONFIG.NUM_MI $num_uram \
      CONFIG.NUM_SI {1} \
    ] $smartconnect_1

    for {set i 0} {$i < $num_uram} {incr i} {
      add_module_ref uram_sdp_4Kx44 "uram_sdp_4Kx44_${i}"
    }
    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      foreach {iface spec} $perf_iface_map {
        add_module_ref [lindex $spec 0] "cpi${cpi}_${iface}_passthrough"
        add_module_ref cpi_perf_snapshot "cpi${cpi}_${iface}_snapshot"
      }
    }

    connect_bd_intf_net [get_bd_intf_pins S00_AXI] [get_bd_intf_pins smartconnect_1/S00_AXI]
    for {set i 0} {$i < $num_uram} {incr i} {
      connect_bd_intf_net [get_bd_intf_pins smartconnect_1/M[format %02d $i]_AXI] \
                          [get_bd_intf_pins uram_sdp_4Kx44_${i}/s_axil]
    }
    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      foreach {iface spec} $perf_iface_map {
        lassign $spec pt_block vlnv intf_tag uram_ofs cxl_is_master
        set pt_name "cpi${cpi}_${iface}_passthrough"
        if { $cxl_is_master } {
          connect_bd_intf_net [get_bd_intf_pins cpi${cpi}_${iface}_cxl] [get_bd_intf_pins ${pt_name}/S_${intf_tag}]
          connect_bd_intf_net [get_bd_intf_pins ${pt_name}/M_${intf_tag}] [get_bd_intf_pins cpi${cpi}_${iface}_ps]
        } else {
          connect_bd_intf_net [get_bd_intf_pins cpi${cpi}_${iface}_ps] [get_bd_intf_pins ${pt_name}/S_${intf_tag}]
          connect_bd_intf_net [get_bd_intf_pins ${pt_name}/M_${intf_tag}] [get_bd_intf_pins cpi${cpi}_${iface}_cxl]
        }
      }
    }

    # aclk = AXI-Lite (peripheral) side, aclk1 = URAM (cxl) side
    connect_bd_net [get_bd_pins axil_clk] [get_bd_pins smartconnect_1/aclk]
    connect_bd_net [get_bd_pins clk]      [get_bd_pins smartconnect_1/aclk1]
    connect_bd_net [get_bd_pins clk]      [get_bd_pins freerun_cnt32_0/clk]
    for {set i 0} {$i < $num_uram} {incr i} {
      connect_bd_net [get_bd_pins clk] [get_bd_pins uram_sdp_4Kx44_${i}/clk]
    }
    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      foreach {iface spec} $perf_iface_map {
        set uram_name "uram_sdp_4Kx44_[expr {$cpi * 4 + [lindex $spec 3]}]"
        set pt_name   "cpi${cpi}_${iface}_passthrough"
        set snap_name "cpi${cpi}_${iface}_snapshot"
        connect_bd_net [get_bd_pins ${pt_name}/is_valid] [get_bd_pins ${snap_name}/valid]
        connect_bd_net [get_bd_pins ${pt_name}/HDRtag]   [get_bd_pins ${snap_name}/tag]
        connect_bd_net [get_bd_pins freerun_cnt32_0/cnt] [get_bd_pins ${snap_name}/cnt]
        connect_bd_net [get_bd_pins ${snap_name}/write]  [get_bd_pins ${uram_name}/write]
        connect_bd_net [get_bd_pins ${snap_name}/concat] [get_bd_pins ${uram_name}/wdata]
      }
    }
    current_bd_instance $oldCurInst
  }

  proc create_root_design_linux { design_name temp_options } {

    puts "INFO: Start of create_root_design_linux"

    # Number of CXL datapaths / CPI agents (NUM_CPI) and CXL revision (CXL_REV)
    set num_cpi 4
    if { [dict exists $temp_options NUM_CPI.VALUE] } {
      set num_cpi [dict get $temp_options NUM_CPI.VALUE]
    }
    set cxl_rev "3.1"
    if { [dict exists $temp_options CXL_REV.VALUE] } {
      set cxl_rev [dict get $temp_options CXL_REV.VALUE]
    }
    if { $cxl_rev eq "2.0" } {
      set cxl_protocol CXL_2_0
      set cxl_clk_mhz  250
    } else {
      set cxl_protocol CXL_3_1
      set cxl_clk_mhz  333.333
    }
    puts "INFO: NUM_CPI $num_cpi, CXL_REV $cxl_rev ($cxl_protocol), cxl clock ${cxl_clk_mhz} MHz"

    # Address spaces the PL peripherals are assigned into. psv_cpm_0 cannot
    # reach the PL peripherals, so they are excluded from it.
    set ps_addr_spaces {
      ps_wizard_0/pmcps_0_psv_cortexa72_0
      ps_wizard_0/pmcps_0_psv_cortexa72_1
      ps_wizard_0/pmcps_0_psv_cortexr5_0
      ps_wizard_0/pmcps_0_psv_cortexr5_1
      ps_wizard_0/pmcps_0_psv_dpc_0
      ps_wizard_0/pmcps_0_psv_pmc_0
      ps_wizard_0/pmcps_0_psv_psm_0
    }

    # ==============================================================
    # LAYER 0: AMD EDF base design (edf_base_pl)
    # ==============================================================
    open_bd_design [get_bd_files $design_name]
    instantiate_example_design -template xilinx.com:design:edf_base_pl:* \
      -design $design_name
    open_bd_design [get_bd_files $design_name]

    # ==============================================================
    # LAYER 1: trim the EDF base
    #   - drop the base's design comment (it describes the base)
    #   - PS: no PL interrupts, no LPD_AXI_PL (and its tied-off clock)
    #   - PL0 (100 MHz) feeds the peripherals directly (no clk_wizard_0)
    #   - the peripheral reset comes from a reset synchronizer
    #     (xpm_cdc_gen_1) instead of proc_sys_reset rst_clk
    # ==============================================================
    set_property USER_COMMENTS.comment0 {} [current_bd_design]

    set_property -dict [list \
      CONFIG.PS_PMC_CONFIG(PS_IRQ_USAGE) {CH0 0 CH1 0 CH2 0 CH3 0 CH4 0 CH5 0 CH6 0 CH7 0 CH8 0 CH9 0 CH10 0 CH11 0 CH12 0 CH13 0 CH14 0 CH15 0} \
      CONFIG.PS_PMC_CONFIG(PS_USE_LPD_AXI_PL) {0} \
    ] [get_bd_cells ps_wizard_0]
    delete_bd_objs [get_bd_cells ilconstant_0]

    # Peripheral clock / reset pins, captured before the cells are removed
    set periph_clk_pins {}
    foreach p [get_bd_pins -of_objects [get_bd_nets -of_objects [get_bd_pins clk_wizard_0/clk_out1]]] {
      if { ![string match /clk_wizard_0/* $p] && ![string match /rst_clk/* $p] } { lappend periph_clk_pins $p }
    }
    set periph_rstn_pins {}
    foreach p [get_bd_pins -of_objects [get_bd_nets -of_objects [get_bd_pins rst_clk/peripheral_aresetn]]] {
      if { ![string match /rst_clk/* $p] } { lappend periph_rstn_pins $p }
    }
    delete_bd_objs [get_bd_cells {clk_wizard_0 rst_clk}]

    connect_bd_net [get_bd_pins ps_wizard_0/pl0_ref_clk] {*}$periph_clk_pins

    set xpm_cdc_gen_1 [create_bd_cell -type ip -vlnv xilinx.com:ip:xpm_cdc_gen xpm_cdc_gen_1]
    set_property -dict [list \
      CONFIG.CDC_TYPE {xpm_cdc_async_rst} \
      CONFIG.DEST_SYNC_FF {2} \
      CONFIG.INIT_SYNC_FF {true} \
      CONFIG.RST_ACTIVE_HIGH {false} \
    ] $xpm_cdc_gen_1
    connect_bd_net [get_bd_pins ps_wizard_0/pl0_resetn] [get_bd_pins xpm_cdc_gen_1/src_arst]
    connect_bd_net [get_bd_pins ps_wizard_0/pl0_ref_clk] [get_bd_pins xpm_cdc_gen_1/dest_clk]
    connect_bd_net [get_bd_pins xpm_cdc_gen_1/dest_arst] {*}$periph_rstn_pins

    # ==============================================================
    # LAYER 2: CPM6 Controller 1 (CXL Root Port) in the PS wizard, and the
    # PL clocks it needs: PL1 = pcie clock (200 MHz), PL2 = cxl clock.
    # CPM_NOC_AXI_PCIE0 is deliberately not enabled (no NoC route into the
    # CPM6).
    # ==============================================================
    set_property -dict [list \
      CONFIG.CPM6_CONFIG(CPM6_PERIPHERAL_EN) {1} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_LINK_WIDTH) {X8} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_MODE) {BRIDGE} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_NUM_INBOUND_REGIONS) {0} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_NUM_MMIO_APERTURES) {0} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_NUM_OUTBOUND_REGIONS) {6} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_NUM_PS_APERTURES) {5} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION0_BASEADDR) {0x0006_0000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION0_LIMITADDR) {0x0006_000F_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION0_MSG_CODE) {0x00} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION0_TARGET) {CFG_TYPE1} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION1_BASEADDR) {0x0006_0010_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION1_LIMITADDR) {0x0006_0FFF_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION1_TARGET) {CFG_TYPE0} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION2_BASEADDR) {0x0006_1000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION2_LIMITADDR) {0x0006_FFFF_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION2_TRGTADDR) {0x0006_1000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION3_BASEADDR) {0x0007_0000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION3_LIMITADDR) {0x0007_FFFF_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION3_TARGET) {MEM} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION3_TRGTADDR) {0x0007_0000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION4_BASEADDR) {0x0080_0000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION4_LIMITADDR) {0x008F_FFFF_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION4_TRGTADDR) {0x0080_0000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION5_BASEADDR) {0x0000_E000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION5_LIMITADDR) {0x0000_EFFF_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_OUTBOUND_REGION5_TRGTADDR) {0x0000_E000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PERST) {PS_MIO_19} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PERST_DIR) {out} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PF0_BASE_CLASS) {Bridge_device} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PF0_SUB_CLASS_INTF) {PCI_to_PCI_bridge} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PF0_USE_CODE_ASSISTANT) {1} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PORT_TYPE) {CXL_RP_T3} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PROTOCOL) $cxl_protocol \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE0_BASEADDR) {0x0006_0000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE0_DEST) {ECAM} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE0_LIMITADDR) {0x0006_0FFF_FFFF} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE1_BASEADDR) {0x0006_1000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE1_DEST) {DMA} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE1_LIMITADDR) {0x0006_FFFF_FFFF} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE2_BASEADDR) {0x0007_0000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE2_DEST) {DMA} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE2_LIMITADDR) {0x0007_FFFF_FFFF} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE3_BASEADDR) {0x0080_0000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE3_DEST) {DMA} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE3_LIMITADDR) {0x008F_FFFF_FFFF} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE4_BASEADDR) {0x0000_E000_0000} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE4_DEST) {DMA} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_PS_APERTURE4_LIMITADDR) {0x0000_EFFF_FFFF} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_REFCLK) {QUAD2_REFCLK0} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_TYPE1_MEMBASE_MEMLIMIT_EN) {1} \
      CONFIG.CPM6_CONFIG(CPM6_CTRL1_TYPE1_PREFETCHABLE_MEMBASE_MEMLIMIT) {64bit_Enabled} \
      CONFIG.CPM6_CONFIG(CPM6_CXL1_INTF) {CPI} \
      CONFIG.CPM6_CONFIG(CPM6_CXL1_NUM_AGENTS) $num_cpi \
      CONFIG.CPM6_CONFIG(PS_USE_NOC_AXI_PCIE0) {0} \
      CONFIG.PS_PMC_CONFIG(CPM6_CTRL1_LINK_WIDTH) {X8} \
      CONFIG.PS_PMC_CONFIG(CPM6_CTRL1_MODE) {BRIDGE} \
      CONFIG.PS_PMC_CONFIG(CPM6_CTRL1_PERST) {PS_MIO_19} \
      CONFIG.PS_PMC_CONFIG(CPM6_CTRL1_PERST_DIR) {out} \
      CONFIG.PS_PMC_CONFIG(CPM6_CTRL1_PORT_TYPE) {CXL_RP_T3} \
      CONFIG.PS_PMC_CONFIG(CPM6_CTRL1_PROTOCOL) $cxl_protocol \
      CONFIG.PS_PMC_CONFIG(PMC_CRP_PL1_REF_CTRL_FREQMHZ) {200} \
      CONFIG.PS_PMC_CONFIG(PMC_CRP_PL2_REF_CTRL_FREQMHZ) $cxl_clk_mhz \
      CONFIG.PS_PMC_CONFIG(PS_MIO19) {DRIVE_STRENGTH 8mA SLEW slow PULL pullup SCHMITT 1 AUX_IO 0 USAGE Reserved OUTPUT_DATA default DIRECTION out} \
      CONFIG.PS_PMC_CONFIG(PS_NUM_FABRIC_RESETS) {3} \
      CONFIG.PS_PMC_CONFIG(PS_USE_NOC_AXI_PCIE0) {0} \
      CONFIG.PS_PMC_CONFIG(PS_USE_PMCPL_CLK1) {1} \
      CONFIG.PS_PMC_CONFIG(PS_USE_PMCPL_CLK2) {1} \
    ] [get_bd_cells ps_wizard_0]

    # ==============================================================
    # LAYER 3: external GT and reference-clock ports for Controller 1
    # ==============================================================
    set CTRL1_GT_0        [create_bd_intf_port -mode Master -vlnv xilinx.com:interface:gt_rtl:1.0 CTRL1_GT_0]
    set ctrl1_gt_refclk_0 [create_bd_intf_port -mode Slave  -vlnv xilinx.com:interface:diff_clock_rtl:1.0 ctrl1_gt_refclk_0]
    connect_bd_intf_net [get_bd_intf_ports ctrl1_gt_refclk_0] [get_bd_intf_pins ps_wizard_0/ctrl1_gt_refclk]
    connect_bd_intf_net [get_bd_intf_pins ps_wizard_0/CTRL1_GT] [get_bd_intf_ports CTRL1_GT_0]

    # ==============================================================
    # LAYER 4: clock / reset domains
    #   peripheral: PL0 (100 MHz), reset xpm_cdc_gen_1   (CSR side)
    #   pcie      : PL1 (200 MHz) -> CPM6 pcie1_clk
    #   cxl       : PL2           -> CPM6 cxl1_clk + datapaths,
    #                                reset xpm_cdc_gen_0
    # ==============================================================
    connect_bd_net [get_bd_pins ps_wizard_0/pl1_ref_clk] [get_bd_pins ps_wizard_0/pcie1_clk]

    set xpm_cdc_gen_0 [create_bd_cell -type ip -vlnv xilinx.com:ip:xpm_cdc_gen xpm_cdc_gen_0]
    set_property -dict [list \
      CONFIG.CDC_TYPE {xpm_cdc_async_rst} \
      CONFIG.DEST_SYNC_FF {2} \
      CONFIG.INIT_SYNC_FF {true} \
      CONFIG.RST_ACTIVE_HIGH {false} \
    ] $xpm_cdc_gen_0
    connect_bd_net [get_bd_pins ps_wizard_0/pl2_resetn]  [get_bd_pins xpm_cdc_gen_0/src_arst]
    connect_bd_net [get_bd_pins ps_wizard_0/pl2_ref_clk] [get_bd_pins ps_wizard_0/cxl1_clk]
    connect_bd_net [get_bd_pins ps_wizard_0/pl2_ref_clk] [get_bd_pins xpm_cdc_gen_0/dest_clk]

    # ==============================================================
    # LAYER 5: CXL datapaths, perf measurement, CPI interconnect
    #   CPM6 <-> perf_measurement <-> cxl_datapath_N
    # ctrl_smc (FPD_AXI_PL, peripheral clock) masters:
    #   M00..M04 base, M05.. datapaths, then tg-start GPIO, perf, PM/viral
    # ==============================================================
    set smc_mi 5
    set_property CONFIG.NUM_MI [expr {5 + $num_cpi + 3}] [get_bd_cells ctrl_smc]

    create_hier_cell_perf_measurement_linux [current_bd_instance .] perf_measurement $num_cpi

    # ps_wizard_0 pin suffix -> {datapath pin}
    set cpi_pin_map {
      f2a_req  f2a_req
      f2a_data f2a_dat
      a2f_data a2f_dat
      a2f_rsp  a2f_rsp
    }
    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      create_hier_cell_cxl_datapath_linux [current_bd_instance .] cxl_datapath_${cpi} $cpi
      foreach {ps_sfx dp_pin} $cpi_pin_map {
        connect_bd_intf_net [get_bd_intf_pins ps_wizard_0/cxl1_cpi${cpi}_${ps_sfx}] \
                            [get_bd_intf_pins perf_measurement/cpi${cpi}_${ps_sfx}_ps]
        connect_bd_intf_net [get_bd_intf_pins cxl_datapath_${cpi}/${dp_pin}] \
                            [get_bd_intf_pins perf_measurement/cpi${cpi}_${ps_sfx}_cxl]
      }
      connect_bd_intf_net [get_bd_intf_pins ctrl_smc/M[format %02d [expr {5 + $cpi}]]_AXI] \
                          [get_bd_intf_pins cxl_datapath_${cpi}/s_axil]
      # cxl domain
      connect_bd_net [get_bd_pins ps_wizard_0/pl2_ref_clk] [get_bd_pins cxl_datapath_${cpi}/m_axi_aclk]
      connect_bd_net [get_bd_pins xpm_cdc_gen_0/dest_arst] [get_bd_pins cxl_datapath_${cpi}/s_axi_aresetn]
      # peripheral domain
      connect_bd_net [get_bd_pins ps_wizard_0/pl0_ref_clk]   [get_bd_pins cxl_datapath_${cpi}/axil_clk]
      connect_bd_net [get_bd_pins xpm_cdc_gen_1/dest_arst]   [get_bd_pins cxl_datapath_${cpi}/axil_rstn]
    }
    connect_bd_net [get_bd_pins ps_wizard_0/pl2_ref_clk] [get_bd_pins perf_measurement/clk]
    connect_bd_net [get_bd_pins ps_wizard_0/pl0_ref_clk] [get_bd_pins perf_measurement/axil_clk]

    # ==============================================================
    # LAYER 6: traffic-generator start GPIO (bit N -> datapath N)
    # ==============================================================
    set axi_gpio_tg_start [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio axi_gpio_tg_start]
    set_property -dict [list \
      CONFIG.C_ALL_OUTPUTS {1} \
      CONFIG.C_DOUT_DEFAULT {0x00000000} \
      CONFIG.C_GPIO_WIDTH $num_cpi \
    ] $axi_gpio_tg_start
    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      if { $num_cpi == 1 } {
        connect_bd_net [get_bd_pins axi_gpio_tg_start/gpio_io_o] [get_bd_pins cxl_datapath_${cpi}/tg_start]
      } else {
        set sl [create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilslice tg_start_slice_${cpi}]
        set_property -dict [list CONFIG.DIN_FROM $cpi CONFIG.DIN_TO $cpi CONFIG.DIN_WIDTH $num_cpi] $sl
        connect_bd_net [get_bd_pins axi_gpio_tg_start/gpio_io_o] [get_bd_pins tg_start_slice_${cpi}/Din]
        connect_bd_net [get_bd_pins tg_start_slice_${cpi}/Dout]  [get_bd_pins cxl_datapath_${cpi}/tg_start]
      }
    }
    connect_bd_intf_net [get_bd_intf_pins ctrl_smc/M[format %02d [expr {5 + $num_cpi}]]_AXI] \
                        [get_bd_intf_pins axi_gpio_tg_start/S_AXI]
    connect_bd_net [get_bd_pins ps_wizard_0/pl0_ref_clk] [get_bd_pins axi_gpio_tg_start/s_axi_aclk]
    connect_bd_net [get_bd_pins xpm_cdc_gen_1/dest_arst] [get_bd_pins axi_gpio_tg_start/s_axi_aresetn]

    # perf_measurement CSR path
    connect_bd_intf_net [get_bd_intf_pins ctrl_smc/M[format %02d [expr {5 + $num_cpi + 1}]]_AXI] \
                        [get_bd_intf_pins perf_measurement/S00_AXI]

    # ==============================================================
    # LAYER 7: CXL PM / viral register block (cxl clock domain; the CSR
    # path crosses from the peripheral clock in a 2-clock SmartConnect)
    # ==============================================================
    set axil_cxl_pm_viral_0 [add_module_ref axil_cxl_pm_viral axil_cxl_pm_viral_0]
    set_property -dict [list CONFIG.ASSOCIATED_BUSIF {s_axil}] [get_bd_pins axil_cxl_pm_viral_0/s_axi_aclk]

    set smartconnect_pmv [create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect smartconnect_pmv]
    set_property -dict [list \
      CONFIG.HAS_ARESETN {0} \
      CONFIG.NUM_CLKS {2} \
      CONFIG.NUM_MI {1} \
      CONFIG.NUM_SI {1} \
    ] $smartconnect_pmv
    connect_bd_intf_net [get_bd_intf_pins smartconnect_pmv/M00_AXI] [get_bd_intf_pins axil_cxl_pm_viral_0/s_axil]
    connect_bd_intf_net [get_bd_intf_pins ctrl_smc/M[format %02d [expr {5 + $num_cpi + 2}]]_AXI] \
                        [get_bd_intf_pins smartconnect_pmv/S00_AXI]
    connect_bd_net [get_bd_pins ps_wizard_0/pl0_ref_clk] [get_bd_pins smartconnect_pmv/aclk]
    connect_bd_net [get_bd_pins ps_wizard_0/pl2_ref_clk] [get_bd_pins smartconnect_pmv/aclk1]
    connect_bd_net [get_bd_pins ps_wizard_0/pl2_ref_clk] [get_bd_pins axil_cxl_pm_viral_0/s_axi_aclk]
    connect_bd_net [get_bd_pins xpm_cdc_gen_0/dest_arst] [get_bd_pins axil_cxl_pm_viral_0/s_axi_aresetn]

    # PM / viral sideband to the CPM6
    connect_bd_net [get_bd_pins axil_cxl_pm_viral_0/cpm6_pm_in]       [get_bd_pins ps_wizard_0/cxl1_pm_pm_in]
    connect_bd_net [get_bd_pins ps_wizard_0/cxl1_pm_pm_out]           [get_bd_pins axil_cxl_pm_viral_0/cpm6_pm_out]
    connect_bd_net [get_bd_pins axil_cxl_pm_viral_0/cpm6_tx_viral]    [get_bd_pins ps_wizard_0/cxl1_tl_ip_tx_viral]
    connect_bd_net [get_bd_pins ps_wizard_0/cxl1_tl_ip_tx_viral_sent] [get_bd_pins axil_cxl_pm_viral_0/cpm6_tx_viral_sent]
    connect_bd_net [get_bd_pins ps_wizard_0/cxl1_tl_ip_rx_viral_rcvd] [get_bd_pins axil_cxl_pm_viral_0/cpm6_rx_viral_rcvd]

    # ==============================================================
    # LAYER 8: address map (FPD_AXI_PL window 0xA400_0000..0xAFFF_FFFF,
    # above the base's PL peripherals)
    #   custom_axi_tg_N/s_axil -> 0xA800_0000 + N * 0x10_0000   64 KB
    #   axi_gpio_tg_start      -> 0xA900_0000                   64 KB
    #   perf URAM idx          -> 0xAA00_0000 + (idx/4) * 0x10_0000
    #                                         + (idx%4) * 0x1_0000   32 KB
    #   axil_cxl_pm_viral_0    -> 0xAB00_0000                    4 KB
    # ==============================================================
    for {set cpi 0} {$cpi < $num_cpi} {incr cpi} {
      foreach asp $ps_addr_spaces {
        assign_bd_address -offset [expr {0xA8000000 + $cpi * 0x100000}] -range 0x00010000 \
          -target_address_space [get_bd_addr_spaces $asp] \
          [get_bd_addr_segs cxl_datapath_${cpi}/custom_axi_tg_${cpi}/s_axil/reg0] -force
      }
      # traffic generator -> CPI bridge
      assign_bd_address -offset 0x00000000 -range 0x0001000000000000 \
        -target_address_space [get_bd_addr_spaces cxl_datapath_${cpi}/custom_axi_tg_${cpi}/m_axi] \
        [get_bd_addr_segs cxl_datapath_${cpi}/pl_axi_cpi_bridge_${cpi}/s_axi/reg0] -force
    }

    # {segment offset range} for the PL peripherals that psv_cpm_0 cannot reach
    set pl_segs [list \
      [list axi_gpio_tg_start/S_AXI/Reg 0xA9000000 0x00010000] \
      [list axil_cxl_pm_viral_0/s_axil/reg0 0xAB000000 0x00001000] \
    ]
    for {set idx 0} {$idx < $num_cpi * 4} {incr idx} {
      lappend pl_segs [list perf_measurement/uram_sdp_4Kx44_${idx}/s_axil/reg0 \
        [expr {0xAA000000 + ($idx / 4) * 0x100000 + ($idx % 4) * 0x10000}] 0x00008000]
    }
    foreach s $pl_segs {
      lassign $s seg_name offset range
      set seg [get_bd_addr_segs $seg_name]
      exclude_bd_addr_seg -target_address_space [get_bd_addr_spaces ps_wizard_0/pmcps_0_psv_cpm_0] $seg
      foreach asp $ps_addr_spaces {
        assign_bd_address -offset $offset -range $range \
          -target_address_space [get_bd_addr_spaces $asp] $seg -force
      }
    }

    # Anything still unassigned gets Vivado's automatic assignment
    assign_bd_address

    # Note: the EDF base attaches a golden NoC solution (.ncr, imported
    # into utils_1/imports/golden_ncr) to its impl_1 run. That solution does
    # not match this design's NoC netlist; impl_1 is deleted in the DESIGN
    # RUNS section below, so none of the new runs use it.

    puts "INFO: End of create_root_design_linux"
  } ;# END: proc create_root_design_linux

  ##################################################################
  # MAIN FLOW
  ##################################################################

  if { $is_linux } {
    create_root_design_linux $design_name $options
  } else {
    create_root_design_hw "" $design_name $options
  }

  save_bd_design
  # Set synthesis property to be non-OOC (whole design synthesizes
  # together instead of the BD/IP being cached as separate out-of-context
  # checkpoints).
  set_property synth_checkpoint_mode None [get_files $design_name.bd]
  validate_bd_design
  regenerate_bd_layout
  open_bd_design [get_bd_files $design_name]
  make_wrapper -files [get_files $design_name.bd] -top -import
  # Explicitly make the BD wrapper the top module. Left to automatic top
  # selection, Vivado can pick one of the module-reference RTL files added
  # from src/ (e.g. gpio_ext_axil_slave) instead.
  set_property top ${design_name}_wrapper [current_fileset]
  update_compile_order -fileset sources_1
  import_files -fileset utils_1 -flat $currentDir/hooks/soft_link_pdis.tcl

  # Copy the README.txt file into the generated project (HW_Designer only;
  # it documents the JTAG/xsdb flow. The Embedded_Linux persona gets its own
  # README once that flow is documented.)
  set proj_dir [get_property DIRECTORY [current_project]]
  if { !$is_linux } {
    set readme_src [file join $currentDir README.txt]
    file copy -force $readme_src [file join $proj_dir README.txt]
    puts "INFO: copied README.txt to [file join $proj_dir README.txt]"
  }

  # Copy the hardware-exercise script library into the generated project so
  # it lives alongside p.gen/p.sim/... (not just in the CED source tree).
  # HW_Designer only: the xsdb scripts are JTAG/DPC based.
  set xsdb_scripts_src [file join $currentDir xsdb_scripts]
  if { !$is_linux && [file isdirectory $xsdb_scripts_src] } {
    set proj_dir [get_property DIRECTORY [current_project]]
    file copy -force $xsdb_scripts_src [file join $proj_dir xsdb_scripts]
    puts "INFO: copied xsdb_scripts to [file join $proj_dir xsdb_scripts]"
  }

  ##################################################################
  # SIMULATION (CED's "Enable Simulation" checkbox, ENABLE_SIM)
  ##################################################################
  # Resolves a possibly-relative, possibly-chained symlink to its real
  # target. [file copy] does not dereference a symlinked directory -- it
  # just recreates an equivalent symlink at the destination, which breaks
  # once that destination is the generated project (elsewhere on disk, so
  # the symlink's relative target no longer resolves to anything real).
  proc resolve_symlink {path} {
    set path [file normalize $path]
    while { [file type $path] eq "link" } {
      set target [file readlink $path]
      if { [file pathtype $target] eq "relative" } {
        set target [file join [file dirname $path] $target]
      }
      set path [file normalize $target]
    }
    return $path
  }

  set enable_sim false
  if { [dict exists $options ENABLE_SIM.VALUE] } {
    set enable_sim [dict get $options ENABLE_SIM.VALUE]
  }
  # Simulation (testbench, framework, Makefile) is HW_Designer only.
  if { $is_linux } {
    if { $enable_sim } {
      puts "INFO: ENABLE_SIM ignored: simulation is not supported for PERSONA Embedded_Linux"
    }
    set enable_sim false
  }

  # Printed (if non-empty) as the very last thing in this proc, so a
  # missing compiled-libs directory isn't missed among the rest of the
  # INFO-level generation output.
  set sim_libs_warning ""

  if { $enable_sim && ($::tcl_platform(platform)=="windows") } {
    puts "WARN: CED simulation with pre-built, advanced features doesn't support Windows"
  }

  if { $enable_sim && ($::tcl_platform(platform)!="windows") } {
    # uvma-pcie-sim-framework is a symlink into ../../common/ -- resolve it
    # to a real directory first so the generated project gets an
    # independent, self-contained copy of real files (see resolve_symlink
    # above).
    set sim_fw_src [resolve_symlink [file join $currentDir uvma-pcie-sim-framework]]
    if { [file isdirectory $sim_fw_src] } {
      set proj_dir [get_property DIRECTORY [current_project]]
      file copy -force $sim_fw_src [file join $proj_dir uvma-pcie-sim-framework]
      puts "INFO: copied uvma-pcie-sim-framework to [file join $proj_dir uvma-pcie-sim-framework]"
    } else {
      error "ENABLE_SIM is checked but uvma-pcie-sim-framework could not be resolved to a real directory (resolved path: $sim_fw_src) -- check the symlink at [file join $currentDir uvma-pcie-sim-framework]"
    }

    # Copy the verif directory alongside the generated project, resolving
    # any symlink first so the project gets a self-contained copy.
    set verif_src [resolve_symlink [file join $currentDir verif]]
    if { [file isdirectory $verif_src] } {
      file copy -force $verif_src [file join $proj_dir verif]
      puts "INFO: copied verif to [file join $proj_dir verif]"
    } else {
      error "ENABLE_SIM is checked but verif could not be resolved to a real directory (resolved path: $verif_src) -- check the verif directory at [file join $currentDir verif]"
    }

    # Simulator, driven by the CED's "Simulator" dropdown (SIMULATOR).
    # Defaults to QuestaSim when not supplied. Used below for both the
    # Makefile's {{?sim}} token and, if SIM_LIBS_COMPILED, the compxlib
    # property.
    set simulator "QuestaSim"
    if { [dict exists $options SIMULATOR.VALUE] } {
      set simulator [dict get $options SIMULATOR.VALUE]
    }
    set sim_makefile_tok [expr { ($simulator eq "VCS") ? "vcs" : "questa" }]

    # Number of CPI interfaces, from the CED's NUM_CPI dropdown. Defaults to
    # 4 when not supplied and used in the Makefiles's {{?num_cpi}} token.
    set num_cpi_makefile 4
    if { [dict exists $options NUM_CPI.VALUE] } {
      set num_cpi_makefile [dict get $options NUM_CPI.VALUE]
    }

    # Set the project's target simulator to match the GUI selection.
    # Vivado's target_simulator property enum is {Questa, VCS} (among
    # others), distinct from the Makefile's lowercase {{?sim}} token.
    set target_simulator [expr { ($simulator eq "VCS") ? "VCS" : "Questa" }]
    set_property target_simulator $target_simulator [current_project]
    puts "INFO: set target_simulator to $target_simulator"

    # Copy the Makefile into the generated project -- only when
    # ENABLE_SIM is checked, since a user who disregards simulation
    # entirely shouldn't find a stray Makefile in their project.
    # Substitutes the {{?sim}} placeholder for the GUI-selected simulator
    # token so `make` defaults to whichever simulator SIMULATOR selected.
    set makefile_src [file join $currentDir Makefile]
    if { [file exists $makefile_src] } {
      set proj_dir [get_property DIRECTORY [current_project]]
      set fh [open $makefile_src r]
      set makefile_contents [read $fh]
      close $fh
      set makefile_contents \
        [string map [list "{{?sim}}"     $sim_makefile_tok \
                          "{{?num_cpi}}" $num_cpi_makefile] $makefile_contents]
      set fh [open [file join $proj_dir Makefile] w]
      puts -nonewline $fh $makefile_contents
      close $fh
      puts "INFO: copied Makefile to [file join $proj_dir Makefile] (SIM default set to $sim_makefile_tok, NUM_CPI set to $num_cpi_makefile)"
    }

    # Copy the simulation README into the generated project -- only when
    # ENABLE_SIM is checked, like the Makefile above.
    set readme_sim_src [file join $currentDir README_SIM.txt]
    if { [file exists $readme_sim_src] } {
      set proj_dir [get_property DIRECTORY [current_project]]
      file copy -force $readme_sim_src [file join $proj_dir README_SIM.txt]
      puts "INFO: copied README_SIM.txt to [file join $proj_dir README_SIM.txt]"
    }

    # Point Vivado at pre-compiled simulation libraries if the user says
    # they already have them (SIM_LIBS_COMPILED); otherwise leave Vivado's
    # compxlib property alone and warn at the end of generation.
    set sim_libs_compiled false
    if { [dict exists $options SIM_LIBS_COMPILED.VALUE] } {
      set sim_libs_compiled [dict get $options SIM_LIBS_COMPILED.VALUE]
    }

    if { $sim_libs_compiled } {
      set sim_libs_path ""
      if { [dict exists $options SIM_LIBS_PATH.VALUE] } {
        set sim_libs_path [dict get $options SIM_LIBS_PATH.VALUE]
      }
      # The compiled library directory must hold the simulator's library
      # mapping file: modelsim.ini, questasim.ini or questa.ini for Questa
      # (any one of them), synopsys_sim.setup for VCS.
      if { $simulator eq "VCS" } {
        set sim_setup_candidates [list synopsys_sim.setup]
      } else {
        set sim_setup_candidates [list modelsim.ini questasim.ini questa.ini]
      }
      set sim_setup_found 0
      if { [file isdirectory $sim_libs_path] } {
        foreach cand $sim_setup_candidates {
          if { [file isfile [file join $sim_libs_path $cand]] } {
            set sim_setup_found 1
            break
          }
        }
      }
      if { $sim_setup_found } {
        set compxlib_prop [expr { ($simulator eq "VCS") ? \
          "compxlib.vcs_compiled_library_dir" : \
          "compxlib.questa_compiled_library_dir" }]
        set_property $compxlib_prop $sim_libs_path [current_project]
        puts "INFO: set $compxlib_prop to $sim_libs_path"

        # launch_simulation requires sim_1's top to be set explicitly
        set_property top ${design_name}_wrapper [get_filesets sim_1]

        # Generate the BD's output products or launch_simulation will fail
        generate_target simulation [get_files $design_name.bd]

        # Vivado only finds the compiled libraries (and copies the
        # simulator's library mapping file into the sim directory) once it
        # has located the simulator executable. If it can't, the scripts
        # below are still generated but the mapping file is silently
        # missing from the sim directory, so say so clearly.
        if { $simulator eq "VCS" } {
          set sim_exe      vcs
          set sim_dir_prop SIMULATOR.VCS_INSTALL_DIR
        } else {
          set sim_exe      vsim
          set sim_dir_prop SIMULATOR.QUESTA_INSTALL_DIR
        }
        set sim_dir_val [get_property $sim_dir_prop [current_project]]
        if { $sim_dir_val eq "" && [auto_execok $sim_exe] eq "" } {
          set sim_exe_msg "WARNING: Vivado cannot find the $simulator installation ('$sim_exe' is not on PATH and $sim_dir_prop is not set). The simulation scripts will be generated, but the simulator's library mapping file ([join $sim_setup_candidates { or }]) will NOT be copied into the simulation directory and the compiled libraries will not be found.\nTo fix: either add the directory containing '$sim_exe' to PATH before starting Vivado, or in the Tcl console run:\n  set_property $sim_dir_prop <directory containing $sim_exe> \[current_project\]\nthen regenerate the simulation scripts (launch_simulation -scripts_only) or re-generate this design."
          puts $sim_exe_msg
          append sim_libs_warning "\n$sim_exe_msg"
        }

        # Pre-generate the simulation scripts now that Vivado knows where
        # the compiled libraries live. VCS only needs its compile script;
        # Questa additionally needs the elaborate scripts due to the way
        # it maps libraries.
        puts "INFO: generating $simulator simulation scripts"
        launch_simulation -scripts_only
      } else {
        set sim_libs_warning "WARNING: \"Simulation Libraries Compiled?\" was checked but the directory \"$sim_libs_path\" was not found or does not contain any of: [join $sim_setup_candidates {, }]. Point Vivado to the correct compiled simulation library location (Tools > Compile Simulation Libraries, or set_property compxlib.<vcs|questa>_compiled_library_dir) and generate the simulation output products."
      }
    }
  }

  ##################################################################
  # DESIGN RUNS
  ##################################################################
  set cur_part [get_property PART [current_project]]
  # create_run requires -flow, and the flow name is tied to the Vivado
  # release year -- grab it from [version] rather than hardcoding it.
  if {![regexp {Vivado v(\d*)} [version] -> impl_yr]} {
    error "Vivado release year could not be determined"
  }

  # Both personas get two chains of runs, all on constrs_1:
  #   speed       synth_quick -> impl_quick
  #   performance synth_perf  -> impl, impl_perf, impl_aggrperf
  # The project's default synth_1/impl_1 are deleted and replaced by the
  # runs below (so no run inherits anything from the default runs).
  #
  #   run             | strategy
  #   -----------------------------------------------------------
  #   synth_quick     | Flow_RuntimeOptimized
  #     impl_quick    | Flow_Quick
  #   synth_perf      | Flow_PerfOptimized_high
  #     impl          | Vivado Advanced Implementation Defaults
  #     impl_perf     | Performance_Explore
  #     impl_aggrperf | Performance_AggressiveExplore
  set synth_flow "Vivado Synthesis $impl_yr"
  set impl_flow  "Vivado Advanced Implementation $impl_yr"

  create_run synth_quick -constrset constrs_1 -flow $synth_flow \
    -strategy Flow_RuntimeOptimized -part $cur_part
  create_run synth_perf  -constrset constrs_1 -flow $synth_flow \
    -strategy Flow_PerfOptimized_high -part $cur_part

  create_run impl_quick -parent_run synth_quick -constrset constrs_1 \
    -flow $impl_flow -strategy Flow_Quick -part $cur_part
  create_run impl -parent_run synth_perf -constrset constrs_1 \
    -flow $impl_flow -strategy "Vivado Advanced Implementation Defaults" \
    -part $cur_part
  create_run impl_perf -parent_run synth_perf -constrset constrs_1 \
    -flow $impl_flow -strategy Performance_Explore -part $cur_part
  create_run impl_aggrperf -parent_run synth_perf -constrset constrs_1 \
    -flow $impl_flow -strategy Performance_AggressiveExplore -part $cur_part

  # Drop the default runs first, then make the performance flow
  # (synth_perf -> impl) the active one.
  delete_runs [get_runs {synth_1 impl_1}]
  current_run -synthesis      [get_runs synth_perf]
  current_run -implementation [get_runs impl]

  ##################################################################
  # WRITE_DEVICE_IMAGE POST HOOK (refresh boot.pdi/pld.pdi symlinks)
  ##################################################################
  set soft_link_pdis_tcl [get_files -of_objects [get_filesets utils_1] "soft_link_pdis.tcl"]
  foreach run [get_runs -filter {IS_IMPLEMENTATION == 1}] {
    set_property STEPS.WRITE_DEVICE_IMAGE.TCL.POST $soft_link_pdis_tcl $run
  }

  puts "INFO: Design generation complete"
  if { !$is_linux } {
    puts "INFO: Refer to the README.txt file inside the project for information"
  }
  if { $sim_libs_warning ne "" } {
    puts $sim_libs_warning
  }
}

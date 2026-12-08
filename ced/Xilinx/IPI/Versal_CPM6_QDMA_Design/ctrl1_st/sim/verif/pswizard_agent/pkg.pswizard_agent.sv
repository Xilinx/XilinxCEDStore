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

// pkg.pswizard_agent.sv — Package for the pswizard UVM agent
//
// pswizard_if.sv is included at file scope (outside the package) so that the
// interface is available as a standalone design unit.
//
// Compilation order (see tb_files.f):
//   1. This file (pkg.pswizard_agent.sv)     — compiled before tb/tb_top.sv
//   2. verif/pswizard_agent/bind.pswizard.sv — compiled with the other bind
//      modules (order relative to tb_top.sv does not matter for bind files)
`include "pswizard_if.sv"
// pswizard_msix_if.sv is included unconditionally: the monitor declares a
// `virtual pswizard_msix_if` member, so the type must always exist. It is not
// bound in this testbench; the monitor's config_db get is soft and the summary
// reports "NOT MONITORED".
`include "pswizard_msix_if.sv"

package pswizard_agent_pkg;

  `include "uvm_macros.svh"
  import uvm_pkg::*;
  // dsc_slot_params_pkg compiled ahead of this file — see tb_files.f.
  // Needed by pswizard_monitor.sv's decode_noc_channel() (cpm_noc0 channel
  // decode).
  import dsc_slot_params_pkg::*;

  `include "pswizard_cfg.sv"
  `include "pswizard_txn.sv"
  `include "pswizard_monitor.sv"
  `include "pswizard_agent.sv"

endpackage : pswizard_agent_pkg

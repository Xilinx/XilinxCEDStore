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

// pkg.qdma_periph_agent.sv — Package for the QDMA periphery UVM agent
//
// qdma_periph_if.sv is included at file scope (outside the package) so that
// the interface is available as a standalone design unit, matching the pattern
// used by pswizard_agent and other monitor agents.
//
// Compilation order (both files are listed in tb_files.f in this order):
//   1. This file (pkg.qdma_periph_agent.sv)
//   2. verif/qdma_periph_agent/bind.qdma_periph.sv
`include "qdma_periph_if.sv"
// qdma_periph_tm_dsc_if.sv is included unconditionally
// for the same reason pswizard_msix_if.sv is in pswizard_agent's package:
// the monitor declares a `virtual qdma_periph_tm_dsc_if vif_tm` member, so
// the type must always exist. The monitor's config_db get for it is
// soft/non-fatal.
`include "qdma_periph_tm_dsc_if.sv"

package qdma_periph_agent_pkg;

   `include "uvm_macros.svh"
   import uvm_pkg::*;

   `include "qdma_periph_cfg.sv"
   `include "qdma_periph_txn.sv"
   `include "qdma_periph_monitor.sv"
   `include "qdma_periph_agent.sv"

endpackage : qdma_periph_agent_pkg

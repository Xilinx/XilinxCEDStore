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

// pkg.qdma_user_agent.sv — Package for the QDMA user-side AXI4-Stream agent.
//
// The interface (qdma_user_if) is compiled at file scope before the package
// so it is visible to both the package classes and the bind module.

// ---- Interface (file scope — must precede the package) ------------------
`include "qdma_user_if.sv"

// ---- Package ------------------------------------------------------------
package qdma_user_agent_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  `include "qdma_user_transaction.sv"
  `include "qdma_user_monitor.sv"
  `include "qdma_user_driver.sv"
  `include "c2h_prefill_sequence.sv"
  `include "qdma_user_scoreboard.sv"
  `include "qdma_user_agent.sv"

endpackage

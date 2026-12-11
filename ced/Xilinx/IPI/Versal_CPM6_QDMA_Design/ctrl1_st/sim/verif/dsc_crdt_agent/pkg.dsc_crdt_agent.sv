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

// pkg.dsc_crdt_agent.sv — Package for DSC_CRDT descriptor credit agent.

`include "dsc_crdt_if.sv"

package dsc_crdt_agent_pkg;
   `include "uvm_macros.svh"
   import uvm_pkg::*;

   `include "dsc_crdt_seq_item.sv"
   `include "dsc_crdt_seq.sv"
   `include "dsc_crdt_driver.sv"
   `include "dsc_crdt_monitor.sv"
   `include "dsc_crdt_agent.sv"

endpackage : dsc_crdt_agent_pkg

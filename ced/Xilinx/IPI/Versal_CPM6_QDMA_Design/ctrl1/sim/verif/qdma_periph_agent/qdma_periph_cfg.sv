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

// qdma_periph_cfg.sv — Configuration object for the QDMA periphery monitor
class qdma_periph_cfg extends uvm_object;
   `uvm_object_utils(qdma_periph_cfg)

   // Log every W beat on s_axi_mem (with inter-beat gap timing)
   bit mem_log_all_beats = 1;

   // Decode known register offsets on s_axi_reg writes
   bit reg_decode_enable = 1;

   // Decode m_axil_dbi accesses into controller/DMA-channel/register name.
   // Decode is base-address-independent: slot/register live in addr[15:0]
   // regardless of which controller's base (0xFC2C0000 ctrl0 / 0xFC6C0000
   // ctrl1, which differ only in bit 22) is in use.
   // No base-address cfg field needed; ctrl0-vs-ctrl1 is read directly off addr[22].
   bit dbi_decode_enable = 1;

   // Enable protocol checks (BRESP/RRESP != OKAY)
   bit checks_enable = 1;

   // to-do item for future consideration: outstanding txn watchdog
   // (timeout_cycles is not used yet). 1000 cycles is a generous round upper
   // bound, not tied to a specific spec value.
   int unsigned timeout_cycles = 1000;

   function new(string name = "qdma_periph_cfg");
      super.new(name);
   endfunction
endclass

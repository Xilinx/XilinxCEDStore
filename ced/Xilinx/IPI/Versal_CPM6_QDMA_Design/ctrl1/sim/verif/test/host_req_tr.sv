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

class host_req_tr extends uvm_object;
`uvm_object_utils(host_req_tr)

  typedef enum {MRD, MWR} tlp_type;
  tlp_type dma_pkt_type;
  bit [63:0] addr;
  int unsigned length_dw;
  int unsigned data[]; // valid only for MWR; one element per DWord (32 bits)
  // First/last DW byte enables of the TLP. A request whose start or end is not
  // DW-aligned covers length_dw*4 bytes on the wire but transfers fewer; only
  // the enabled bytes are payload. Middle DWs are always fully enabled.
  bit [3:0] first_be = 4'hF;
  bit [3:0] last_be  = 4'hF;

  // Payload bytes actually transferred, honoring first_be/last_be.
  // A 1-DW request uses first_be only (last_be is 0 for such TLPs).
  function longint unsigned byte_count();
    if (length_dw == 0) return 0;
    if (length_dw == 1) return $countones(first_be);
    return $countones(first_be) + $countones(last_be) + 4 * (longint'(length_dw) - 2);
  endfunction

  function new(string name="host_req_tr");
  super.new(name);
  endfunction
  
endclass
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

//==============================================================================
// qdma_ide_tlps.sv
//
// Sends the root port's requests on the IDE stream once it is secure, without
// changing the QDMA test or framework sequences:
//   - qdma_ide_mem_tlp / qdma_ide_cfg_tlp: factory overrides of the TLPs the
//     sequences create (amd_mem_tlp, amd_cfg_tlp); the shim passes their
//     ide_stream_id to the VIP.
//   - qdma_ide_cfg_cb: VIP callback for the configuration requests the VIP
//     builds itself (capability reads/writes), which are not amd_cfg_tlps.
// All of them leave requests unprotected while qdma_ide_stream::id is X.
//==============================================================================

class qdma_ide_stream;
  // Stream to send on; X (no IDE) until the test has the stream secure
  static logic [7:0] id = 'x;
  // Also send configuration requests on the stream (IDE for them is optional on a Link IDE stream)
  static bit cfg_en = 1'b1;
endclass

class qdma_ide_mem_tlp extends amd_mem_tlp;
  `uvm_object_utils(qdma_ide_mem_tlp)

  function new(string name = "qdma_ide_mem_tlp");
    super.new(name);
    ide_stream_id = qdma_ide_stream::id;
  endfunction
endclass

class qdma_ide_cfg_tlp extends amd_cfg_tlp;
  `uvm_object_utils(qdma_ide_cfg_tlp)

  function new(string name = "qdma_ide_cfg_tlp");
    super.new(name);
    if (qdma_ide_stream::cfg_en) ide_stream_id = qdma_ide_stream::id;
  endfunction
endclass

class qdma_ide_cfg_cb extends apci_callbacks;
  function bit use_stream(int ide_stream_id);
    return qdma_ide_stream::cfg_en && qdma_ide_stream::id !== 'x && ide_stream_id == -1;
  endfunction

  virtual function void tx_tr_before_scheduler(apci_device bfm, apci_transaction tr);
    if (tr.kind == APCI_TRANS_cfg && use_stream(tr.user_ctrl.ide_stream_id))
      tr.user_ctrl.ide_stream_id = qdma_ide_stream::id;
  endfunction

  virtual function void tx_tlp_before_scheduler(apci_device bfm, apci_tlp tlp);
    if (tlp.kind inside {APCI_TLP_cfgrd, APCI_TLP_cfgrd0, APCI_TLP_cfgrd1,
                         APCI_TLP_cfgwr, APCI_TLP_cfgwr0, APCI_TLP_cfgwr1} &&
        use_stream(tlp.user_ctrl.ide_stream_id))
      tlp.user_ctrl.ide_stream_id = qdma_ide_stream::id;
  endfunction
endclass

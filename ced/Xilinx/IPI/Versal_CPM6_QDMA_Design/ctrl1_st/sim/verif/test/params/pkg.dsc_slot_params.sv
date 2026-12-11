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

// pkg.dsc_slot_params.sv — DMA descriptor-slot geometry constants
//
// A "slot" (as fetched and programmed by the QDMA descriptor-fetch engine)
// holds NUM_DE_PER_SLOT Data Elements plus NUM_LINK_PER_SLOT Link element(s) —
// 7 DEs + 1 LINK, the engine's maximum descriptors per slot. Each element is
// DSC_ELEMENT_BYTES.
//
// Used to decode a host-facing AXI address (cpm_noc0, cpm_axi_pl0/1/3) into
// the DMA channel/slot index via addr / SLOT_SIZE_BYTES.
package dsc_slot_params_pkg;
   localparam NUM_DE_PER_SLOT   = 7;
   localparam NUM_LINK_PER_SLOT = 1;
   localparam DSC_ELEMENT_BYTES = 192;
   localparam SLOT_SIZE_BYTES   = (NUM_DE_PER_SLOT + NUM_LINK_PER_SLOT) * DSC_ELEMENT_BYTES;
endpackage

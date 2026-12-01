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
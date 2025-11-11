`include "isa_defs.svh"
`default_nettype none

// TODO: completar segons definició ISA - pot tenir high offset

module imm_gen #(parameter XLEN=32) (
  input  logic [31:0]     instr,
  output logic [XLEN-1:0] imm
);
  logic [10:0] imm11;
  assign imm11 = instr[OFF_HI:OFF_LO];           // 11 bits
  assign imm   = {{(XLEN-11){imm11[10]}}, imm11}; // sign-extend
endmodule

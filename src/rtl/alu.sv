`include "isa_defs.svh"
`default_nettype none

module alu #(parameter XLEN=32) (
  input  logic [XLEN-1:0] a,
  input  logic [XLEN-1:0] b,
  input  aluop_e          op,
  output logic [XLEN-1:0] y
);
  always @* begin
    case (op)
      ALU_ADD: y = a + b;
      ALU_SUB: y = a - b;
      ALU_MUL: y = a * b;
      ALU_DIV: y = (b==0) ? '0 : (a / b); // Divisió per 0 dona 0
      ALU_AND: y = a & b;
      ALU_OR:  y = a | b;
      ALU_XOR: y = a ^ b;
      default: y = '0;
    endcase
  end
endmodule

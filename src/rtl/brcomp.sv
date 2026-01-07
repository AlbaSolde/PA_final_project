`default_nettype none

module brcomp #(parameter XLEN=32) (
  input  logic [XLEN-1:0] a,   // rs1
  input  logic [XLEN-1:0] b,   // rs2
  output logic             eq, // rs1 == rs2
  output logic             lt, // rs1  < rs2  (signed)
  output logic             gt  // rs1  > rs2  (signed)
);
  assign eq = (a == b);
  assign lt = ($signed(a) <  $signed(b));
  assign gt = ($signed(a) >  $signed(b));
endmodule

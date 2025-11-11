`include "isa_defs.svh"
module wb_stage #(parameter XLEN=32) (
  input  ctrl_t           ctrl,
  input  logic [XLEN-1:0] alu_y,
  input  logic [XLEN-1:0] mem_rdata,
  output logic [XLEN-1:0] WBsel
);
  // MUX WB select
  assign WBsel = ctrl.is_load ? mem_rdata : alu_y;
endmodule

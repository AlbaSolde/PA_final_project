`include "isa_defs.svh"
module memory_stage #(parameter XLEN=32) (
  input  ctrl_t           ctrl,
  input  logic [XLEN-1:0] alu_y,        // addr
  input  logic [XLEN-1:0] rs2_store,    // write data
  input  logic            clk,
  output logic [XLEN-1:0] mem_rdata     // read data
);
  dmem #(.XLEN(XLEN), .WORDS(4096)) u_dmem(
    .clk(clk), .we(ctrl.mem_we), .addr(alu_y), .wdata(rs2_store), .rdata(mem_rdata)
  );
endmodule

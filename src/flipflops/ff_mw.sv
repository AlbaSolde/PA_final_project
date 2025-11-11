`include "isa_defs.svh"
module ff_mw #(parameter XLEN=32)(
  input  logic clk, rst, flush, stall,
  input  logic [XLEN-1:0] mem_rdata_in, alu_y_in,
  input  logic [4:0]      rd_in,
  input  ctrl_t           ctrl_in,
  output logic [XLEN-1:0] mem_rdata_out, alu_y_out,
  output logic [4:0]      rd_out,
  output ctrl_t           ctrl_out
);
  always_ff @(posedge clk or posedge rst) begin
    if (rst || flush) begin
      mem_rdata_out <= '0;
      alu_y_out     <= '0;
      rd_out        <= 5'd0;
      ctrl_out      <= '0;
    end else if (!stall) begin
      mem_rdata_out <= mem_rdata_in;
      alu_y_out     <= alu_y_in;
      rd_out        <= rd_in;
      ctrl_out      <= ctrl_in;
    end
  end
endmodule
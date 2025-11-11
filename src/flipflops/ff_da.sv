`include "isa_defs.svh"
module ff_da #(parameter XLEN=32)(
  input  logic clk, rst, flush, stall,
  input  logic [XLEN-1:0] pc_in, rs1_in, rs2_in, imm_in, brimm_in,
  input  logic [4:0]      rd_in, rs1_idx_in, rs2_idx_in,
  input  ctrl_t           ctrl_in,
  output logic [XLEN-1:0] pc_out, rs1_out, rs2_out, imm_out, brimm_out,
  output logic [4:0]      rd_out, rs1_idx_out, rs2_idx_out,
  output ctrl_t           ctrl_out
);
  always_ff @(posedge clk or posedge rst) begin
    if (rst || flush) begin
      pc_out      <= '0;
      rs1_out     <= '0;
      rs2_out     <= '0;
      imm_out     <= '0;
      brimm_out   <= '0;
      rd_out      <= 5'd0;
      rs1_idx_out <= 5'd0;
      rs2_idx_out <= 5'd0;
      ctrl_out    <= '0;   // <<< NOP: todas las enables a 0
    end else if (!stall) begin
      pc_out      <= pc_in;
      rs1_out     <= rs1_in;
      rs2_out     <= rs2_in;
      imm_out     <= imm_in;
      brimm_out   <= brimm_in;
      rd_out      <= rd_in;
      rs1_idx_out <= rs1_idx_in;
      rs2_idx_out <= rs2_idx_in;
      ctrl_out    <= ctrl_in;
    end
  end
endmodule

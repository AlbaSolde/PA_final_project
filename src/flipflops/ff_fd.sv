module ff_fd #(parameter XLEN=32)(
  input  logic clk, rst,
  input  logic flush, stall,
  input  logic [XLEN-1:0] pc_in, instr_in,
  output logic[XLEN-1:0] pc_out, instr_out
);
  localparam logic [XLEN-1:0] INSTR_NOP = '0; // opcional: usa encoding real

  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      pc_out    <= '0;
      instr_out <= INSTR_NOP;
    end else if (flush) begin
      pc_out    <= '0;
      instr_out <= INSTR_NOP;
    end else if (!stall) begin
      pc_out    <= pc_in;
      instr_out <= instr_in;
    end
    // else: mantener (stall)
  end
endmodule

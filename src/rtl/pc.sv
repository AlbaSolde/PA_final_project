`default_nettype none

module pc #(parameter XLEN=32) (
  input  logic            clk,
  input  logic            rst,     // reset
  input  logic            en,       // enable d’actualització
  input  logic [XLEN-1:0] pc_next,
  output logic [XLEN-1:0] pc
);
  always_ff @(posedge clk or posedge rst) begin
    if (rst)    pc <= '0;
    else if (en) pc <= pc_next;     // si en=0, PC es manté
  end
endmodule

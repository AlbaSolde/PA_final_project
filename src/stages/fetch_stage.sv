`include "isa_defs.svh"
module fetch_stage #(parameter XLEN=32) (
  input  logic            clk, rst,
  input  logic            stall,      // congela del pipeline
  input  logic            branch_taken, // si s'ha de fer el branch/jump
  input  logic [XLEN-1:0] pc_jump,   // direcció següent (branch/jump) 
  output logic [XLEN-1:0] pc,        // pc actual
  output logic [XLEN-1:0] pc_plus4,  // pc + 4
  output logic [XLEN-1:0] instr      // instrucció llegida
);
  logic [XLEN-1:0] PCsel;
  assign pc_plus4 = pc + 32'd4; // següent instrucció (+4 bytes)
  assign PCsel  = branch_taken ? pc_jump : pc_plus4; // MUX següent PC - jump/branch o pc+4

  pc   #(.XLEN(XLEN)) u_pc   (.clk(clk), .rst(rst), .en(branch_taken ? 1'b1 : !stall), .pc_next(PCsel), .pc(pc)); // PC module
  imem                  u_imem(.addr(pc), .instr(instr)); // Instruction Memory module
endmodule


`include "isa_defs.svh"
`default_nettype none

module fetch_stage #(parameter XLEN=32) (
  input  logic            clk, rst,
  input  logic            stall,      // congela del pipeline
  input  logic            branch_taken, // si s'ha de fer el branch/jump
  input  logic [XLEN-1:0] pc_jump,      // direcció següent (branch/jump) 
  input  logic [31:0]     instr_in,     // ICACHE: desde icache
  output logic [XLEN-1:0] pc,           // pc actual
  output logic [XLEN-1:0] pc_plus4,     // pc + 4
  output logic [XLEN-1:0] instr         // instrucció llegida
);
  // següent instrucció (+4 bytes)
  logic [XLEN-1:0] PCsel;
  assign pc_plus4 = pc + 32'd4;  

  // MUX següent PC - jump/branch o pc+4
  assign PCsel  = branch_taken ? pc_jump : pc_plus4; 

  // --- PC + IMEM ---
   pc #(.XLEN(XLEN)) u_pc (
    .clk(clk),
    .rst(rst),
    .en(!stall),       // si hay stall, PC se congela
    .pc_next(PCsel),
    .pc(pc)
  );
  // imem u_imem(.addr(pc), .instr(instr)); 
  assign instr = instr_in; // ICACHE: desde icache

endmodule
// ICACHE: Es lo nou afegit per les icaches


`include "isa_defs.svh"
module alu_stage #(parameter XLEN=32) (
  input  logic [XLEN-1:0] pc,
  input  logic [XLEN-1:0] rs1, rs2, imm,
  input  logic [XLEN-1:0] branch_imm,
  input  ctrl_t           ctrl,
  // comparador para branch
  output logic [XLEN-1:0] pc_jump,
  // datos hacia ALU/MEM
  output logic [XLEN-1:0] alu_y,
  output logic [XLEN-1:0] rs2_store, // para store
  output logic            branch_taken
);
  // MUX ALU input select
  logic [XLEN-1:0] Asel, Bsel;
  assign Asel = ctrl.is_branch ? pc : rs1; // Si es un op branch, alu_a = pc, si no, alu_a = rs1
  assign Bsel = ctrl.is_branch ? branch_imm : (ctrl.use_imm ? imm : rs2); // Si es un op branch, alu_b = branch_imm, si no, prova use_imm=1, alu_b=imm; si no, alu_b=rs2

  alu #(.XLEN(XLEN)) u_alu(.a(Asel), .b(Bsel), .op(ctrl.alu_op), .y(alu_y));
  assign pc_jump = alu_y; // pc + branch_imm
  assign rs2_store = rs2; // per a la memòria (store cases)

  // branch comparator (usa rs1/rs2) i per saber si es pren el branch
  logic beq, blt, bgt;
  brcomp #(.XLEN(XLEN)) u_brcomp(.a(rs1), .b(rs2), .eq(beq), .lt(blt), .gt(bgt));
  assign branch_taken =
      ctrl.is_branch
      && (
           (ctrl.br_type == BR_EQ && beq)
        || (ctrl.br_type == BR_LT && blt)
        || (ctrl.br_type == BR_GT && bgt)
      );

endmodule

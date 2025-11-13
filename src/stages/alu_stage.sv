`include "isa_defs.svh"
module alu_stage #(parameter XLEN=32) (
  input  logic [XLEN-1:0] pc,
  input  logic [XLEN-1:0] rs1, rs2, imm,
  input  ctrl_t           ctrl,
  // comparador para branch
  // datos hacia ALU/MEM
  output logic [XLEN-1:0] alu_y,
  output logic [XLEN-1:0] rs2_store, // per store
  output logic            branch_taken
);

  // En cas de branch: Shift 2 (per pasar PC)
  logic [XLEN-1:0] branch_imm; 
  assign branch_imm = imm << 2;

  // MUX ALU input select
  logic [XLEN-1:0] Asel, Bsel;
  assign Asel = ctrl.is_branch ? pc : rs1; // Si es branch, alu_a = pc, si no, alu_a = rs1
  assign Bsel = (ctrl.is_branch||ctrl.is_jump) ? branch_imm : ctrl.use_imm ? imm : rs2; // Si es branch, alu_b = branch_imm, si no, prova use_imm=1, alu_b=imm; si no, alu_b=rs2

  // --- ALU ---
  alu #(.XLEN(XLEN)) u_alu(.a(Asel), .b(Bsel), .op(ctrl.alu_op), .y(alu_y));
  assign rs2_store = rs2; // per a la memòria (store cases)

  logic beq, blt, bgt;
  // --- BRANCH COMPARE ---
  brcomp #(.XLEN(XLEN)) u_brcomp(.a(rs1), .b(rs2), .eq(beq), .lt(blt), .gt(bgt));
  assign branch_taken =
      ctrl.is_branch
      && (
           (ctrl.br_type == BR_EQ && beq)
        || (ctrl.br_type == BR_LT && blt)
        || (ctrl.br_type == BR_GT && bgt)
      ) || ctrl.is_jump; // El salt al PC s'ha de fer si es JUMP

endmodule

`include "isa_defs.svh"
`default_nettype none

module imm_gen #(parameter XLEN=32) (
  input  logic [31:0]     instr,
  output logic [XLEN-1:0] imm_ext
);

  // --- Campos de la instrucción ---
  opcode_e    opcode;
  logic [10:0] low_off;
  logic  [4:0] rb_off, rd_off;

  assign opcode  = opcode_e'(instr[OP_HI:OP_LO]);
  assign low_off = instr[OFF_HI:OFF_LO];
  assign rb_off  = instr[RB_HI:RB_LO];
  assign rd_off  = instr[RD_HI:RD_LO];

  // Immediats complets
  wire [15:0] imm16_I    = {rb_off, low_off};          // I-type
  wire [15:0] imm16_SB   = {rd_off, low_off};          // S/B-type
  wire [20:0] imm21_J    = {rd_off, rb_off, low_off};  // J-type

  // Extenxió de signe
  wire [XLEN-1:0] imm_I_ext  = {{(XLEN-16){imm16_I[15]}},  imm16_I};
  wire [XLEN-1:0] imm_SB_ext = {{(XLEN-16){imm16_SB[15]}}, imm16_SB};
  wire [XLEN-1:0] imm_J_ext  = {{(XLEN-21){imm21_J[20]}}, imm21_J};

  // Decodificación per assignar imm_ext més tard
  wire is_I  = (opcode==OP_ADDI) || (opcode==OP_SUBI) || (opcode==OP_MULI) ||
               (opcode==OP_DIVI) || (opcode==OP_LW)   || (opcode==OP_LDB);

  wire is_SB = (opcode==OP_SW) || (opcode==OP_STB) ||
               (opcode==OP_BEQ) || (opcode==OP_BGT) || (opcode==OP_BLT)
               /* || (opcode==OP_BNE) si lo tienes */ ;

  wire is_J  = (opcode==OP_JUMP);

  // Immediat Selector
  assign imm_ext = is_I  ? imm_I_ext  :
                   is_SB ? imm_SB_ext :
                   is_J  ? imm_J_ext  :
                            '0;

endmodule

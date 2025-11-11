`ifndef ENCODERS_SVH
`define ENCODERS_SVH

// Encoders d'instruccions
// Falten tipo B, J i U

// R-type: use ra, rb; imm11 = 0 --- aqui va ADD, SUB, etc.
function automatic logic [31:0] ENC_R(
  opcode_e      op,
  logic [4:0]   rd,
  logic [4:0]   ra,
  logic [4:0]   rb
);
  logic [31:0] instr = '0;
  instr[OP_HI:OP_LO]  = op;
  instr[RD_HI:RD_LO]  = rd;
  instr[RA_HI:RA_LO]  = ra;
  instr[RB_HI:RB_LO]  = rb;
  return instr;
endfunction

// I-type: use ra, imm11; rb = 0 -- aqui va LW, ADDI, etc.
function automatic logic [31:0] ENC_I(
  opcode_e            op,
  logic   [4:0]       rd, 
  logic   [4:0]       ra, 
  logic signed [10:0] imm11 
);
  logic [31:0] instr = '0;
  instr[OP_HI:OP_LO]   = op;
  instr[RD_HI:RD_LO]   = rd;
  instr[RA_HI:RA_LO]   = ra;
  instr[RB_HI:RB_LO]   = 5'd0;
  instr[OFF_HI:OFF_LO] = imm11[10:0];
  return instr;
endfunction

// S-type: usa ra (base), rb (dato), imm11; rd no se usa -- aqui va SW
function automatic logic [31:0] ENC_S( // st a mem[ra + imm11] = rb
  opcode_e            op,
  logic   [4:0]       rb,
  logic signed [10:0] imm11,  // offset
  logic   [4:0]       ra    // base
);
  logic [31:0] instr = '0;
  instr[OP_HI:OP_LO]   = op;
  instr[RD_HI:RD_LO]   = 5'd0;
  instr[RA_HI:RA_LO]   = ra;
  instr[RB_HI:RB_LO]   = rb;
  instr[OFF_HI:OFF_LO] = imm11[10:0];
  return instr;
endfunction

// B-type: usa ra, rb, imm11; rd no se usa -- aqui va BEQ, BNE, etc.
function automatic logic [31:0] ENC_B(
  opcode_e            op,
  logic   [4:0]       ra,
  logic   [4:0]       rb,
  logic signed [10:0] imm11
);
  logic [31:0] instr = '0;
  instr[OP_HI:OP_LO]   = op;
  instr[RD_HI:RD_LO]   = 5'd0;
  instr[RA_HI:RA_LO]   = ra;
  instr[RB_HI:RB_LO]   = rb;
  instr[OFF_HI:OFF_LO] = imm11[10:0];
  return instr;
endfunction


`endif // ENCODERS_SVH

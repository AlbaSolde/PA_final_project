`ifndef ENCODERS_SVH
`define ENCODERS_SVH

// Encoders d'instruccions
// Falten LDB, STB

// R-type: use ra, rb; imm11 = 0 --- ADD, SUB, MUL, DIV, AND, OR, XOR.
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

// I-type: use ra, imm11; rb = 0 -- LW (LDW), LDB, ADDI, SUBI, MULI, DIVI.
// imm = offset + rb --> 16 bits
function automatic logic [31:0] ENC_I(
  opcode_e            op,
  logic   [4:0]       rd, 
  logic signed [15:0] offset, 
  logic   [4:0]       ra 
);
  logic [31:0] instr = '0;
  instr[OP_HI:OP_LO]   = op;
  instr[RD_HI:RD_LO]   = rd;
  instr[RA_HI:RA_LO]   = ra;
  instr[RB_HI:RB_LO]   = offset[15:11]; // rb = High offset (5 bits)
  instr[OFF_HI:OFF_LO] = offset[10:0]; // Low offset
  return instr;
endfunction

// S-type: usa ra (base), rb (dato), imm11; rd = 0 -- SW (STW), STB.
// imm = offset + rd --> 16 bits
function automatic logic [31:0] ENC_S( // sw: mem[ra + imm11] = rb
  opcode_e            op,
  logic   [4:0]       rb,
  logic signed [15:0] offset, // offset
  logic   [4:0]       ra      // base
);
  logic [31:0] instr = '0;
  instr[OP_HI:OP_LO]   = op;
  instr[RD_HI:RD_LO]   = offset[15:11]; // rd = High offset (5 bits)
  instr[RA_HI:RA_LO]   = ra;
  instr[RB_HI:RB_LO]   = rb;
  instr[OFF_HI:OFF_LO] = offset[10:0]; // low offset
  return instr;
endfunction

// B-type: usa ra, rb, imm11; rd = 0 -- BEQ, BNE, BLT.
// imm = offset + rd --> 16 bits
function automatic logic [31:0] ENC_B(
  opcode_e            op,
  logic   [4:0]       ra,
  logic   [4:0]       rb,
  logic signed [15:0] offset
);
  logic [31:0] instr = '0;
  instr[OP_HI:OP_LO]   = op;
  instr[RD_HI:RD_LO]   = offset[15:11]; // rd = High offset (5 bits)
  instr[RA_HI:RA_LO]   = ra;
  instr[RB_HI:RB_LO]   = rb;
  instr[OFF_HI:OFF_LO] = offset[10:0]; // Low offset
  return instr;

endfunction

// J-type: usa ra, imm11; rd = 0, rb = 0 -- JUMP.
// imm = offset + rd + rb -> 21 bits
  function automatic logic [31:0] ENC_J(
    opcode_e            op,
    logic   [4:0]       ra,
    logic signed [20:0] offset
  );
    logic [31:0] instr = '0;
    instr[OP_HI:OP_LO]   = op;
    instr[RD_HI:RD_LO]   = offset[20:16]; // rd = High offset (5 bits)
    instr[RA_HI:RA_LO]   = ra;
    instr[RB_HI:RB_LO]   = offset[15:11]; // rb = Middle offset (5 bits)
    instr[OFF_HI:OFF_LO] = offset[10:0];  // Low offset
    return instr;

endfunction

`endif // ENCODERS_SVH

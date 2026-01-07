`ifndef ISA_DEFS_SVH
`define ISA_DEFS_SVH

// ---- ALU ops ----
typedef enum logic [2:0] {
  ALU_ADD = 3'd0,
  ALU_SUB = 3'd1,
  ALU_MUL = 3'd2,
  ALU_DIV = 3'd3,
  ALU_AND = 3'd4,
  ALU_OR  = 3'd5,
  ALU_XOR = 3'd6
} aluop_e;

// ---- Opcodes (6 bits) ----
typedef enum logic [5:0] {
  // R-TYPE
  OP_ADD  = 6'h00,
  OP_SUB  = 6'h01,
  OP_MUL  = 6'h02,
  OP_DIV  = 6'h03,

  // Inmediatos aritméticos
  // I-TYPE
  OP_ADDI = 6'h04,
  OP_SUBI = 6'h05,
  OP_MULI = 6'h06,
  OP_DIVI = 6'h07,

  // Lógicos registro-registro
  // R-TYPE
  OP_AND  = 6'h08,
  OP_OR   = 6'h09,
  OP_XOR  = 6'h0A,

  // STORE + LOAD
  // I-TYPE
  OP_LW = 6'h0B, 
  OP_LDB= 6'h0C, 
  //S-TYPE
  OP_SW = 6'h0D,
  OP_STB= 6'h0E,

  // BRANCES
  // B-TYPE
  OP_BEQ = 6'h0F,
  OP_BLT = 6'h10,
  OP_BGT = 6'h11,

  // JUMPS
  // I-TYPE 
  OP_JUMP= 6'h12

} opcode_e;

typedef enum logic [1:0] { 
  BR_NONE=2'd0, BR_EQ=2'd1, BR_LT=2'd2, BR_GT=2'd3 
} br_t;

// Bundle de control mínimo que pasaremos por los FF
typedef struct packed {
  logic    reg_we;     // Register write enable
  logic    mem_we;     // Memory write enable
  logic    mem_re;     // Memory read enable
  logic    use_imm;    // B <- imm
  logic    is_branch;  // BRANCHES
  logic    is_jump;    // JUMP
  logic    is_load;    // LOAD
  logic    is_mul;     // MUL --> 5 extra cycles!
  logic    byte_access;   // 0 -> no acces -> word, 1 -> byte
  aluop_e  alu_op;     // operació ALU
  br_t     br_type;    // tipo de branch
} ctrl_t; 


// ---- Format instrucció - així es com estan a les slides ----
// [31:21] offset (low offset by default)
// [20:16] ra
// [15:11]  rb
// [10:6]   rd
// [5:0]   opcode
localparam int OFF_HI = 31, OFF_LO = 21;  // 11 bits  
localparam int RA_HI  = 20, RA_LO  = 16;  // 5 bits
localparam int RB_HI  = 15, RB_LO  = 11;  // 5 bits
localparam int RD_HI  = 10,  RD_LO  = 6;  // 5 bits
localparam int OP_HI  = 5,  OP_LO  = 0;   // 6 bits

`endif // ISA_DEFS_SVH
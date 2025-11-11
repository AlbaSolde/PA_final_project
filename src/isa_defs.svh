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
  OP_ADD  = 6'h00,
  OP_SUB  = 6'h01,
  OP_MUL  = 6'h02,
  OP_DIV  = 6'h03,

  // Inmediatos aritméticos
  OP_ADDI = 6'h04,
  OP_SUBI = 6'h05,
  OP_MULI = 6'h06,
  OP_DIVI = 6'h07,

  // Lógicos registro-registro
  OP_AND  = 6'h08,
  OP_OR   = 6'h09,
  OP_XOR  = 6'h0A,

  // STORE + LOAD
  OP_SW = 6'h0B,
  OP_LW = 6'h0C,

  // BRANCES
  OP_BEQ = 6'h0D,
  OP_BLT = 6'h0E,
  OP_BGT = 6'h0F

} opcode_e;

typedef enum logic [1:0] { 
  BR_NONE=2'd0, BR_EQ=2'd1, BR_LT=2'd2, BR_GT=2'd3 
} br_t;

// Bundle de control mínimo que pasaremos por los FF
typedef struct packed {
  logic    reg_we;     // Registro write enable
  logic    mem_we;     // Memoria write enable
  logic    use_imm;    // B <- imm
  logic    is_branch;  // operación de salto condicional - aunque despues no se use por el branch_taken
  logic    is_load;    // indica si es una operació de LOAD
  aluop_e  alu_op;     // operación ALU - ALUsel
  br_t     br_type;
} ctrl_t; 


// El Opcode es el que ve la instrucció i li diu a l'ALU quina operació ha de fer.

// ---- Format instrucció - així es com estan a les slides ----
// [31:21] offset/imm11
// [20:16] ra
// [15:11]  rb
// [10:6]   rd
// [5:0]   opcode
localparam int OFF_HI = 31, OFF_LO = 21;  // 11 bits  
localparam int RA_HI  = 20, RA_LO  = 16;
localparam int RB_HI  = 15, RB_LO  = 11;
localparam int RD_HI  = 10,  RD_LO  = 6;
localparam int OP_HI  = 5,  OP_LO  = 0;   // 6 bits

`endif // ISA_DEFS_SVH
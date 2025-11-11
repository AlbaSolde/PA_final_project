`include "isa_defs.svh"
`default_nettype none

module decode_stage #(parameter XLEN=32) (
  input  logic            clk, rst,
  input  logic [XLEN-1:0] instr,
  // canal de writeback (desde WB)
  input  logic [XLEN-1:0] wdata,
  input  logic [4:0]      waddr,
  input  logic            we,
  // salidas hacia flipflop
  output logic [4:0]      ra, rb, rd,             // direcciones de registros
  output logic [XLEN-1:0] rs1, rs2, imm,          // datos leídos + inmediato
  output logic [XLEN-1:0] branch_imm,             // sign-extend + shift imm branch
  output ctrl_t           ctrl
);

  // --- Decode ---
  opcode_e     opcode;
  logic [10:0] offset;

  assign opcode = opcode_e'(instr[OP_HI:OP_LO]);
  assign rd     = instr[RD_HI:RD_LO];
  assign ra     = instr[RA_HI:RA_LO];
  assign rb     = instr[RB_HI:RB_LO];
  assign offset = instr[OFF_HI:OFF_LO];

  // --- Regfile ---
  regfile u_rf (
    .clk   (clk), .rst(rst),
    .we    (we),
    .waddr (waddr),
    .wdata (wdata),
    .raddr1(ra), .raddr2(rb),
    .rdata1(rs1), .rdata2(rs2)   // datos leídos
  );

  // --- Inmediatos ---
  imm_gen #(.XLEN(XLEN)) u_imm(.instr(instr), .imm(imm));
  // Sign-extend de 11 bits + shift-left 2 para branch
  assign branch_imm = ( {{(XLEN-11){offset[10]}}, offset} ) << 2;

  // --- Lógica de control ---
  always_comb begin
    // Por defecto, NOP
    ctrl = '0;

    if (!rst) begin
      // Permisos según opcode
      case (opcode)
        // R y lógicas
        OP_ADD, OP_SUB, OP_MUL, OP_DIV,
        OP_AND, OP_OR, OP_XOR: begin
          ctrl.reg_we = 1'b1;
        end

        // Inmediatos aritméticos
        OP_ADDI, OP_SUBI, OP_MULI, OP_DIVI: begin
          ctrl.reg_we  = 1'b1;
          ctrl.use_imm = 1'b1;
        end

        // Loads/Stores
        OP_LW: begin
          ctrl.reg_we  = 1'b1;
          ctrl.use_imm = 1'b1;
          ctrl.is_load = 1'b1;
          ctrl.alu_op  = ALU_ADD; // base + offset
        end
        OP_SW: begin
          ctrl.mem_we  = 1'b1;
          ctrl.use_imm = 1'b1;
          ctrl.alu_op  = ALU_ADD; // base + offset
        end

        // Branches
        OP_BEQ, OP_BLT, OP_BGT: begin
          ctrl.is_branch = 1'b1;
          ctrl.alu_op    = ALU_ADD; // pc + branch_imm
          case (opcode)
            OP_BEQ: ctrl.br_type = BR_EQ;
            OP_BLT: ctrl.br_type = BR_LT;
            OP_BGT: ctrl.br_type = BR_GT;
            default: ; // NOP
          endcase
        end

        default: ; // NOP
      endcase

      // Operación ALU
      case (opcode)
        OP_ADD,  OP_ADDI: ctrl.alu_op = ALU_ADD;
        OP_SUB,  OP_SUBI: ctrl.alu_op = ALU_SUB;
        OP_MUL,  OP_MULI: ctrl.alu_op = ALU_MUL;
        OP_DIV,  OP_DIVI: ctrl.alu_op = ALU_DIV;
        OP_AND:  ctrl.alu_op = ALU_AND;
        OP_OR :  ctrl.alu_op = ALU_OR;
        OP_XOR:  ctrl.alu_op = ALU_XOR;
        default:;
      endcase
    end
  end
endmodule

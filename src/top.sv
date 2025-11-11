`include "isa_defs.svh"
`default_nettype none
module top #(parameter XLEN=32) (input logic clk, input logic rst);

  logic alu_branch_taken;

  // BYPASSES
  logic [XLEN-1:0] bypass_rs1, bypass_rs2; // cabeados a la entrada del ALU desde la salida de alu


  // ---------------- FETCH ----------------
  logic [XLEN-1:0] f_pc, f_pc4, f_instr;
  logic [XLEN-1:0] pc_jump;  // address ALU si branch/jump

  fetch_stage #(.XLEN(XLEN)) u_fetch (
    .clk(clk), .rst(rst),
    .stall(stall),
    .branch_taken(alu_branch_taken),
    .pc_jump(pc_jump),
    .pc(f_pc), .pc_plus4(f_pc4), .instr(f_instr)
  );

  // -------- FETCH/DECODE (ff_fd) ---------
  logic [XLEN-1:0] d_pc, d_instr;

  ff_fd #(.XLEN(XLEN)) u_fffd (
    .clk(clk), .rst(rst),
    .flush(flush),  // limpiar en caso de branch tomado o hazard load           
    .stall(stall),            // congelar en caso de hazard load      
    .pc_in(f_pc), .instr_in(f_instr),
    .pc_out(d_pc), .instr_out(d_instr)
  );

  // ---------------- DECODE ----------------
  logic [4:0] d_ra, d_rb, d_rd;
  logic [XLEN-1:0] d_rs1, d_rs2, d_imm, d_brimm;

  // Señales de WB que vuelven al regfile
  logic [XLEN-1:0] wb_wdata;
  logic [4:0]      wb_rd;
  logic            wb_we;

  ctrl_t d_ctrl;

  decode_stage #(.XLEN(XLEN)) u_decode (
    .clk(clk), .rst(rst),
    .instr(d_instr),
    // *** Canal de WB ***
    .wdata(wb_wdata),
    .waddr(wb_rd),
    .we   (wb_we),
    .ra(d_ra), .rb(d_rb), .rd(d_rd),
    .rs1(d_rs1), .rs2(d_rs2), .imm(d_imm),
    .branch_imm(d_brimm),
    .ctrl(d_ctrl)
  );

  // -------- DECODE/ALU (ff_da) --------
  logic [XLEN-1:0] alu_pc, alu_rs1, alu_rs2, alu_imm, alu_brimm;
  logic [4:0]      alu_rd, alu_ra, alu_rb;
  ctrl_t           alu_ctrl;

  ff_da #(.XLEN(XLEN)) u_ffda (
    .clk(clk), .rst(rst),
    .flush(flush | bubble),      
    .stall(1'b0),           
    .pc_in(d_pc), .rs1_in(d_rs1), .rs2_in(d_rs2),
    .imm_in(d_imm), .brimm_in(d_brimm),
    .rd_in(d_rd), .rs1_idx_in(d_ra), .rs2_idx_in(d_rb),
    .ctrl_in(d_ctrl),
    .pc_out(alu_pc), .rs1_out(alu_rs1), .rs2_out(alu_rs2),
    .imm_out(alu_imm), .brimm_out(alu_brimm),
    .rd_out(alu_rd), .rs1_idx_out(alu_ra), .rs2_idx_out(alu_rb),
    .ctrl_out(alu_ctrl)
  );

  // ---------------- ALU ---------------
  logic [XLEN-1:0] alu_y, alu_rs2_store;
  alu_stage #(.XLEN(XLEN)) u_alu (
    .pc(alu_pc),
    .rs1(bypass_rs1),     
    .rs2(bypass_rs2),     
    .imm(alu_imm),
    .branch_imm(alu_brimm),
    .ctrl(alu_ctrl),
    .pc_jump(pc_jump),
    .alu_y(alu_y),
    .rs2_store(alu_rs2_store),
    .branch_taken(alu_branch_taken)
  );

  // -------- ALU/MEM (ff_am) ----------
  logic [XLEN-1:0] mem_alu_y, mem_rs2;
  logic [4:0]      mem_rd;
  ctrl_t           mem_ctrl;

  ff_am #(.XLEN(XLEN)) u_ffam (
    .clk(clk), .rst(rst), 
    .flush(1'b0), 
    .stall(1'b0),        
    .alu_y_in(alu_y), .rs2_in(alu_rs2_store),
    .rd_in(alu_rd), .ctrl_in(alu_ctrl),
    .alu_y_out(mem_alu_y), .rs2_out(mem_rs2),
    .rd_out(mem_rd), .ctrl_out(mem_ctrl)
  );

  // ---------------- MEM ---------------
  logic [XLEN-1:0] mem_rdata;
  memory_stage #(.XLEN(XLEN)) u_memory (
    .ctrl(mem_ctrl), .alu_y(mem_alu_y), .rs2_store(mem_rs2),
    .clk(clk), .mem_rdata(mem_rdata)
  );

  // -------- MEM/WB (ff_mw) --------
  logic [XLEN-1:0] wb_mem_rdata, wb_alu_y;
  ctrl_t           wb_ctrl;


  ff_mw #(.XLEN(XLEN)) u_ffmw (
    .clk(clk), .rst(rst), .flush(1'b0), .stall(1'b0),
    .mem_rdata_in(mem_rdata), .alu_y_in(mem_alu_y),
    .rd_in(mem_rd), .ctrl_in(mem_ctrl),
    .mem_rdata_out(wb_mem_rdata), .alu_y_out(wb_alu_y),
    .rd_out(wb_rd), .ctrl_out(wb_ctrl)
  );

  // ---------------- WB ----------------
  wb_stage #(.XLEN(XLEN)) u_wb (
    .ctrl(wb_ctrl), .alu_y(wb_alu_y), .mem_rdata(wb_mem_rdata),
    .WBsel(wb_wdata)
  );
  assign wb_we = wb_ctrl.reg_we;


  // BYPASSES
  // rs1 bypass from MEM and WB - MEM has priority over WB
  assign bypass_rs1 = (mem_rd == alu_ra && !mem_ctrl.is_load && mem_rd != 0 && mem_ctrl.reg_we) ? mem_alu_y : (wb_rd == alu_ra && wb_rd != 0 && wb_ctrl.reg_we) ? wb_wdata : alu_rs1;
  // rs2 bypass from MEM and WB - MEM has priority over WB
  assign bypass_rs2 = (mem_rd == alu_rb && !mem_ctrl.is_load && mem_rd != 0 && mem_ctrl.reg_we) ? mem_alu_y : (wb_rd == alu_rb && wb_rd != 0 && wb_ctrl.reg_we) ? wb_wdata : alu_rs2;

  // IS LOAD FIRST - NEED TO STALL
  logic hazard_load;
  logic flush; // Para limpiar el pipeline en caso de salto tomado - con NOPs
  logic stall; // Para detener el pipeline en caso de hazard con load
  logic bubble; // burbuja para insertar NOPs

  // Si la instrucción en ALU es load y el destino coincide con alguna fuente en decode
  assign hazard_load = alu_ctrl.is_load && (alu_rd != 5'd0) && ((alu_rd == d_ra) || (alu_rd == d_rb));
  always_comb begin
    // valores por defecto - no hazard
    stall  = 1'b0;
    flush  = 1'b0;
    bubble = 1'b0;
    if (alu_branch_taken) begin
      flush  = 1'b1;      // limpia IF/ID e ID/EX
    end else if (hazard_load) begin
      stall  = 1'b1;      // congela IF/ID (y PC si tienes enable)
      bubble = 1'b1;      // NOP en ID/EX
    end
  end
  

endmodule

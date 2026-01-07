`include "isa_defs.svh"
`default_nettype none
module top #(parameter XLEN=32) (input logic clk, input logic rst);

  // BYPASSES - senyals de control
  logic alu_branch_taken;
  logic [XLEN-1:0] bypass_rs1, bypass_rs2; // entrada a la ALU desde els stages posteriors
  
  // IS LOAD FIRST - NEED TO STALL
  logic hazard_load; // indica si hi ha hazard per load
  // MUL CASE -> 5 CYCLES
  logic mul_active;         // estamos en medio de un MUL multi-cicle
  logic [2:0] mul_count;    // comptador 0..4 dels cicles de MUL
  
  // FLIP-FLOP OP ASSIGNMENT
  logic flush; // Per NOPs
  logic stall_load, stall_mul; // Per congelar
  logic bubble; // Bombolla per NOPs

  // ---------------- CACHES stalls ----------------
  logic ic_stall;
  logic dc_stall;
  
  // store-buffer integration
  logic mem_stall;     // stall requested by memory_stage (SB full on store-hit OR dc_stall)
  logic dc_hit_out;    // hit flag from dcache (for store-hit decision)

  // dcache drain interface (from memory_stage)
  logic        dc_drain_valid;
  logic [31:0] dc_drain_addr;
  logic [31:0] dc_drain_wdata;
  logic [3:0]  dc_drain_byte_en;
  logic        dc_drain_ready;

  // iCache -> Fetch
  logic [31:0] ic_instr;

  // memory_stage <-> dCache
  logic            dc_req_valid, dc_req_is_load, dc_req_is_store;
  logic [XLEN-1:0] dc_req_addr;
  logic [31:0]     dc_req_wdata;
  logic [3:0]      dc_req_byte_en;
  logic [31:0]     dc_resp_rdata;
  logic            dc_resp_valid;

  // iCache <-> arbiter
  logic            ic_req_valid, ic_req_is_write, ic_req_ready;
  logic [31:0]     ic_req_addr_line;
  logic [127:0]    ic_req_wdata_line;
  logic            ic_resp_valid;
  logic [127:0]    ic_resp_rdata_line;

  // dCache <-> arbiter
  logic            dc_mem_req_valid, dc_mem_req_is_write, dc_mem_req_ready;
  logic [31:0]     dc_mem_req_addr_line;
  logic [127:0]    dc_mem_req_wdata_line;
  logic            dc_mem_resp_valid;
  logic [127:0]    dc_mem_resp_rdata_line;

  // arbiter <-> mem
  logic            mem_req_valid, mem_req_is_write, mem_req_ready;
  logic [31:0]     mem_req_addr_line;
  logic [127:0]    mem_req_wdata_line;
  logic            mem_resp_valid;
  logic [127:0]    mem_resp_rdata_line;

  // stall global nuevo
  logic stall_global;
  // GLOBAL STALL signal
  //assign stall_global = stall_load | stall_mul | ic_stall | dc_stall;
  assign stall_global = stall_load | stall_mul | ic_stall | mem_stall;

  // ---------------- FETCH ----------------
  logic [XLEN-1:0] f_pc, f_pc4, f_instr;

  fetch_stage #(.XLEN(XLEN)) u_fetch (
    .clk(clk), .rst(rst),
    .stall(stall_global),
    .branch_taken(alu_branch_taken),
    .pc_jump(alu_y),  // Per si hi ha branch/jump
    .instr_in(ic_instr),
    .pc(f_pc), .pc_plus4(f_pc4), .instr(f_instr)
  );

  // ---------------- ICACHE ----------------
  icache #(.XLEN(XLEN), .LINES(4), .LINE_BITS(128)) u_icache (
    .clk(clk), .rst(rst),

    .addr(f_pc),
    .instr(ic_instr),
    .stall(ic_stall),

    // to arbiter
    .ic_req_valid(ic_req_valid),
    .ic_req_is_write(ic_req_is_write),
    .ic_req_addr_line(ic_req_addr_line),
    .ic_req_wdata_line(ic_req_wdata_line),
    .ic_req_ready(ic_req_ready),

    // from arbiter
    .ic_resp_valid(ic_resp_valid),
    .ic_resp_rdata_line(ic_resp_rdata_line)
  );


  // -------- FLIP-FLOP: FETCH/DECODE (ff_fd) ---------
  logic [XLEN-1:0] d_pc, d_instr; // SORTIDA a DECODE

  ff_fd #(.XLEN(XLEN)) u_fffd (
    .clk(clk), .rst(rst),
    .flush(flush),                     // ESBORRA amb NOPs si hi ha BRANCH     
    .stall(stall_global),              // CONGELA si hi ha LOAD HAZARD o MUL o ICACHE/DCACHE STALL
    // IN
    .pc_in(f_pc), .instr_in(f_instr),
    // OUT
    .pc_out(d_pc), .instr_out(d_instr)
  );


  // ---------------- DECODE ----------------
  logic [4:0] d_ra, d_rb, d_rd;
  logic [XLEN-1:0] d_rs1, d_rs2, d_imm;

  // Senyals del WB que tornen al DECODE
  logic [XLEN-1:0] wb_wdata;
  logic [4:0]      wb_rd;
  logic            wb_we;

  ctrl_t d_ctrl;

  decode_stage #(.XLEN(XLEN)) u_decode (
    .clk(clk), .rst(rst),
    .instr(d_instr),  // Instrucció a decodificar
    .wdata(wb_wdata), // FROM WB
    .waddr(wb_rd),    // FROM WB  
    .we   (wb_we),    // FROM WB 
    // SORTIDES de la instrucció decodificada 
    .ra(d_ra), .rb(d_rb), .rd(d_rd),
    .rs1(d_rs1), .rs2(d_rs2), .imm(d_imm),
    .ctrl(d_ctrl)
  );


  // -------- FLIP-FLOP: DECODE/ALU (ff_da) --------
  logic [XLEN-1:0] alu_pc, alu_rs1, alu_rs2, alu_imm; // SORTIDA a ALU
  logic [4:0]      alu_rd, alu_ra, alu_rb;
  ctrl_t           alu_ctrl;

  ff_da #(.XLEN(XLEN)) u_ffda (
    .clk(clk), .rst(rst),
    .flush(flush | bubble),    // ESBORRA amb NOPs si hi ha BRANCH o LOAD HAZARD 
    .stall(stall_global),              // CONGELA si hi ha LOAD HAZARD o MUL o ICACHE/DCACHE STALL
    // IN           
    .pc_in(d_pc), .rs1_in(d_rs1), .rs2_in(d_rs2),
    .imm_in(d_imm),
    .rd_in(d_rd), .rs1_idx_in(d_ra), .rs2_idx_in(d_rb),
    .ctrl_in(d_ctrl),
    // OUT
    .pc_out(alu_pc), .rs1_out(alu_rs1), .rs2_out(alu_rs2),
    .imm_out(alu_imm),
    .rd_out(alu_rd), .rs1_idx_out(alu_ra), .rs2_idx_out(alu_rb),
    .ctrl_out(alu_ctrl)
  );


  // ---------------- ALU ---------------
  logic [XLEN-1:0] alu_y, alu_rs2_store;
  alu_stage #(.XLEN(XLEN)) u_alu (
    .pc(alu_pc), .ctrl(alu_ctrl),
    .rs1(bypass_rs1),   //bypass des de MEM/WB  
    .rs2(bypass_rs2),   //bypass des de MEM/WB
    .imm(alu_imm),
    .alu_y(alu_y),
    .rs2_store(alu_rs2_store),
    .branch_taken(alu_branch_taken)
  );


  // -------- ALU/MEM (ff_am) ----------
  logic [XLEN-1:0] mem_alu_y, mem_rs2; // SORTIDA a MEM
  logic [4:0]      mem_rd;
  ctrl_t           mem_ctrl;

  ff_am #(.XLEN(XLEN)) u_ffam (
    .clk(clk), .rst(rst), 
    .flush(1'b0), 
    .stall(stall_global),  
    // IN      
    .alu_y_in(alu_y), .rs2_in(alu_rs2_store),
    .rd_in(alu_rd), .ctrl_in(alu_ctrl),
    // OUT
    .alu_y_out(mem_alu_y), .rs2_out(mem_rs2),
    .rd_out(mem_rd), .ctrl_out(mem_ctrl)
  );


  // ---------------- MEM ---------------
  logic [XLEN-1:0] mem_rdata; // Dades llegides de memòria
  memory_stage #(.XLEN(XLEN)) u_memory (
    .clk(clk), .rst(rst),
    .ctrl(mem_ctrl),
    .alu_y(mem_alu_y),
    .rs2_store(mem_rs2),

    // to dCache (normal req)
    .dc_req_valid(dc_req_valid),
    .dc_req_is_load(dc_req_is_load),
    .dc_req_is_store(dc_req_is_store),
    .dc_req_addr(dc_req_addr),
    .dc_req_wdata(dc_req_wdata),
    .dc_req_byte_en(dc_req_byte_en),

    // from dCache
    .dc_resp_rdata(dc_resp_rdata),
    .dc_resp_valid(dc_resp_valid),
    .dc_stall(dc_stall),

    // NEW: hit_out from dcache
    .dc_hit_out(dc_hit_out),

    // NEW: drain interface to dcache
    .dc_drain_valid(dc_drain_valid),
    .dc_drain_addr(dc_drain_addr),
    .dc_drain_wdata(dc_drain_wdata),
    .dc_drain_byte_en(dc_drain_byte_en),
    .dc_drain_ready(dc_drain_ready),

    // to WB
    .mem_rdata(mem_rdata),

    // NEW: stall to top
    .mem_stall(mem_stall)
  );


  // ---------------- DCACHE ----------------
  dcache #(.XLEN(XLEN), .LINES(4), .LINE_BITS(128)) u_dcache (
    .clk(clk), .rst(rst),

    // CPU side
    .req_valid(dc_req_valid),
    .req_is_load(dc_req_is_load),
    .req_is_store(dc_req_is_store),
    .req_addr(dc_req_addr),
    .req_wdata(dc_req_wdata),
    .req_byte_en(dc_req_byte_en),
    .resp_rdata(dc_resp_rdata),
    .resp_valid(dc_resp_valid),
    .stall(dc_stall),

    // To arbiter
    .dc_req_valid(dc_mem_req_valid),
    .dc_req_is_write(dc_mem_req_is_write),
    .dc_req_addr_line(dc_mem_req_addr_line),
    .dc_req_wdata_line(dc_mem_req_wdata_line),
    .dc_req_ready(dc_mem_req_ready),

    // From arbiter
    .dc_resp_valid(dc_mem_resp_valid),
    .dc_resp_rdata_line(dc_mem_resp_rdata_line),

    // NEW: drain from store buffer
    .drain_valid(dc_drain_valid),
    .drain_addr(dc_drain_addr),
    .drain_wdata(dc_drain_wdata),
    .drain_byte_en(dc_drain_byte_en),
    .drain_ready(dc_drain_ready),

    // NEW: hit output
    .hit_out(dc_hit_out)
  );




  // -------- MEM/WB (ff_mw) --------
  logic [XLEN-1:0] wb_mem_rdata, wb_alu_y; // SORTIDA a WB
  ctrl_t           wb_ctrl;


  ff_mw #(.XLEN(XLEN)) u_ffmw (
    .clk(clk), .rst(rst), 
    .flush(1'b0), 
    .stall(stall_global),
    // IN
    .mem_rdata_in(mem_rdata), .alu_y_in(mem_alu_y),
    .rd_in(mem_rd), .ctrl_in(mem_ctrl),
    // OUT
    .mem_rdata_out(wb_mem_rdata), .alu_y_out(wb_alu_y),
    .rd_out(wb_rd), .ctrl_out(wb_ctrl) // wb_rd (address) va cap a registers al DECODE
  );


  // ---------------- WB ----------------
  wb_stage #(.XLEN(XLEN)) u_wb (
    .ctrl(wb_ctrl), .alu_y(wb_alu_y), .mem_rdata(wb_mem_rdata),
    .WBsel(wb_wdata) // wb_wdata (valor) va cap a registers al DECODE
  );
  assign wb_we = wb_ctrl.reg_we;


  // BYPASSES assignments
  // rs1 bypass from MEM and WB - MEM has priority over WB
  assign bypass_rs1 = (mem_rd == alu_ra && !mem_ctrl.is_load && mem_rd != 0 && mem_ctrl.reg_we) ? mem_alu_y : (wb_rd == alu_ra && wb_rd != 0 && wb_ctrl.reg_we) ? wb_wdata : alu_rs1;
  // rs2 bypass from MEM and WB - MEM has priority over WB
  assign bypass_rs2 = (mem_rd == alu_rb && !mem_ctrl.is_load && mem_rd != 0 && mem_ctrl.reg_we) ? mem_alu_y : (wb_rd == alu_rb && wb_rd != 0 && wb_ctrl.reg_we) ? wb_wdata : alu_rs2;


  // ---------- MULTI-CYCLE MUL (5 cicles a ALU) --------------
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      mul_active <= 1'b0;
      mul_count  <= 3'd0; 
    end else if (!stall_global) begin // només comptem quan no estem en stall global (per load hazard, mul, icache o dcache)
      if (!mul_active) begin
        // Detectem que UNA instrucció MUL acaba d'entrar a ALU
        if (d_ctrl.is_mul) begin
          mul_active <= 1'b1;
          mul_count  <= 3'd3;  // cicle actual + 4 extres = 5 en total
        end
      end else begin
        // Estem enmig dels 5 cicles de MUL
        if (mul_count == 3'd0) begin
          mul_active <= 1'b0;  // ja hem consumit els 5 cicles
        end else begin
          mul_count <= mul_count - 3'd1;
        end
      end
    end
  end




  // Si la instrucción en ALU es load y el destino coincide con alguna fuente en decode
  assign hazard_load = alu_ctrl.is_load && (alu_rd != 5'd0) && ((alu_rd == d_ra) || (alu_rd == d_rb));
  always_comb begin
    // valores por defecto -> NO LOAD/BRANCH HAZARD
    stall_load  = 1'b0;
    stall_mul = 1'b0;
    flush  = 1'b0;
    bubble = 1'b0;
    if (alu_branch_taken) begin
      flush  = 1'b1;      // Neteja FETCH/DECODE e DECODE/ALU amb NOPs
    end else if (hazard_load) begin
      stall_load  = 1'b1;      // Congela FETCH/DECODE (i PC!!!!!)
      bubble = 1'b1;      // NOP en DECODE/ALU (en aquest cicle no passa res a ALU)
    end else if (mul_active) begin
      stall_mul = 1'b1;
    end
  end

  // ---------------- ARBITER ----------------
  arbiter u_arbiter (
    .clk(clk),
    .rst(rst),

    // iCache
    .ic_req_valid(ic_req_valid),
    .ic_req_is_write(ic_req_is_write),
    .ic_req_addr_line(ic_req_addr_line),
    .ic_req_wdata_line(ic_req_wdata_line),
    .ic_req_ready(ic_req_ready),
    .ic_resp_valid(ic_resp_valid),
    .ic_resp_rdata_line(ic_resp_rdata_line),

    // dCache
    .dc_req_valid(dc_mem_req_valid),
    .dc_req_is_write(dc_mem_req_is_write),
    .dc_req_addr_line(dc_mem_req_addr_line),
    .dc_req_wdata_line(dc_mem_req_wdata_line),
    .dc_req_ready(dc_mem_req_ready),
    .dc_resp_valid(dc_mem_resp_valid),
    .dc_resp_rdata_line(dc_mem_resp_rdata_line),

    // memory
    .mem_req_valid(mem_req_valid),
    .mem_req_is_write(mem_req_is_write),
    .mem_req_addr_line(mem_req_addr_line),
    .mem_req_wdata_line(mem_req_wdata_line),
    .mem_req_ready(mem_req_ready),
    .mem_resp_valid(mem_resp_valid),
    .mem_resp_rdata_line(mem_resp_rdata_line)
  );

  // ---------------- MAIN EMORY ----------------
  mem #(.XLEN(XLEN), .WORDS(4096), .LAT(10)) u_mem (
    .clk(clk),
    .rst(rst),

    .mem_req_valid(mem_req_valid),
    .mem_req_is_write(mem_req_is_write),
    .mem_req_addr_line(mem_req_addr_line),
    .mem_req_wdata_line(mem_req_wdata_line),
    .mem_req_ready(mem_req_ready),

    .mem_resp_valid(mem_resp_valid),
    .mem_resp_rdata_line(mem_resp_rdata_line)
  );


endmodule

`include "isa_defs.svh"
`default_nettype none

module memory_stage #(parameter int XLEN = 32) (
  input  logic            clk,
  input  logic            rst,
  input  ctrl_t           ctrl,
  input  logic [XLEN-1:0] alu_y,
  input  logic [XLEN-1:0] rs2_store,

  // ---------------- To dCache (normal req path) ----------------
  output logic            dc_req_valid,
  output logic            dc_req_is_load,
  output logic            dc_req_is_store,
  output logic [XLEN-1:0] dc_req_addr,
  output logic [31:0]     dc_req_wdata,
  output logic [3:0]      dc_req_byte_en,

  // ---------------- From dCache ----------------
  input  logic [31:0]     dc_resp_rdata,
  input  logic            dc_resp_valid,
  input  logic            dc_stall,

  // From dCache hit for store-buffer decision
  input  logic            dc_hit_out,

  // Drain interface to dCache (internal cache update)
  output logic            dc_drain_valid,
  output logic [31:0]     dc_drain_addr,
  output logic [31:0]     dc_drain_wdata,
  output logic [3:0]      dc_drain_byte_en,
  input  logic            dc_drain_ready,

  // ---------------- To WB ----------------
  output logic [XLEN-1:0] mem_rdata,

  // Stall request from MEM stage
  output logic            mem_stall
);

  // ----------------------------
  // 1) Detect mem-op in C stage
  // ----------------------------
  logic is_store_C, is_load_C, is_mem_C;
  assign is_store_C = ctrl.mem_we;
  assign is_load_C  = ctrl.mem_re;
  assign is_mem_C   = is_store_C || is_load_C;

  // address (byte address)
  assign dc_req_addr = alu_y;

  // byte offset in word (used for STB/LDB formatting)
  logic [1:0] byte_offset;
  assign byte_offset = alu_y[1:0];

  // ----------------------------------------
  // 2) Byte enable + store data formatting - STB (kept)
  // ----------------------------------------
  always @(*) begin
    if (is_store_C && ctrl.byte_access) begin
      case (byte_offset)
        2'd0: dc_req_byte_en = 4'b0001;
        2'd1: dc_req_byte_en = 4'b0010;
        2'd2: dc_req_byte_en = 4'b0100;
        2'd3: dc_req_byte_en = 4'b1000;
        default: dc_req_byte_en = 4'b0001;
      endcase
    end else begin
      dc_req_byte_en = 4'b1111;
    end
  end

  always @(*) begin
    if (is_store_C && ctrl.byte_access) begin
      // STB: place the byte in correct lane
      dc_req_wdata = ({24'b0, rs2_store[7:0]} << (byte_offset * 8));
    end else begin
      // SW: 32-bit
      dc_req_wdata = rs2_store[31:0];
    end
  end

  // ----------------------------------------
  // 3) Store Buffer instance (+peek)
  // ----------------------------------------
  logic        sb_push_valid, sb_push_ready;
  logic [31:0] sb_push_addr;
  logic [31:0] sb_push_wdata;
  logic [3:0]  sb_push_wmask;

  logic        sb_pop_valid, sb_pop_ready;
  logic [31:0] sb_pop_addr;
  logic [31:0] sb_pop_wdata;
  logic [3:0]  sb_pop_wmask;

  logic        sb_peek_valid;
  logic [31:0] sb_peek_addr;
  logic        sb_peek_hit;
  logic [31:0] sb_peek_wdata;
  logic [3:0]  sb_peek_wmask;

  logic sb_full, sb_empty;

  store_buffer #(.SB_SIZE(4)) u_sb (
    .clk(clk),
    .rst(rst),

    .push_valid(sb_push_valid),
    .push_addr (sb_push_addr),
    .push_wdata(sb_push_wdata),
    .push_wmask(sb_push_wmask),
    .flush(1'b0),
    .push_ready(sb_push_ready),

    .pop_valid(sb_pop_valid),
    .pop_addr (sb_pop_addr),
    .pop_wdata(sb_pop_wdata),
    .pop_wmask(sb_pop_wmask),
    .pop_ready(sb_pop_ready),

    // peek
    .peek_valid(sb_peek_valid),
    .peek_addr (sb_peek_addr),
    .peek_hit  (sb_peek_hit),
    .peek_wdata(sb_peek_wdata),
    .peek_wmask(sb_peek_wmask),

    .full (sb_full),
    .empty(sb_empty)
  );

  // ----------------------------------------
  // 4) store-hit holding
  // ----------------------------------------
  logic hold_store_hit;
  wire store_hit_now = is_store_C && dc_hit_out;

  // word-aligned store addr for SB
  wire [31:0] store_word_addr = {dc_req_addr[31:2], 2'b00};

  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      hold_store_hit <= 1'b0;
    end else begin
      if (!is_store_C) begin
        hold_store_hit <= 1'b0;
      end else begin
        if (store_hit_now) hold_store_hit <= 1'b1;
        if (sb_push_valid && sb_push_ready) hold_store_hit <= 1'b0;
      end
    end
  end

  wire store_hit_effective = store_hit_now || (is_store_C && hold_store_hit);

  // ----------------------------------------
  // 5) Stall policy: store-hit + SB full 
  // ----------------------------------------
  assign mem_stall = dc_stall || (store_hit_effective && sb_full);

  // ----------------------------------------
  // 6) Normal dcache request gating
  // ----------------------------------------
  logic suppress_req_for_drain;
  assign suppress_req_for_drain = (is_store_C && store_hit_effective && sb_full);

  assign dc_req_is_store = is_store_C && !suppress_req_for_drain;
  assign dc_req_is_load  = is_load_C  && !suppress_req_for_drain;
  assign dc_req_valid    = (dc_req_is_store || dc_req_is_load);

  // ----------------------------------------
  // 7) SB push (store hit) + ONE-SHOT (avoid duplicate pushes on global stalls)
  // ----------------------------------------
  assign sb_push_addr  = store_word_addr;
  assign sb_push_wdata = dc_req_wdata;
  assign sb_push_wmask = dc_req_byte_en;

  // One-shot state
  logic        sb_push_fired;
  logic [31:0] sb_last_addr;
  logic [31:0] sb_last_wdata;
  logic [3:0]  sb_last_wmask;

  wire same_store_sig =
      (sb_last_addr  == store_word_addr) &&
      (sb_last_wdata == dc_req_wdata) &&
      (sb_last_wmask == dc_req_byte_en);

  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      sb_push_fired <= 1'b0;
      sb_last_addr  <= 32'h0;
      sb_last_wdata <= 32'h0;
      sb_last_wmask <= 4'h0;
    end else begin
      // If not a store in C, allow next store to fire
      if (!is_store_C) begin
        sb_push_fired <= 1'b0;
      end

      // On successful push --> signature
      if (sb_push_valid && sb_push_ready) begin
        sb_push_fired <= 1'b1;
        sb_last_addr  <= store_word_addr;
        sb_last_wdata <= dc_req_wdata;
        sb_last_wmask <= dc_req_byte_en;
      end

      // If store changes while still is_store_C, re-arm
      if (is_store_C && sb_push_fired && !same_store_sig) begin
        sb_push_fired <= 1'b0;
      end
    end
  end

  // Push only once per (addr,wdata,mask) store while it stays in MEM due to global stalls
  assign sb_push_valid =
      (is_store_C && store_hit_effective && !sb_full) &&
      !(sb_push_fired && same_store_sig);

  // ----------------------------------------
  // 8) Drain control
  // ----------------------------------------
  logic want_drain;
  assign want_drain = (!sb_empty) && ( (!is_mem_C) || (is_store_C && store_hit_effective && sb_full) );

  assign dc_drain_valid   = want_drain && sb_pop_valid;
  assign dc_drain_addr    = sb_pop_addr;
  assign dc_drain_wdata   = sb_pop_wdata;
  assign dc_drain_byte_en = sb_pop_wmask;

  assign sb_pop_ready = dc_drain_valid && dc_drain_ready;

  // ----------------------------------------
  // 9) SB->LOAD forwarding
  // ----------------------------------------
  function automatic logic [31:0] apply_be32(
    input logic [31:0] oldw,
    input logic [31:0] neww,
    input logic [3:0]  be
  );
    logic [31:0] outw;
    begin
      outw = oldw;
      if (be[0]) outw[7:0]   = neww[7:0];
      if (be[1]) outw[15:8]  = neww[15:8];
      if (be[2]) outw[23:16] = neww[23:16];
      if (be[3]) outw[31:24] = neww[31:24];
      apply_be32 = outw;
    end
  endfunction

  // word-aligned load address for SB lookup
  wire [31:0] load_word_addr = {alu_y[31:2], 2'b00};

  assign sb_peek_valid = is_load_C;
  assign sb_peek_addr  = load_word_addr;

  // Base word: dcache data if available; else 0 (forwarding can still override)
  logic [31:0] base_word;
  always @(*) begin
    base_word = 32'h0;
    if (dc_resp_valid) base_word = dc_resp_rdata;
  end

  logic [31:0] merged_word;
  always @(*) begin
    merged_word = base_word;
    if (sb_peek_hit) begin
      merged_word = apply_be32(base_word, sb_peek_wdata, sb_peek_wmask);
    end
  end

  // ----------------------------------------
  // 10) Load formatting - LDB (kept)
  // ----------------------------------------
  logic [7:0] read_data_byte;
  assign read_data_byte = (merged_word >> (byte_offset * 8)) & 8'hFF;

  always @(*) begin
    mem_rdata = '0;
    if (is_load_C) begin
      if (ctrl.byte_access) begin
        // LDB signed
        mem_rdata = {{(XLEN-8){read_data_byte[7]}}, read_data_byte};
      end else begin
        // LW
        mem_rdata = merged_word;
      end
    end
  end

endmodule

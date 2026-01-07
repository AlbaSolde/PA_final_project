`default_nettype none

module store_buffer #(parameter int SB_SIZE = 4) (
  input  logic         clk,
  input  logic         rst,

  // From CPU core - top
  input  logic         push_valid,
  input  logic [31:0]  push_addr,
  input  logic [31:0]  push_wdata,
  input  logic [3:0]   push_wmask,
  input  logic         flush,
  output logic         push_ready,

  // To cache drain (oldest entry first)
  output logic         pop_valid,
  output logic [31:0]  pop_addr,
  output logic [31:0]  pop_wdata,
  output logic [3:0]   pop_wmask,
  input  logic         pop_ready,

  // NEW: Lookup for store-to-load forwarding (newest wins)
  input  logic         peek_valid,
  input  logic [31:0]  peek_addr,
  output logic         peek_hit,
  output logic [31:0]  peek_wdata,
  output logic [3:0]   peek_wmask,

  // Status
  output logic         full,
  output logic         empty
);

  localparam int PTR_W = (SB_SIZE <= 2) ? 1 : $clog2(SB_SIZE);

  logic [31:0] addr_arr  [0:SB_SIZE-1];
  logic [31:0] wdata_arr [0:SB_SIZE-1];
  logic [3:0]  wmask_arr [0:SB_SIZE-1];

  logic [PTR_W-1:0] head_ptr, tail_ptr;
  logic [$clog2(SB_SIZE+1)-1:0] sb_count;

  // Status
  assign empty      = (sb_count == 0);
  assign full       = (sb_count == SB_SIZE);
  assign push_ready = !full;

  // Pop outputs (oldest)
  assign pop_valid = !empty;
  assign pop_addr  = addr_arr[head_ptr];
  assign pop_wdata = wdata_arr[head_ptr];
  assign pop_wmask = wmask_arr[head_ptr];

  // Actions
  logic do_push, do_pop;
  assign do_push = push_valid && push_ready;
  assign do_pop  = pop_valid && pop_ready;

  function automatic [PTR_W-1:0] inc_ptr(input [PTR_W-1:0] p);
    if (p == SB_SIZE-1) inc_ptr = '0;
    else                inc_ptr = p + 1'b1;
  endfunction

  function automatic [PTR_W-1:0] dec_ptr(input [PTR_W-1:0] p);
    if (p == '0) dec_ptr = SB_SIZE-1;
    else         dec_ptr = p - 1'b1;
  endfunction

  // ----------------------------
  // NEW: Peek/lookup (combinational)
  // Newest wins: walk backwards from tail_ptr-1 for sb_count entries
  // Match at word granularity (same as your pipeline uses)
  // ----------------------------
  integer k;
  always @(*) begin
    peek_hit   = 1'b0;
    peek_wdata = 32'h0;
    peek_wmask = 4'h0;

    if (peek_valid && !empty) begin
      logic [PTR_W-1:0] p;
      p = dec_ptr(tail_ptr); // newest entry index

      for (k = 0; k < SB_SIZE; k++) begin
        if (k < sb_count) begin
          if (!peek_hit && (addr_arr[p] == peek_addr)) begin
            peek_hit   = 1'b1;
            peek_wdata = wdata_arr[p];
            peek_wmask = wmask_arr[p];
          end
          p = dec_ptr(p);
        end
      end
    end
  end

  integer i;
  always_ff @(posedge clk or posedge rst) begin
    if (rst || flush) begin
      sb_count <= '0;
      head_ptr <= '0;
      tail_ptr <= '0;
      for (i = 0; i < SB_SIZE; i++) begin
        addr_arr[i]  <= '0;
        wdata_arr[i] <= '0;
        wmask_arr[i] <= '0;
      end
    end else begin
      if (do_push) begin
        addr_arr[tail_ptr]  <= push_addr;
        wdata_arr[tail_ptr] <= push_wdata;
        wmask_arr[tail_ptr] <= push_wmask;
        tail_ptr <= inc_ptr(tail_ptr);
      end

      if (do_pop) begin
        head_ptr <= inc_ptr(head_ptr);
      end

      case ({do_push, do_pop})
        2'b10: sb_count <= sb_count + 1'b1;
        2'b01: sb_count <= sb_count - 1'b1;
        default: sb_count <= sb_count;
      endcase
    end
  end

endmodule

// Policy: drena en ciclos no-mem y no hay merge

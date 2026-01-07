`default_nettype none

module dcache #(
    parameter int XLEN      = 32,
    parameter int LINES     = 4,
    parameter int LINE_BITS = 128
) (
    input  logic             clk,
    input  logic             rst,

    // === CPU side (MEM stage) - top ===
    input  logic             req_valid,
    input  logic             req_is_load,
    input  logic             req_is_store,
    input  logic [XLEN-1:0]  req_addr,
    input  logic [31:0]      req_wdata,
    input  logic [3:0]       req_byte_en,
    output logic [31:0]      resp_rdata,
    output logic             resp_valid,
    output logic             stall,

    // === To arbiter ===
    output logic             dc_req_valid,
    output logic             dc_req_is_write,
    output logic [31:0]      dc_req_addr_line,
    output logic [127:0]     dc_req_wdata_line,
    input  logic             dc_req_ready,

    // === From arbiter ===
    input  logic             dc_resp_valid,
    input  logic [127:0]     dc_resp_rdata_line,

    // === From Store Buffer drain (internal cache update) ===
    input  logic            drain_valid,
    input  logic [31:0]     drain_addr,
    input  logic [31:0]     drain_wdata,
    input  logic [3:0]      drain_byte_en,
    output logic            drain_ready,

    // === Hit output for Store Buffer use ===
    output logic hit_out
);

    // ---------------- Address breakdown for 16B line ----------------
    localparam int INDEX_BITS = 2;        // LINES=4
    localparam int TAG_BITS   = XLEN - 6; // [31:6]

    logic [INDEX_BITS-1:0] idx;
    logic [TAG_BITS-1:0]   tag;
    logic [1:0]            word_sel;

    assign idx      = req_addr[5:4];
    assign tag      = req_addr[31:6];
    assign word_sel = req_addr[3:2];

    // ---------------- Arrays ----------------
    logic [LINES-1:0]      valid;
    logic [TAG_BITS-1:0]   tag_arr  [0:LINES-1];
    logic [LINE_BITS-1:0]  data_arr [0:LINES-1];

    // ---------------- Hit ----------------
    logic hit;
    assign hit = valid[idx] && (tag_arr[idx] == tag);

    // ---------------- Helpers ----------------
    function automatic logic [31:0] get_word(input logic [127:0] line, input logic [1:0] sel);
        case (sel)
            2'd0: get_word = line[31:0];
            2'd1: get_word = line[63:32];
            2'd2: get_word = line[95:64];
            2'd3: get_word = line[127:96];
            default: get_word = 32'h0;
        endcase
    endfunction

    function automatic logic [127:0] set_word(input logic [127:0] line, input logic [1:0] sel, input logic [31:0] w);
        logic [127:0] tmp;
        begin
            tmp = line;
            case (sel)
                2'd0: tmp[31:0]    = w;
                2'd1: tmp[63:32]   = w;
                2'd2: tmp[95:64]   = w;
                2'd3: tmp[127:96]  = w;
                default: ;
            endcase
            set_word = tmp;
        end
    endfunction

    function automatic logic [31:0] apply_be(input logic [31:0] oldw, input logic [31:0] neww, input logic [3:0] be);
        logic [31:0] outw;
        begin
            outw = oldw;
            if (be[0]) outw[7:0]   = neww[7:0];
            if (be[1]) outw[15:8]  = neww[15:8];
            if (be[2]) outw[23:16] = neww[23:16];
            if (be[3]) outw[31:24] = neww[31:24];
            apply_be = outw;
        end
    endfunction

    // ---------------- FSM ----------------
    typedef enum logic [1:0] {
        S_IDLE,
        S_RD_REQ,
        S_RD_WAIT,
        S_RESP_LOAD  // 1-cycle response after refill (like icache “restart”)
    } state_t;

    state_t state;

    // hit_out only meaningful when idle (so mem_stage can decide SB push)
    assign hit_out = (state == S_IDLE) && hit;

    // ---------------- Latched request ----------------
    logic [31:0] lat_addr;
    logic [31:0] lat_wdata;
    logic [3:0]  lat_be;
    logic        lat_is_load;
    logic        lat_is_store;

    logic [INDEX_BITS-1:0] lat_idx;
    logic [TAG_BITS-1:0]   lat_tag;
    logic [1:0]            lat_word_sel;

    // line buffer used for load miss response
    logic [127:0] line_buf;

    // aligned line address from latched addr
    logic [31:0] lat_addr_line;
    assign lat_addr_line = {lat_addr[31:4], 4'b0000};

    // ---------------- De-dup / one-shot guard ----------------
    logic        last_done_valid;
    logic [31:0] last_done_addr;
    logic        last_done_is_load;
    logic        last_done_is_store;
    logic [31:0] last_done_wdata;
    logic [3:0]  last_done_be;

    logic same_req_as_last_done;

    assign same_req_as_last_done =
        last_done_valid &&
        req_valid &&
        (req_addr     == last_done_addr) &&
        (req_is_load  == last_done_is_load) &&
        (req_is_store == last_done_is_store) &&
        ( req_is_store ? ((req_wdata == last_done_wdata) && (req_byte_en == last_done_be)) : 1'b1 );

    // ---------------- Combinational outputs ----------------
    always @(*) begin
        // defaults
        resp_valid = 1'b0;
        resp_rdata = 32'h0;

        dc_req_valid      = 1'b0;
        dc_req_is_write   = 1'b0;              // dcache only issues READs now
        dc_req_addr_line  = lat_addr_line;
        dc_req_wdata_line = 128'h0;

        // Drain only when idle and no CPU mem op is trying to use the dcache that cycle
        drain_ready = (state == S_IDLE) && !(req_valid && (req_is_load || req_is_store));

        // LOAD hit: same-cycle response
        if (state == S_IDLE && req_valid && req_is_load && hit) begin
            resp_valid = 1'b1;
            resp_rdata = get_word(data_arr[idx], word_sel);
        end

        // Stall policy:
        // - busy states stall
        // - in IDLE: stall for load miss OR store miss (because need refill for WA)
        // - store hit does NOT stall (SB handles it)
        stall = (state != S_IDLE);
        if (state == S_IDLE && req_valid && !same_req_as_last_done) begin
            if (req_is_load  && !hit) stall = 1'b1;
            if (req_is_store && !hit) stall = 1'b1;
        end

        // Arbiter request (READ line only)
        case (state)
            S_RD_REQ: begin
                dc_req_valid     = 1'b1;
                dc_req_is_write  = 1'b0;
                dc_req_addr_line = lat_addr_line;
            end

            S_RESP_LOAD: begin
                resp_valid = 1'b1;
                resp_rdata = get_word(line_buf, lat_word_sel);
            end

            default: ;
        endcase
    end

    // ---------------- Sequential logic ----------------
    integer i;
    always_ff @(posedge clk) begin
        if (rst) begin
            state <= S_IDLE;
            valid <= '0;
            for (i = 0; i < LINES; i++) begin
                tag_arr[i]  <= '0;
                data_arr[i] <= '0;
            end

            lat_addr      <= '0;
            lat_wdata     <= '0;
            lat_be        <= '0;
            lat_is_load   <= 1'b0;
            lat_is_store  <= 1'b0;
            lat_idx       <= '0;
            lat_tag       <= '0;
            lat_word_sel  <= '0;
            line_buf      <= '0;

            last_done_valid    <= 1'b0;
            last_done_addr     <= '0;
            last_done_is_load  <= 1'b0;
            last_done_is_store <= 1'b0;
            last_done_wdata    <= '0;
            last_done_be       <= '0;

        end else begin
            // ---------------- Drain from Store Buffer (cache update only) ----------------
            if (drain_valid && drain_ready) begin
                logic [INDEX_BITS-1:0] dd_idx;
                logic [TAG_BITS-1:0]   dd_tag;
                logic [1:0]            dd_word_sel;
                logic                  dd_hit;

                dd_idx      = drain_addr[5:4];
                dd_tag      = drain_addr[31:6];
                dd_word_sel = drain_addr[3:2];

                dd_hit = valid[dd_idx] && (tag_arr[dd_idx] == dd_tag);

                if (dd_hit) begin
                    logic [31:0] oldw, neww;
                    oldw = get_word(data_arr[dd_idx], dd_word_sel);
                    neww = apply_be(oldw, drain_wdata, drain_byte_en);
                    data_arr[dd_idx] <= set_word(data_arr[dd_idx], dd_word_sel, neww);
                end
            end

            // Clear de-dup marker once core moves on
            if (!req_valid) begin
                last_done_valid <= 1'b0;
            end else if (last_done_valid) begin
                if ((req_addr != last_done_addr) ||
                    (req_is_load != last_done_is_load) ||
                    (req_is_store != last_done_is_store) ||
                    (req_wdata != last_done_wdata) ||
                    (req_byte_en != last_done_be)) begin
                    last_done_valid <= 1'b0;
                end
            end

            case (state)

                // ---------------- IDLE: accept new request ----------------
                S_IDLE: begin
                    if (req_valid && (req_is_load || req_is_store) && !same_req_as_last_done) begin
                        // latch
                        lat_addr      <= req_addr;
                        lat_wdata     <= req_wdata;
                        lat_be        <= req_byte_en;
                        lat_is_load   <= req_is_load;
                        lat_is_store  <= req_is_store;
                        lat_idx       <= idx;
                        lat_tag       <= tag;
                        lat_word_sel  <= word_sel;

                        if (req_is_load) begin
                            if (!hit) begin
                                state <= S_RD_REQ; // load miss
                            end
                            // load hit: stay idle, comb resp
                        end else begin
                            // STORE
                            if (hit) begin
                                // store hit: complete immediately (SB handles it)
                                last_done_valid    <= 1'b1;
                                last_done_addr     <= req_addr;
                                last_done_is_load  <= 1'b0;
                                last_done_is_store <= 1'b1;
                                last_done_wdata    <= req_wdata;
                                last_done_be       <= req_byte_en;

                                state <= S_IDLE;
                            end else begin
                                // store miss: write-allocate -> fetch line only
                                state <= S_RD_REQ;
                            end
                        end
                    end
                end

                // ---------------- Read request: wait for arbiter accept ----------------
                S_RD_REQ: begin
                    if (dc_req_ready) begin
                        state <= S_RD_WAIT;
                    end
                end

                // ---------------- Read wait: wait for memory response ----------------
                S_RD_WAIT: begin
                    if (dc_resp_valid) begin
                        // Fill cache with fetched line
                        tag_arr[lat_idx] <= lat_tag;
                        valid[lat_idx]   <= 1'b1;

                        if (lat_is_load) begin
                            // load miss: install and respond next cycle
                            data_arr[lat_idx] <= dc_resp_rdata_line;
                            line_buf          <= dc_resp_rdata_line;
                            state <= S_RESP_LOAD;
                        end else begin
                            // store miss: install ONLY (WA). NOT merge.
                            // Next cycle the same store will be re-seen as HIT and pushed to SB.
                            data_arr[lat_idx] <= dc_resp_rdata_line;
                            state <= S_IDLE;
                        end
                    end
                end

                // ---------------- 1-cycle response after refill ----------------
                S_RESP_LOAD: begin
                    last_done_valid    <= 1'b1;
                    last_done_addr     <= lat_addr;
                    last_done_is_load  <= 1'b1;
                    last_done_is_store <= 1'b0;
                    last_done_wdata    <= 32'h0;
                    last_done_be       <= 4'h0;

                    state <= S_IDLE;
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule

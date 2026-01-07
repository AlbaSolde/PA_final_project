`default_nettype none

module mem #(
    parameter int XLEN  = 32,
    parameter int WORDS = 4096,          // número de palabras de 32-bit
    parameter int LAT   = 10             // 5 ida + 5 vuelta = 10
) (
    input  logic         clk,
    input  logic         rst,

    // Request from arbiter
    input  logic         mem_req_valid,        // request from arbiter
    input  logic         mem_req_is_write,     // 0=read line, 1=write line
    input  logic [31:0]  mem_req_addr_line,    // dirección alineada a 16 bytes
    input  logic [127:0] mem_req_wdata_line,   // datos a escribir (si write)
    output logic         mem_req_ready,        // puede aceptar una request

    // Response to arbiter
    output logic         mem_resp_valid,       // response to arbiter: datos listos
    output logic [127:0] mem_resp_rdata_line  // datos leídos (en write se ignora)
);

    // Backing store as 32-bit words
    logic [31:0] mem_array [0:WORDS-1];

    // Internal FSM
    typedef enum logic [1:0] { S_IDLE, S_WAIT} state_t;
    state_t state;

    // Latched request while waiting
    logic        lat_is_write;
    logic [31:0] lat_addr_line;
    logic [127:0] lat_wdata_line;

    // countdown 
    logic [$clog2(LAT+1)-1:0] cnt; // Countdown counter for 10 cycles latency

    // compute base word index (addr_line is byte address aligned to 16B)
    // base_word_idx = addr_line / 4
    logic [31:0] base_word_idx;
    assign base_word_idx = lat_addr_line[31:2];

    // ready when idle
    always_comb begin
        mem_req_ready  = (state == S_IDLE);
    end

    // Read data line combinationally from latched address
    always_comb begin
        mem_resp_rdata_line = '0;

        // Safety: avoid out-of-bounds in simulation (optional)
        // Assume requests are within range.
        mem_resp_rdata_line[31:0]    = mem_array[base_word_idx + 0];
        mem_resp_rdata_line[63:32]   = mem_array[base_word_idx + 1];
        mem_resp_rdata_line[95:64]   = mem_array[base_word_idx + 2];
        mem_resp_rdata_line[127:96]  = mem_array[base_word_idx + 3];
    end

    integer i;
    always_ff @(posedge clk) begin
        if (rst) begin
            state <= S_IDLE;
            cnt   <= '0;

            lat_is_write  <= 1'b0;
            lat_addr_line <= 32'b0;
            lat_wdata_line<= 128'b0;
            mem_resp_valid <= 1'b0;

            // NO inicializamos mem_array aquí: el testbench ya lo carga
        end else begin
            mem_resp_valid <= 1'b0;
            case (state)

                S_IDLE: begin
                    if (mem_req_valid) begin
                        // Latch request
                        lat_is_write   <= mem_req_is_write;
                        lat_addr_line  <= mem_req_addr_line;
                        lat_wdata_line <= mem_req_wdata_line;

                        // Start latency countdown
                        cnt   <= LAT[$clog2(LAT+1)-1:0];
                        state <= S_WAIT;

                        // Apply write immediately to backing store (common modelling)
                        // Alternatively, you could apply at end; for this project it's OK.
                        if (mem_req_is_write) begin
                            mem_array[mem_req_addr_line[31:2] + 0] <= mem_req_wdata_line[31:0];
                            mem_array[mem_req_addr_line[31:2] + 1] <= mem_req_wdata_line[63:32];
                            mem_array[mem_req_addr_line[31:2] + 2] <= mem_req_wdata_line[95:64];
                            mem_array[mem_req_addr_line[31:2] + 3] <= mem_req_wdata_line[127:96];
                        end
                    end
                end

                S_WAIT: begin
                    if (cnt > 1) begin
                        cnt <= cnt - 1;
                    end else begin
                        // latency finished -> one cycle response
                        mem_resp_valid <= 1'b1;
                        state <= S_IDLE;
                        cnt <= '0;
                    end
                end

                default: state <= S_IDLE;

            endcase
        end
    end

endmodule

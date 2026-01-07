`default_nettype none

module icache #(
    parameter int XLEN      = 32,   // address length
    parameter int LINES     = 4,    // 4 cache lines
    parameter int LINE_BITS = 128   // 128 bits per line (16 bytes)
) (
    input  logic             clk,
    input  logic             rst,

    // === CPU side (FETCH) - top ===
    input  logic [XLEN-1:0]  addr,   // PC
    output logic [31:0]      instr,  // fetched instruction
    output logic             stall,  // waitInst

    // === To arbiter ===
    output logic             ic_req_valid,        // request to arbiter
    output logic             ic_req_is_write,     // always 0 for icache
    output logic [31:0]      ic_req_addr_line,    // 16B aligned
    output logic [127:0]     ic_req_wdata_line,   // unused --> no escribimos en memoria instrucciones (ya estan pre-cargadas)
    input  logic             ic_req_ready,        // arbiter can accept a request

    // === From arbiter ===
    input  logic             ic_resp_valid,     // response from arbiter
    input  logic [127:0]     ic_resp_rdata_line // data read from memory
);

    // Address breakdown for 16B (128 bits) line:
    // offset [3:0], index [5:4] (2 bits -> 4 lines), tag [31:6]
    localparam int INDEX_BITS = 2;      // 2 bits
    localparam int TAG_BITS   = XLEN - 6; // 26 bits

    logic [INDEX_BITS-1:0] idx;
    logic [TAG_BITS-1:0]   tag;
    logic [1:0]            word_sel; // 4 instr per line (només necessitem 2 bits)

    assign idx      = addr[5:4];    // línia de la cache
    assign tag      = addr[31:6];   // etiqueta de l'adreça que volem llegir (identificació de la línia)
    assign word_sel = addr[3:2];    // offset (ens sobren els 2 bits menys significatius)

    // Cache arrays
    logic [LINES-1:0]            valid;          // bit de validesa per línia                 
    logic [TAG_BITS-1:0]         tag_arr   [0:LINES-1]; // array de tags: tag per línia
    logic [LINE_BITS-1:0]        data_arr  [0:LINES-1]; // array de lineas: 128 bits per línia

    // Hit logic (combinational)
    logic hit;
    logic [LINE_BITS-1:0] line_data;    // 128 bits - full line

    assign hit       = valid[idx] && (tag_arr[idx] == tag); // hit si la linea existeix i la tag demanada coincideix amb la de la cache
    assign line_data = data_arr[idx];   // obtenim la línia de dades corresponent a l'índex 

    // Seleccionem la instrucció dins de la línia de 128 bits
    always @(*) begin
        case (word_sel) 
            2'd0: instr = line_data[31:0];
            2'd1: instr = line_data[63:32];
            2'd2: instr = line_data[95:64];
            2'd3: instr = line_data[127:96];
            default: instr = 32'h00000013; // NOP (ADDI x0,x0,0)
        endcase
    end

    // FSM S_IDLE es l'estat normal on es troba la cache, S_REQ demanem la línia a memòria i S_WAIT esperem la resposta
    typedef enum logic [1:0] { S_IDLE, S_REQ, S_WAIT } state_t;
    state_t state;

    // Latch miss address parts while stalling
    logic [INDEX_BITS-1:0] miss_idx;
    logic [TAG_BITS-1:0]   miss_tag;

    // Outputs defaults
    always @(*) begin
        stall            = 1'b0;                    // per defecte no hi ha stall --> hi ha hit

        ic_req_valid     = 1'b0;                    // per defecte no demanem res a memòria/arbiter
        ic_req_is_write  = 1'b0;                    // icache mai escriu
        ic_req_addr_line = {addr[31:4], 4'b0000};   // 16B aligned (tag + index + offset=0000)
        ic_req_wdata_line= '0;                      // icache no escriu, dades a 0

        // FSM behavior
        case (state)
            S_IDLE: begin
                if (!hit) begin         // Si hi ha miss --> stall  
                    stall = 1'b1;
                end
            end

            S_REQ: begin
                stall        = 1'b1;               // estem en miss, fem request i fem stall
                ic_req_valid = 1'b1;                // demanem la línia a memòria
                ic_req_addr_line = { {miss_tag}, {miss_idx}, 4'b0000 }; // tag + index + offset=0000
            end

            S_WAIT: begin               // estem esperant la resposta de memòria, seguim fent stall
                stall = 1'b1;
            end

            default: begin              // per defecte sempre fem stall
                stall = 1'b1;
            end
        endcase
    end

    // State transitions + fill
    integer i;
    always_ff @(posedge clk) begin
        if (rst) begin
            state <= S_IDLE;    // estat inicial es S_IDLE per tant que no hi ha miss
            valid <= '0;        // invalidem totes les línies de la cache
            for (i = 0; i < LINES; i++) begin  // netegem tags i dades: tot a 0 
                tag_arr[i]  <= '0;
                data_arr[i] <= '0;
            end
            // netegem miss index i tag
            miss_idx <= '0;     
            miss_tag <= '0;
        end else begin
            case (state)
                S_IDLE: begin
                    if (!hit) begin
                        // capture miss address parts
                        miss_idx <= idx;
                        miss_tag <= tag;
                        state    <= S_REQ;
                    end
                end

                S_REQ: begin
                    // wait until arbiter accepts request
                    if (ic_req_valid && ic_req_ready) begin // Esta en S_REQ fins que arbaiter accepta la request
                        state <= S_WAIT;                    // Quan accepta, passem a S_WAIT per esperar la resposta
                    end
                end

                S_WAIT: begin
                    if (ic_resp_valid) begin
                        // fill line -> carreguem la línia rebuda a la cache (1 cicle?)
                        data_arr[miss_idx] <= ic_resp_rdata_line;
                        tag_arr[miss_idx]  <= miss_tag;
                        valid[miss_idx]    <= 1'b1;
                        state              <= S_IDLE;
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule

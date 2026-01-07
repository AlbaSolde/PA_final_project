`default_nettype none

module arbiter (
    input  logic clk,
    input  logic rst,

    // iCache
    // INPUTS: ens han demanat request, si es read o write, adreça i dades (pel write)
    input  logic         ic_req_valid,          // request from iCache
    input  logic         ic_req_is_write,       // 0=read line, 1=write line
    input  logic [31:0]  ic_req_addr_line,      // address aligned to 16 bytes
    input  logic [127:0] ic_req_wdata_line,     // data to write (if write)
    // OUTPUTS: avisem que hem acceptat la request, i quan hi ha resposta i les dades llegides
    output logic         ic_req_ready,          // can accept a request
    output logic         ic_resp_valid,         // response to iCache
    output logic [127:0] ic_resp_rdata_line,    // data read (ignored on write)

    // dCache -- similar to iCache
    input  logic         dc_req_valid,
    input  logic         dc_req_is_write,
    input  logic [31:0]  dc_req_addr_line,
    input  logic [127:0] dc_req_wdata_line,
    output logic         dc_req_ready,
    output logic         dc_resp_valid,
    output logic [127:0] dc_resp_rdata_line,

    // memoria principal
    // OUTPUTS: request a memòria principal, si es read o write, adreça i dades (si es write)
    output logic         mem_req_valid,         // request to memory
    output logic         mem_req_is_write,      // 0=read line, 1=write line
    output logic [31:0]  mem_req_addr_line,     // ic_req_addr_line o dc_req_addr_line
    output logic [127:0] mem_req_wdata_line,    // ic_req_wdata_line o dc_req_wdata_line
    // INPUTS: avisem que memòria pot acceptar request, i quan hi ha resposta i les dades llegides
    input  logic         mem_req_ready,         // memory can accept a request
    input  logic         mem_resp_valid,        // memory has a response
    input  logic [127:0] mem_resp_rdata_line    // data read (ignored on write)
);

    // One request in flight at a time.
    typedef enum logic [0:0] { OWNER_IC = 1'b0, OWNER_DC = 1'b1 } owner_t;

    logic   busy;     // estem ocupats atenent una request
    owner_t owner;   // icache o dcache

    // Latch the request that got accepted (so outputs stay stable while busy)
    logic        lat_is_write;
    logic [31:0] lat_addr_line;
    logic [127:0] lat_wdata_line;

    // Default outputs
    always_comb begin
        // defaults
        ic_req_ready       = 1'b0;  // En un principi diem a iCache que no pot enviar res
        dc_req_ready       = 1'b0;

        ic_resp_valid      = 1'b0;  // No hi ha res per respondre
        dc_resp_valid      = 1'b0;
        ic_resp_rdata_line = mem_resp_rdata_line;   // Quan hi ha resposta, passem el contingut a iCache
        dc_resp_rdata_line = mem_resp_rdata_line;

        mem_req_valid      = 1'b0;              // No demanem res a memòria per defecte
        mem_req_is_write   = lat_is_write;      // per defecte, enviem el tipus blocat   
        mem_req_addr_line  = lat_addr_line;     // per defecte, enviem addreça blocat
        mem_req_wdata_line = lat_wdata_line;    // per defecte, enviem dades blocat

        // If not busy, we may accept a new request (if mem is ready)
        if (!busy && mem_req_ready) begin
            // priority: dCache over iCache (as you requested)
            if (dc_req_valid) begin
                dc_req_ready  = 1'b1; // diem a dCache que pot enviar la seva request

                mem_req_valid     = 1'b1;
                mem_req_is_write  = dc_req_is_write;
                mem_req_addr_line = dc_req_addr_line;
                mem_req_wdata_line= dc_req_wdata_line;

            end else if (ic_req_valid) begin  // Donem prioritat a iCache
                ic_req_ready  = 1'b1;

                mem_req_valid     = 1'b1;
                mem_req_is_write  = ic_req_is_write;
                mem_req_addr_line = ic_req_addr_line;
                mem_req_wdata_line= ic_req_wdata_line;
            end
        end

        // When memory responds, forward response to the owner
        if (mem_resp_valid) begin
            if (owner == OWNER_DC) begin
                dc_resp_valid = 1'b1;
            end else begin
                ic_resp_valid = 1'b1;
            end
        end
    end

    // Sequential: decide owner, latch accepted request, track busy
    always_ff @(posedge clk) begin
        if (rst) begin
            busy         <= 1'b0;       // not busy at reset
            owner        <= OWNER_IC;   // default owner icache
            lat_is_write <= 1'b0;       // clear latched request
            lat_addr_line<= 32'b0;
            lat_wdata_line<=128'b0;
        end else begin
            // If we are busy, we stay busy until memory returns a response
            if (busy) begin
                if (mem_resp_valid) begin
                    busy <= 1'b0;
                end
            end else begin
                // Not busy: accept new request if one is presented and mem is ready
                if (mem_req_ready) begin
                    if (dc_req_valid) begin
                        busy         <= 1'b1;
                        owner        <= OWNER_DC;

                        lat_is_write <= dc_req_is_write;
                        lat_addr_line<= dc_req_addr_line;
                        lat_wdata_line<=dc_req_wdata_line;

                    end else if (ic_req_valid) begin // Give priority to iCache
                        busy         <= 1'b1;
                        owner        <= OWNER_IC;

                        lat_is_write <= ic_req_is_write;
                        lat_addr_line<= ic_req_addr_line;
                        lat_wdata_line<=ic_req_wdata_line;
                    end
                end
            end
        end
    end

endmodule
// Notes:
// lat_*: para que, una vez aceptas una request, 
// la memoria vea señales estables durante los 10 ciclos de latencia.
// Si no, podría cambiar la request a mitad de camino y liarla,
// ya que (memoria tarda 10 ciclos en responder),
// y durante esos 10 ciclos la arbiter podría aceptar otra request
// de la iCache o dCache, cambiando las señales de request a memoria.
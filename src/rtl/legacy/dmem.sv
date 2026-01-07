`default_nettype none

module dmem #(parameter XLEN=32, parameter WORDS=4096) (
  input  logic             clk,
  input  logic             we,                // write enable
  input  logic [XLEN-1:0]  addr,              // byte address
  input  logic [XLEN-1:0]  wdata,             // data a escribir
  input  logic [7:0]       wbyte,             // byte a escribir 
  input  logic             byte_en,          // byte enable
  output logic [XLEN-1:0]  rdata              // data leída
);
  logic [31:0] mem [0:WORDS-1];
  wire [($bits(addr)-1)-2:0] widx = addr[XLEN-1:2];

  // Lectura por palabra (ignora addr[1:0])
  assign rdata = mem[widx];

  // Escritura síncrona
  always_ff @(posedge clk) begin
    if (we) begin
      if (byte_en) begin
        // Sustituye solo el byte seleccionado por addr[1:0]
        mem[widx][8*addr[1:0] +: 8] <= wbyte;
      end else begin
        // STW/SW: palabra completa
        mem[widx] <= wdata;
      end
    end
  end
endmodule

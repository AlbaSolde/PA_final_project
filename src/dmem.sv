`default_nettype none

module dmem #(parameter XLEN=32, parameter WORDS=4096) (
  input  logic             clk,
  input  logic             we,                // write enable (para STORE futuro)
  input  logic [XLEN-1:0]  addr,              // byte address
  input  logic [XLEN-1:0]  wdata,             // data a escribir
  output logic [XLEN-1:0]  rdata              // data leída
);
  logic [31:0] mem [0:WORDS-1];

  // Lectura por palabra (ignora addr[1:0])
  assign rdata = mem[addr[XLEN-1:2]];

  // Escritura síncrona (por si luego añades STORE)
  always_ff @(posedge clk) begin
    if (we) mem[addr[XLEN-1:2]] <= wdata;
  end
endmodule

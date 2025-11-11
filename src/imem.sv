`default_nettype none

module imem #(parameter XLEN=32, parameter WORDS=4096) (
  input  logic [XLEN-1:0] addr,   // byte address (32 bits) - input
  output logic [XLEN-1:0]     instr   // instruction (32 bits) - output
);
  logic [31:0] mem [0:WORDS-1]; // memòria d'instruccions de 4K paraules de 32 bits (4 bytes)
  assign instr = mem[addr[XLEN-1:2]]; // els bits que treiem són 00, 01, 10, 11 que es per seleccionar la paraula dins de la instrucció (que és de 4 bytes)
  // El testbench carga mem[*]
endmodule

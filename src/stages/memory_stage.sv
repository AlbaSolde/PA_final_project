`include "isa_defs.svh"
module memory_stage #(parameter XLEN=32) (
  input  logic            clk,
  input  ctrl_t           ctrl,
  input  logic [XLEN-1:0] alu_y,        // addr para write/read
  input  logic [XLEN-1:0] rs2_store,    // write data
  output logic [XLEN-1:0] mem_rdata     // read data
);

  logic [XLEN-1:0] read_data_word;  // word llegida
  logic [7:0] read_data_byte, write_data_byte; // byte de la word que volem
  logic [1:0] byte_offset;
  assign byte_offset = alu_y[1:0]; // byte offset dins de la word

  // STORE CASE
  assign write_data_byte = rs2_store[7:0]; // byte a escriure

  dmem #(.XLEN(XLEN), .WORDS(4096)) u_dmem(
    .clk(clk), 
    .we(ctrl.mem_we), 
    .addr(alu_y), 
    .wdata(rs2_store), 
    .wbyte(write_data_byte), 
    .byte_en(ctrl.byte_access),
    .rdata(read_data_word)
  );

  // LOAD CASE
  // Agafem només el byte corresponent + sign-extend
  assign read_data_byte = (read_data_word >> (byte_offset * 8)) & 8'hFF; // byte llegit
  
  // MUX entre word i byte de memòria per retornar
  assign mem_rdata = ctrl.byte_access ? {{(XLEN-8){read_data_byte[7]}}, read_data_byte} : read_data_word;

endmodule

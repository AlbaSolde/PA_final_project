`default_nettype none

module regfile #(parameter XLEN=32, parameter NREG=32) (
  input  logic             clk,
  input  logic             rst,         // reset
  input  logic             we,          // write enable
  input  logic  [4:0]      waddr,       // rd
  input  logic  [XLEN-1:0] wdata,       // data to write to rd
  input  logic  [4:0]      raddr1,      // ra
  input  logic  [4:0]      raddr2,      // rb
  output logic  [XLEN-1:0] rdata1,      // data from ra
  output logic  [XLEN-1:0] rdata2       // data from rb
);
  logic signed [XLEN-1:0] regs [0:NREG-1]; // Creem un array de 32 regs de 32 bits cadascun - no estan incialitzats, aixo es fa al testbench


// lecturas combinacionales (x0=0 fijo) con write-through - esto permite leer el valor escrito en el mismo ciclo
assign rdata1 = (raddr1 == 5'd0)                 ? '0 :
                (we && (waddr == raddr1))        ? wdata :
                                                   regs[raddr1];

assign rdata2 = (raddr2 == 5'd0)                 ? '0 :
                (we && (waddr == raddr2))        ? wdata :
                                                   regs[raddr2];


  // Escritura síncrona + reset que limpia todo
  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      for (int i = 0; i < NREG; i++) regs[i] <= '0; // Si rst=1, tots els regs a 0
    end else if (we && (waddr != 5'd0)) begin
      regs[waddr] <= wdata;  // Si habilitem escritura guardem a rd el valor wdata (si rd!=x0)
    end
  end

endmodule

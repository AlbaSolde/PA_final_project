// tb.sv - Testbench pipelined con pruebas de branches (sin bypass/forwarding)
`include "isa_defs.svh"
`default_nettype none
`timescale 1ns/1ps

module tb;
  // --- Reloj y reset ---
  logic clk = 0, rst = 1;
  always #5 clk = ~clk;   // 100MHz (periodo 10ns)

  // --- DUT ---
  top dut(.clk(clk), .rst(rst));

  `include "encoders.svh" // Para escribir instrucciones

  // Alias de registros (5 bits)
  localparam logic [4:0]
    x0  = 5'd0,  x1  = 5'd1,  x2  = 5'd2,  x3  = 5'd3,
    x4  = 5'd4,  x5  = 5'd5,  x6  = 5'd6,  x7  = 5'd7;
 
  // Direcciones de IMEM
  localparam int I0=0,I1=1,I2=2,I3=3,I4=4,I5=5,I6=6,I7=7,I8=8,I9=9,I10=10,I11=11,I12=12;


  // Constantes del programa
  localparam int MEM_ADDR = 'h20;  // MEM_ADDR = 0x20 que en decimal es 32
  localparam int VAL      = 25;

  integer i;

  // --- Reset ---
  initial begin
    rst = 1;
    #20 rst = 0; // 20ns de reset
  end

  // --- Init IMEM  ---
  initial begin
    // Limpieza IMEM…
    for (i = 0; i < 64; i++) dut.u_fetch.u_imem.mem[i] = '0;

  // I0: condición verdadera
    dut.u_fetch.u_imem.mem[I0] = ENC_I(OP_ADDI, x1, x0, 1);  // x1 = 1

  // I1: 1er branch tomado → salta a I4
    dut.u_fetch.u_imem.mem[I1] = ENC_B(OP_BEQ,  x1, x1, 2);

  // I2–I3: deben FLUSHEARSE
    dut.u_fetch.u_imem.mem[I2] = ENC_I(OP_ADDI, x7, x7, 99); // Esta no se debe ejecutar
    dut.u_fetch.u_imem.mem[I3] = ENC_B(OP_BEQ,  x1, x1, 3);

  // I5–I6: también FLUSH
    dut.u_fetch.u_imem.mem[I4] = ENC_I(OP_ADDI, x7, x7, 99); // Esta no se debe ejecutar
    dut.u_fetch.u_imem.mem[I5] = ENC_I(OP_ADDI, x7, x7, 99); // Esta no se debe ejecutar

  // I7: primera instrucción “real” que debe ejecutarse
    dut.u_fetch.u_imem.mem[I6] = ENC_I(OP_ADDI, x3, x0, 25); // x3 = 25


  end

  // --- Init de DMEM ---
  initial begin
    @(negedge rst);
    // mem[0x20] = 0 al inicio
    dut.u_memory.u_dmem.mem[MEM_ADDR >> 2] = 32'd0;
  end

  // --- VCD ---
  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
  end

  // --- Auto-check al final ---
  initial begin
    #1200; // un poco más de margen

    $display("Regs: x0=%0d x1=%0d x2=%0d x3=%0d x4=%0d x5=%0d x6=%0d x7=%0d | mem[0x%0h]=%0d",
              dut.u_decode.u_rf.regs[x0],
              dut.u_decode.u_rf.regs[x1], dut.u_decode.u_rf.regs[x2],
              dut.u_decode.u_rf.regs[x3], dut.u_decode.u_rf.regs[x4],
              dut.u_decode.u_rf.regs[x5], dut.u_decode.u_rf.regs[x6],
              dut.u_decode.u_rf.regs[x7], MEM_ADDR,
              dut.u_memory.u_dmem.mem[MEM_ADDR >> 2]);
    $finish;
  end
endmodule

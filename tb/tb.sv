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

  // Registres
  localparam logic [4:0]
  x0=5'd0, x1=5'd1, x2=5'd2, x3=5'd3, x4=5'd4, x5=5'd5, x6=5'd6, x7=5'd7, x8=5'd8, x9=5'd9, x10=5'd10, x11=5'd11, x12=5'd12;

  // Direcciones de IMEM
  localparam int I0=0,I1=1,I2=2,I3=3,I4=4,I5=5,I6=6, I7=7,I8=8,I9=9,I10=10,I11=11,I12=12,I13=13,I14=14,I15=15,I16=16,I17=17, I18=18, I19=19, I20=20, I21=21, I22=22, I23=23;


  // Constantes del programa
  localparam int BASE0 = 'h20;  // 0x20
  localparam int BASE1 = 'h24;  // 0x24
  localparam int BASE2 = 'h28;  // 0x28
  localparam int BASE3 = 'h2C;  // 0x2C

  // --- Reset ---
  initial begin
    rst = 1;
    #20 rst = 0; // 20ns de reset
  end

  // --- Init IMEM  ---
  initial begin
    // Totes les instruccions a 0
    for (integer i = 0; i < 64; i++) dut.u_fetch.u_imem.mem[i] = '0;

    //dut.u_fetch.u_imem.mem[I0]  = ENC_I(OP_ADDI, x1,  BASE0, x0); // x1  = 0x20
    //dut.u_fetch.u_imem.mem[I1]  = ENC_I(OP_ADDI, x8,  BASE1, x0); // x8  = 0x24
    //dut.u_fetch.u_imem.mem[I2]  = ENC_I(OP_ADDI, x9,  BASE2, x0); // x9  = 0x28
    //dut.u_fetch.u_imem.mem[I3]  = ENC_I(OP_ADDI, x10, BASE3, x0); // x10 = 0x2C

    dut.u_fetch.u_imem.mem[I0] = ENC_I(OP_ADDI, x2, -1, x2); // x2 = -1
    dut.u_fetch.u_imem.mem[I1] = ENC_I(OP_ADDI, x1, 2, x1);  // x1 = 2
    dut.u_fetch.u_imem.mem[I2] = ENC_R(OP_MUL, x3, x1, x2);  // x3 = -2
    dut.u_fetch.u_imem.mem[I3] = ENC_I(OP_ADDI, x3, 4, x3); // x3 = 2
    dut.u_fetch.u_imem.mem[I4] = ENC_J(OP_JUMP, x1, 1000);
    dut.u_fetch.u_imem.mem[I5] = ENC_I(OP_ADDI, x1, 1, x1); // x1 = 3 - no se debe tomar
    dut.u_fetch.u_imem.mem[1002] = ENC_I(OP_ADDI, x1, 10, x1); // x1 = 12
    dut.u_fetch.u_imem.mem[1003] = ENC_I(OP_ADDI, x1, 10, x1); // x1 = 22
    
      


  end

  // --- Init de DMEM ---
  initial begin
    @(negedge rst);
    // mem[0x20] = 0 al inicio
    dut.u_memory.u_dmem.mem[BASE0 >> 2] = 32'h00000000; // 0x20
    dut.u_memory.u_dmem.mem[BASE1 >> 2] = 32'h00000000; // 0x24
    dut.u_memory.u_dmem.mem[BASE2 >> 2] = 32'h00000000; // 0x28
    dut.u_memory.u_dmem.mem[BASE3 >> 2] = 32'h00000000; // 0x2C
  end

  // --- VCD ---
  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
  end

  // --- Auto-check al final ---
  initial begin
    #1200; // un poco más de margen
    $display("Regs: x0=%0d x1=%0d x2=%0d x3=%0d x4=%0d x5=%0d, x6=%0d, x7=%0d, x8=%0d, x9=%0d, x10=%0d, x11=%0d, x12=%0d",
              dut.u_decode.u_rf.regs[x0],
              dut.u_decode.u_rf.regs[x1], dut.u_decode.u_rf.regs[x2],
              dut.u_decode.u_rf.regs[x3], dut.u_decode.u_rf.regs[x4],
              dut.u_decode.u_rf.regs[x5], dut.u_decode.u_rf.regs[x6],
              dut.u_decode.u_rf.regs[x7], dut.u_decode.u_rf.regs[x8],
              dut.u_decode.u_rf.regs[x9], dut.u_decode.u_rf.regs[x10],
              dut.u_decode.u_rf.regs[x11], dut.u_decode.u_rf.regs[12]);
    
    $display("----- DMEM words -----");
    $display("mem[0x%0h]=%d", BASE0, dut.u_memory.u_dmem.mem[BASE0 >> 2]);
    $display("mem[0x%0h]=%h", BASE1, dut.u_memory.u_dmem.mem[BASE1 >> 2]);
    $display("mem[0x%0h]=%h",  BASE2, dut.u_memory.u_dmem.mem[BASE2 >> 2]);
    $display("mem[0x%0h]=%h", BASE3, dut.u_memory.u_dmem.mem[BASE3 >> 2]);
    $finish;
  end
endmodule

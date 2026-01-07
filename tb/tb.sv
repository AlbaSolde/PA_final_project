`include "isa_defs.svh"
`default_nettype none
`timescale 1ns/1ps

module tb;

  // --- Clock / reset ---
  logic clk = 0, rst = 1;
  always #5 clk = ~clk;

  // --- DUT ---
  top dut(.clk(clk), .rst(rst));

  `include "encoders.svh"

  // Regs
  localparam logic [4:0]
    x0=5'd0,  x1=5'd1,  x2=5'd2,  x3=5'd3,  x4=5'd4,  x5=5'd5,  x6=5'd6,  x7=5'd7,
    x8=5'd8,  x9=5'd9,  x10=5'd10, x11=5'd11, x12=5'd12, x13=5'd13, x14=5'd14, x15=5'd15;

  // Data base (far from program)
  localparam int BASE0 = 32'h200;

  // Word indices (PC/4)
  localparam int I0=0,  I1=1,  I2=2,  I3=3,  I4=4,  I5=5,  I6=6,  I7=7,  I8=8,  I9=9;
  localparam int I10=10,I11=11,I12=12,I13=13,I14=14,I15=15,I16=16,I17=17,I18=18,I19=19;
  localparam int I20=20,I21=21,I22=22,I23=23,I24=24,I25=25,I26=26,I27=27,I28=28,I29=29;
  localparam int I30=30,I31=31,I32=32,I33=33,I34=34,I35=35,I36=36,I37=37,I38=38,I39=39;

  // ---------- TB locals ----------
  integer cyc = 0;
  integer stall_load_cnt = 0;

  // NOP seguro (ADDI x0,x0,0)
  function automatic logic [31:0] ENC_NOP();
    ENC_NOP = ENC_I(OP_ADDI, x0, 16'd0, x0);
  endfunction

  // --- Reset ---
  initial begin
    rst = 1;
    #20 rst = 0;
  end

  // --- Init MAIN MEM (instructions + data) ---
  initial begin
    // Clear a chunk of memory
    for (integer i = 0; i < 2048; i++) dut.u_mem.mem_array[i] = 32'h00000000;

    // Init data words
    dut.u_mem.mem_array[BASE0 >> 2]       = 32'h00000000;
    dut.u_mem.mem_array[(BASE0+4) >> 2]   = 32'h00000000;
    dut.u_mem.mem_array[(BASE0+8) >> 2]   = 32'h00000000;
    dut.u_mem.mem_array[(BASE0+12) >> 2]  = 32'h00000000;

    // -------------------------------
    // PROGRAM
    // -------------------------------

    // Base + constants
    dut.u_mem.mem_array[I0] = ENC_I(OP_ADDI, x1, BASE0[15:0], x0); // x1 = BASE0
    dut.u_mem.mem_array[I1] = ENC_I(OP_ADDI, x2, 16'd5, x0);       // x2 = 5
    dut.u_mem.mem_array[I2] = ENC_I(OP_ADDI, x3, 16'd7, x0);       // x3 = 7

    // --- ALU BYPASS TESTS ---
    // x4 = x2 + x3 = 12  (no bypass needed)
    dut.u_mem.mem_array[I3] = ENC_R(OP_ADD, x4, x2, x3);

    // x5 = x4 + x2 = 12+5 = 17 (needs EX/MEM->EX on rs1)
    dut.u_mem.mem_array[I4] = ENC_R(OP_ADD, x5, x4, x2);

    // x6 = x2 + x5 = 5+17 = 22 (needs EX/MEM->EX on rs2)
    dut.u_mem.mem_array[I5] = ENC_R(OP_ADD, x6, x2, x5);

    // Force WB-distance: NOP then use x4 again
    // After NOP, x4 should be available from WB path (MEM/WB->EX)
    dut.u_mem.mem_array[I6] = ENC_NOP();
    dut.u_mem.mem_array[I7] = ENC_R(OP_ADD, x7, x4, x3); // x7 = 12+7 = 19

    // --- STORE-DATA FORWARDING (rs2_store) ---
    // Store x7 immediately: must store 19 (even if x7 just computed)
    dut.u_mem.mem_array[I8] = ENC_S(OP_SW, x7, 16'h0000, x1); // mem[0x200] = 19 (via SB)

    // --- LOAD-USE HAZARD ---
    // LW x8,0(x1) ; ADD x9,x8,x2 -> must stall_load exactly 1
    dut.u_mem.mem_array[I9]  = ENC_I(OP_LW,  x8, 16'h0000, x1); // x8 = 19
    dut.u_mem.mem_array[I10] = ENC_R(OP_ADD, x9, x8, x2);       // x9 = 19+5 = 24 (after 1 stall)

    // --- SB->LW FORWARDING (fill SB with hits, then load) ---
    // Bring line to cache to ensure following stores are hits
    // (optional but reduces ambiguity)
    dut.u_mem.mem_array[I11] = ENC_I(OP_LW, x10, 16'h0000, x1);  // prefetch line, x10 becomes 19

    // Prepare a known 12 in x11
    dut.u_mem.mem_array[I12] = ENC_I(OP_ADDI, x11, 16'd12, x0);  // x11 = 12

    // 4 stores to same line different words -> fill SB (SB_SIZE=4)
    dut.u_mem.mem_array[I13] = ENC_S(OP_SW, x2,  16'h0000, x1); // [0x200]=5
    dut.u_mem.mem_array[I14] = ENC_S(OP_SW, x3,  16'h0004, x1); // [0x204]=7
    dut.u_mem.mem_array[I15] = ENC_S(OP_SW, x11, 16'h0008, x1); // [0x208]=12
    dut.u_mem.mem_array[I16] = ENC_S(OP_SW, x11, 16'h000C, x1); // [0x20C]=12

    // Now load immediately: must read 12 from SB even if not drained
    dut.u_mem.mem_array[I17] = ENC_I(OP_LW, x5, 16'h0008, x1);   // x5 = 12 (SB->LW)

    // --- BYTE STORE/LOAD from SB (sign-extend) ---
    // x12 = 0xAA (bit7=1)
    dut.u_mem.mem_array[I18] = ENC_I(OP_ADDI, x12, 16'h00AA, x0); // x12 = 0xAA

    // STB x12,1(x1)  -> write byte at 0x201 to SB
    dut.u_mem.mem_array[I19] = ENC_S(OP_STB, x12, 16'h0001, x1);

    // LDB x13,1(x1) -> must read 0xFFFFFFAA from SB (sign-extend)
    dut.u_mem.mem_array[I20] = ENC_I(OP_LDB, x13, 16'h0001, x1);

    // Pad rest with NOPs so we don't execute garbage
    for (integer j = I21; j <= I39; j++) begin
      dut.u_mem.mem_array[j] = ENC_NOP();
    end
  end

  // --- VCD ---
  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
  end

  // --- Monitor stall_load ---
  always @(posedge clk) begin
    if (!rst) begin
      cyc++;

      if (dut.stall_load) begin
        stall_load_cnt++;
        $display("[%0t] CYC=%0d stall_load=1", $time, cyc);
      end

      if (cyc > 600) begin
        $display("TIMEOUT");
        $finish;
      end
    end
  end

  // --- End / checks ---
  initial begin
    #3000;

    $display("\n=== REG CHECKS ===");
    $display("x4=%0d (exp 12)",  dut.u_decode.u_rf.regs[x4]);
    $display("x5=%0d (exp 12)   <-- SB->LW test overwrote x5", dut.u_decode.u_rf.regs[x5]);
    $display("x6=%0d (exp 22)",  dut.u_decode.u_rf.regs[x6]);
    $display("x7=%0d (exp 19)",  dut.u_decode.u_rf.regs[x7]);
    $display("x8=%0d (exp 19)",  dut.u_decode.u_rf.regs[x8]);
    $display("x9=%0d (exp 24)",  dut.u_decode.u_rf.regs[x9]);
    $display("x10=%0d (exp 19)", dut.u_decode.u_rf.regs[x10]);
    $display("x11=%0d (exp 12)", dut.u_decode.u_rf.regs[x11]);
    $display("x12=%0h (exp 000000AA)", dut.u_decode.u_rf.regs[x12]);
    $display("x13=%0h (exp FFFFFFAA)", dut.u_decode.u_rf.regs[x13]);

    $display("stall_load_cnt=%0d (exp 1)", stall_load_cnt);

    $finish;
  end

endmodule

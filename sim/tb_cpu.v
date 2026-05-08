// ============================================================================
//  LoongArch CPU Testbench
//  Verifies all 24 instructions across 7 test groups
//  Reports PASS/FAIL for each instruction with actual vs expected values
// ============================================================================
`timescale 1ns / 1ps
`include "defines.vh"

module tb_cpu;

    // ---- Clock and Reset ----
    reg clk;
    reg rst_n;
    wire [31:0] debug_pc;
    wire [31:0] debug_instr;
    wire        debug_stall;

    // ---- Instantiate SoC ----
    soc_top u_soc (
        .clk        (clk),
        .rst_n      (rst_n),
        .debug_pc   (debug_pc),
        .debug_instr(debug_instr),
        .debug_stall(debug_stall)
    );

    // ---- Clock generation: 10ns period ----
    initial clk = 0;
    always #5 clk = ~clk;

    // ---- Access internal register file ----
    wire [31:0] r1  = u_soc.u_cpu.u_regfile.regs[1];
    wire [31:0] r2  = u_soc.u_cpu.u_regfile.regs[2];
    wire [31:0] r3  = u_soc.u_cpu.u_regfile.regs[3];
    wire [31:0] r4  = u_soc.u_cpu.u_regfile.regs[4];
    wire [31:0] r5  = u_soc.u_cpu.u_regfile.regs[5];
    wire [31:0] r6  = u_soc.u_cpu.u_regfile.regs[6];
    wire [31:0] r7  = u_soc.u_cpu.u_regfile.regs[7];
    wire [31:0] r8  = u_soc.u_cpu.u_regfile.regs[8];
    wire [31:0] r9  = u_soc.u_cpu.u_regfile.regs[9];
    wire [31:0] r10 = u_soc.u_cpu.u_regfile.regs[10];
    wire [31:0] r11 = u_soc.u_cpu.u_regfile.regs[11];
    wire [31:0] r12 = u_soc.u_cpu.u_regfile.regs[12];
    wire [31:0] r13 = u_soc.u_cpu.u_regfile.regs[13];
    wire [31:0] r14 = u_soc.u_cpu.u_regfile.regs[14];
    wire [31:0] r15 = u_soc.u_cpu.u_regfile.regs[15];
    wire [31:0] r16 = u_soc.u_cpu.u_regfile.regs[16];
    wire [31:0] r17 = u_soc.u_cpu.u_regfile.regs[17];
    wire [31:0] r18 = u_soc.u_cpu.u_regfile.regs[18];
    wire [31:0] r19 = u_soc.u_cpu.u_regfile.regs[19];
    wire [31:0] r20 = u_soc.u_cpu.u_regfile.regs[20];
    wire [31:0] r21 = u_soc.u_cpu.u_regfile.regs[21];
    wire [31:0] r22 = u_soc.u_cpu.u_regfile.regs[22];
    wire [31:0] r23 = u_soc.u_cpu.u_regfile.regs[23];
    wire [31:0] r24 = u_soc.u_cpu.u_regfile.regs[24];
    wire [31:0] r25 = u_soc.u_cpu.u_regfile.regs[25];
    wire [31:0] r26 = u_soc.u_cpu.u_regfile.regs[26];
    wire [31:0] r27 = u_soc.u_cpu.u_regfile.regs[27];
    wire [31:0] r28 = u_soc.u_cpu.u_regfile.regs[28];
    wire [31:0] r29 = u_soc.u_cpu.u_regfile.regs[29];
    wire [31:0] r30 = u_soc.u_cpu.u_regfile.regs[30];
    wire [31:0] r31 = u_soc.u_cpu.u_regfile.regs[31];

    // ---- Test counters ----
    integer pass_count;
    integer fail_count;
    integer test_num;

    task check_reg;
        input [4:0]  reg_num;
        input [31:0] expected;
        input [31:0] actual;
        begin
            test_num = test_num + 1;
            if (actual === expected) begin
                $display("  [PASS] Test %0d: r%0d = 0x%08X", test_num, reg_num, actual);
                pass_count = pass_count + 1;
            end else begin
                $display("  [FAIL] Test %0d: r%0d = 0x%08X (expected 0x%08X)", test_num, reg_num, actual, expected);
                fail_count = fail_count + 1;
            end
        end
    endtask

    task wait_cycles;
        input integer n;
        integer i;
        begin
            for (i = 0; i < n; i = i + 1)
                @(posedge clk);
        end
    endtask

    initial begin
        $dumpfile("cpu_wave.vcd");
        $dumpvars(0, tb_cpu);

        pass_count = 0;
        fail_count = 0;
        test_num   = 0;

        // ---- Reset ----
        rst_n = 0;
        wait_cycles(5);
        rst_n = 1;

        $display("");
        $display("============================================");
        $display("  LoongArch CPU Testbench");
        $display("============================================");
        $display("");

        // ============================================================
        //  Group 1: Arithmetic (6 instructions, PC 0x00~0x14)
        // ============================================================
        wait_cycles(25);
        $display("--- Group 1: Arithmetic (ADD, SUB, ADDI) ---");
        check_reg(1,  32'd100,      r1);
        check_reg(2,  32'd200,      r2);
        check_reg(3,  32'd300,      r3);
        check_reg(4,  32'd100,      r4);
        check_reg(5,  32'hFFFFFFCE, r5);
        check_reg(6,  32'd50,       r6);

        // ============================================================
        //  Group 2: Logic (9 instructions, PC 0x18~0x38)
        // ============================================================
        wait_cycles(25);
        $display("");
        $display("--- Group 2: Logic (AND, OR, XOR, NOR, ANDI, ORI, XORI) ---");
        check_reg(7,  32'h000000F0, r7);
        check_reg(8,  32'h000000FF, r8);
        check_reg(9,  32'h000000F0, r9);
        check_reg(10, 32'h000000FF, r10);
        check_reg(11, 32'h0000000F, r11);
        check_reg(12, 32'hFFFFFF00, r12);
        check_reg(13, 32'h000000F0, r13);
        check_reg(14, 32'h000000FF, r14);
        check_reg(15, 32'h0000000F, r15);

        // ============================================================
        //  Group 3: Shift (10 instructions, PC 0x3C~0x60)
        // ============================================================
        wait_cycles(30);
        $display("");
        $display("--- Group 3: Shift (SLL, SRL, SRA, SLLI, SRLI, SRAI) ---");
        check_reg(16, 32'd1,        r16);
        check_reg(17, 32'd4,        r17);
        check_reg(18, 32'd16,       r18);
        check_reg(19, 32'd8,        r19);
        check_reg(20, 32'd4,        r20);
        check_reg(21, 32'hFFFFFFF0, r21);
        check_reg(22, 32'hFFFFFFF8, r22);
        check_reg(23, 32'd8,        r23);
        check_reg(24, 32'd2,        r24);
        check_reg(25, 32'hFFFFFFF8, r25);

        // ============================================================
        //  Group 4: Compare (4 instructions, PC 0x64~0x70)
        // ============================================================
        wait_cycles(15);
        $display("");
        $display("--- Group 4: Compare (SLT, SLTU, SLTI, SLTIU) ---");
        check_reg(26, 32'd1, r26);
        check_reg(27, 32'd0, r27);
        check_reg(28, 32'd1, r28);
        check_reg(29, 32'd0, r29);

        // ============================================================
        //  Group 5: Load/Store (PC 0x74~0xDC, many NOPs for pipeline)
        // ============================================================
        wait_cycles(80);
        $display("");
        $display("--- Group 5: Load/Store (ST.W, LD.W, ST.H, LD.H, ST.B, LD.B) ---");
        check_reg(30, 32'h000000AB, r30);
        check_reg(31, 32'hFFFFFFAB, r31);  // LD.B sign-extended

        // ============================================================
        //  Group 6: Branch (PC 0xE0~0x13C)
        // ============================================================
        wait_cycles(60);
        $display("");
        $display("--- Group 6: Branch (BEQ, BNE, BLT, BGE) ---");
        check_reg(16, 32'd10,  r16);
        check_reg(17, 32'd20,  r17);
        check_reg(18, 32'd10,  r18);
        check_reg(19, 32'd0,   r19);  // should NOT be 999
        check_reg(20, 32'd42,  r20);

        // ============================================================
        //  Group 7: Jump (PC 0x140~0x184)
        // ============================================================
        wait_cycles(40);
        $display("");
        $display("--- Group 7: Jump (JIRL, B, BL) ---");
        check_reg(1,  32'h00000160, r1);   // BL saved return addr (PC+4 at 0x15C = 0x160)
        check_reg(21, 32'd0,        r21);  // should NOT be 999
        check_reg(22, 32'h000000AB, r22);

        // ============================================================
        //  Summary
        // ============================================================
        wait_cycles(5);
        $display("");
        $display("============================================");
        $display("  Results: %0d PASSED, %0d FAILED out of %0d tests",
                 pass_count, fail_count, pass_count + fail_count);
        $display("============================================");
        $display("");

        if (fail_count == 0)
            $display("*** ALL TESTS PASSED ***");
        else
            $display("*** SOME TESTS FAILED ***");

        $display("");
        $finish;
    end

    // ---- Pipeline trace ----
    always @(posedge clk) begin
        if (rst_n) begin
            $display("  [TRACE] PC=0x%08X instr=0x%08X stall=%b",
                     debug_pc, debug_instr, debug_stall);
        end
    end

endmodule

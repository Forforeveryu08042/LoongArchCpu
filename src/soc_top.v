// ============================================================================
//  LoongArch SoC Top Level
//  Connects CPU, I-Cache, D-Cache, and dual-port Memory
//  I-Cache uses instruction port, D-Cache uses data port (Harvard arch)
// ============================================================================
`include "defines.vh"

module soc_top (
    input  wire        clk,
    input  wire        rst_n,
    // Debug outputs
    output wire [31:0] debug_pc,
    output wire [31:0] debug_instr,
    output wire        debug_stall
);

    // ---- CPU <-> Cache wires ----
    wire [31:0] cpu_imem_addr;
    wire [31:0] cpu_imem_rdata;
    wire        cpu_imem_en;
    wire [31:0] cpu_dmem_addr;
    wire [31:0] cpu_dmem_wdata;
    wire [31:0] cpu_dmem_rdata;
    wire        cpu_dmem_en;
    wire        cpu_dmem_we;
    wire [3:0]  cpu_dmem_be;

    // ---- I-Cache <-> Memory wires ----
    wire [31:0] icache_mem_addr;
    wire [31:0] icache_mem_rdata;
    wire        icache_mem_en;

    // ---- D-Cache <-> Memory wires ----
    wire [31:0] dcache_mem_addr;
    wire [31:0] dcache_mem_wdata;
    wire [31:0] dcache_mem_rdata;
    wire        dcache_mem_en;
    wire        dcache_mem_we;
    wire [3:0]  dcache_mem_be;

    // Stall signals
    wire icache_stall;
    wire dcache_stall;
    wire stall_from_mem = icache_stall | dcache_stall;

    // ---- CPU Instance ----
    cpu u_cpu (
        .clk           (clk),
        .rst_n         (rst_n),
        .imem_addr     (cpu_imem_addr),
        .imem_rdata    (cpu_imem_rdata),
        .imem_en       (cpu_imem_en),
        .dmem_addr     (cpu_dmem_addr),
        .dmem_wdata    (cpu_dmem_wdata),
        .dmem_rdata    (cpu_dmem_rdata),
        .dmem_en       (cpu_dmem_en),
        .dmem_we       (cpu_dmem_we),
        .dmem_be       (cpu_dmem_be),
        .stall_from_mem(stall_from_mem),
        .debug_pc      (debug_pc),
        .debug_instr   (debug_instr),
        .debug_stall   (debug_stall)
    );

    // ---- Instruction Cache ----
    icache u_icache (
        .clk      (clk),
        .rst_n    (rst_n),
        .cpu_addr (cpu_imem_addr),
        .cpu_rdata(cpu_imem_rdata),
        .cpu_en   (cpu_imem_en),
        .cpu_stall(icache_stall),
        .mem_addr (icache_mem_addr),
        .mem_rdata(icache_mem_rdata),
        .mem_en   (icache_mem_en),
        .mem_we   ()  // unused - I-Cache never writes
    );

    // ---- Data Cache ----
    dcache u_dcache (
        .clk      (clk),
        .rst_n    (rst_n),
        .cpu_addr (cpu_dmem_addr),
        .cpu_wdata(cpu_dmem_wdata),
        .cpu_rdata(cpu_dmem_rdata),
        .cpu_en   (cpu_dmem_en),
        .cpu_we   (cpu_dmem_we),
        .cpu_be   (cpu_dmem_be),
        .cpu_stall(dcache_stall),
        .mem_addr (dcache_mem_addr),
        .mem_wdata(dcache_mem_wdata),
        .mem_rdata(dcache_mem_rdata),
        .mem_en   (dcache_mem_en),
        .mem_we   (dcache_mem_we),
        .mem_be   (dcache_mem_be)
    );

    // ---- Unified Dual-Port Memory (4KB) ----
    memory u_memory (
        .clk    (clk),
        // Instruction port (connected to I-Cache)
        .i_addr (icache_mem_addr),
        .i_rdata(icache_mem_rdata),
        .i_en   (icache_mem_en),
        // Data port (connected to D-Cache)
        .d_addr (dcache_mem_addr),
        .d_wdata(dcache_mem_wdata),
        .d_rdata(dcache_mem_rdata),
        .d_en   (dcache_mem_en),
        .d_we   (dcache_mem_we),
        .d_be   (dcache_mem_be)
    );

endmodule

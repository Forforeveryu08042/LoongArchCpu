// ============================================================================
//  Forwarding Unit
//  Resolves data hazards by forwarding results from EX/MEM/WB stages
//  to the ALU inputs and branch comparison inputs
// ============================================================================
`include "defines.vh"

module forwarding (
    // Source registers in EX stage
    input  wire [`REG_ADDR_W-1:0] ex_rs1,
    input  wire [`REG_ADDR_W-1:0] ex_rs2,

    // MEM stage destination
    input  wire [`REG_ADDR_W-1:0] mem_rd,
    input  wire                    mem_reg_write,
    input  wire [`WORD_WIDTH-1:0] mem_alu_result,

    // WB stage destination
    input  wire [`REG_ADDR_W-1:0] wb_rd,
    input  wire                    wb_reg_write,
    input  wire [`WORD_WIDTH-1:0] wb_result,

    // Forwarding selects for ALU inputs
    output reg  [1:0]             fwd_a,   // forwarding for ALU input A
    output reg  [1:0]             fwd_b    // forwarding for ALU input B
);

    // Forwarding for operand A (rs1)
    always @(*) begin
        if (mem_reg_write && (mem_rd != {`REG_ADDR_W{1'b0}}) && (mem_rd == ex_rs1))
            fwd_a = `FWD_EX;  // Forward from MEM (most recent)
        else if (wb_reg_write && (wb_rd != {`REG_ADDR_W{1'b0}}) && (wb_rd == ex_rs1))
            fwd_a = `FWD_MEM; // Forward from WB
        else
            fwd_a = `FWD_NONE;
    end

    // Forwarding for operand B (rs2)
    always @(*) begin
        if (mem_reg_write && (mem_rd != {`REG_ADDR_W{1'b0}}) && (mem_rd == ex_rs2))
            fwd_b = `FWD_EX;
        else if (wb_reg_write && (wb_rd != {`REG_ADDR_W{1'b0}}) && (wb_rd == ex_rs2))
            fwd_b = `FWD_MEM;
        else
            fwd_b = `FWD_NONE;
    end

endmodule

// ============================================================================
//  LoongArch ALU
//  Supports: ADD, SUB, AND, OR, XOR, NOR, SLL, SRL, SRA, SLT, SLTU
// ============================================================================
`include "defines.vh"

module alu (
    input  wire [`WORD_WIDTH-1:0] a,
    input  wire [`WORD_WIDTH-1:0] b,
    input  wire [`ALU_OP_W-1:0]  alu_op,
    output reg  [`WORD_WIDTH-1:0] result
);

    always @(*) begin
        case (alu_op)
            `ALU_ADD:    result = a + b;
            `ALU_SUB:    result = a - b;
            `ALU_AND:    result = a & b;
            `ALU_OR:     result = a | b;
            `ALU_XOR:    result = a ^ b;
            `ALU_NOR:    result = ~(a | b);
            `ALU_SLL:    result = a << b[4:0];
            `ALU_SRL:    result = a >> b[4:0];
            `ALU_SRA:    result = $signed(a) >>> b[4:0];
            `ALU_SLT:    result = {31'b0, $signed(a) < $signed(b)};
            `ALU_SLTU:   result = {31'b0, a < b};
            `ALU_PASS_B: result = b;
            default:     result = {`WORD_WIDTH{1'b0}};
        endcase
    end

endmodule

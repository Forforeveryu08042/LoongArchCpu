// ============================================================================
//  LoongArch Instruction Decoder (FIXED - all encoding collisions resolved)
//
//  LoongArch opcode encoding:
//    R-type / SLLI/SRLI/SRAI: bits[31:22] = 000000xxxx (10-bit)
//    I-type ALU (ADDI, etc):  bits[31:22] = 0000001xxx or 00000001xx
//    Load:                    bits[31:22] = 001010xxxx
//    Store:                   bits[31:22] = 10100110xx or 10100101xx
//    Branch:                  bits[31:26] = 01011x, 0110xx
//    JIRL:                    bits[31:26] = 010011
//    B/BL:                    bits[31:26] = 00010x
//
//  Strategy: Use if-else on opcode_10/opcode_6 with priority ordering.
// ============================================================================
`include "defines.vh"

module decode (
    input  wire [`WORD_WIDTH-1:0]    instr,
    output reg  [`ALU_OP_W-1:0]      alu_op,
    output reg                        alu_src_imm,
    output reg  [`REG_ADDR_W-1:0]    rs1,
    output reg  [`REG_ADDR_W-1:0]    rs2,
    output reg  [`REG_ADDR_W-1:0]    rd,
    output reg                        reg_write,
    output reg  [`WORD_WIDTH-1:0]    imm_ext,
    output reg  [`BRANCH_TYPE_W-1:0] branch_type,
    output reg  [`MEM_OP_W-1:0]      mem_op,
    output reg                        mem_write,
    output reg  [`WB_SEL_W-1:0]      wb_sel
);

    // ---- Instruction field extraction ----
    wire [9:0]  opcode_10 = instr[31:22];
    wire [5:0]  opcode_6  = instr[31:26];
    wire [4:0]  rj        = instr[9:5];
    wire [4:0]  rk        = instr[14:10];
    wire [4:0]  rd_field  = instr[4:0];
    wire [9:0]  func_10   = instr[21:10];
    wire [11:0] imm_12    = instr[21:10];
    wire [4:0]  imm_5     = instr[14:10];
    wire [15:0] imm_16    = instr[25:10];
    wire [25:0] imm_26    = instr[25:0];   // FIXED: was instr[9:0]
    wire [15:0] br_offset = instr[25:10];

    // Sign-extended immediates
    wire [`WORD_WIDTH-1:0] imm_12_sext = {{20{imm_12[11]}}, imm_12};
    wire [`WORD_WIDTH-1:0] imm_12_zext = {20'b0, imm_12};
    wire [`WORD_WIDTH-1:0] imm_16_sext = {{16{imm_16[15]}}, imm_16};
    wire [`WORD_WIDTH-1:0] br_offset_sext = {{14{br_offset[15]}}, br_offset, 2'b00};
    wire [`WORD_WIDTH-1:0] imm_26_sext = {{4{imm_26[25]}}, imm_26, 2'b00};

    always @(*) begin
        // Default values
        alu_op      = `ALU_NOP;
        alu_src_imm = 1'b0;
        rs1         = rj;
        rs2         = rk;
        rd          = {`REG_ADDR_W{1'b0}};
        reg_write   = 1'b0;
        imm_ext     = {`WORD_WIDTH{1'b0}};
        branch_type = `BRANCH_NONE;
        mem_op      = `MEM_NOP;
        mem_write   = 1'b0;
        wb_sel      = `WB_ALU;

        // ================================================================
        //  Priority decode: check specific opcodes first to avoid collisions
        // ================================================================

        if (opcode_6 == `OPCODE_JIRL) begin
            // ---- JIRL ----
            rd          = rd_field;
            reg_write   = 1'b1;
            rs1         = rj;
            branch_type = `BRANCH_JIRL;
            imm_ext     = imm_16_sext;
            wb_sel      = `WB_PC4;
        end
        else if (opcode_6 == `OPCODE_B) begin
            // ---- B (unconditional branch) ----
            branch_type = `BRANCH_B;
            imm_ext     = imm_26_sext;
        end
        else if (opcode_6 == `OPCODE_BL) begin
            // ---- BL (branch and link) ----
            rd          = 5'd1;
            reg_write   = 1'b1;
            branch_type = `BRANCH_BL;
            imm_ext     = imm_26_sext;
            wb_sel      = `WB_PC4;
        end
        else if (opcode_6 == `OPCODE_BEQ) begin
            // ---- BEQ ----
            rs1 = rj;  rs2 = rd_field;
            imm_ext = br_offset_sext;
            branch_type = `BRANCH_EQ;
        end
        else if (opcode_6 == `OPCODE_BNE) begin
            // ---- BNE ----
            rs1 = rj;  rs2 = rd_field;
            imm_ext = br_offset_sext;
            branch_type = `BRANCH_NE;
        end
        else if (opcode_6 == `OPCODE_BLT) begin
            // ---- BLT ----
            rs1 = rj;  rs2 = rd_field;
            imm_ext = br_offset_sext;
            branch_type = `BRANCH_LT;
        end
        else if (opcode_6 == `OPCODE_BGE) begin
            // ---- BGE ----
            rs1 = rj;  rs2 = rd_field;
            imm_ext = br_offset_sext;
            branch_type = `BRANCH_GE;
        end
        else if (opcode_6 == `OPCODE_BLTU) begin
            // ---- BLTU ----
            rs1 = rj;  rs2 = rd_field;
            imm_ext = br_offset_sext;
            branch_type = `BRANCH_LTU;
        end
        else if (opcode_6 == `OPCODE_BGEU) begin
            // ---- BGEU ----
            rs1 = rj;  rs2 = rd_field;
            imm_ext = br_offset_sext;
            branch_type = `BRANCH_GEU;
        end
        // ---- Loads (opcode_10 = 0x0A8/0x096/0x080) ----
        else if (opcode_10 == `OPCODE_LD_W || opcode_10 == `OPCODE_LD_H || opcode_10 == `OPCODE_LD_B) begin
            rd          = rd_field;
            reg_write   = 1'b1;
            alu_op      = `ALU_ADD;
            alu_src_imm = 1'b1;
            imm_ext     = imm_12_sext;
            wb_sel      = `WB_MEM;
            case (opcode_10)
                `OPCODE_LD_W: mem_op = `MEM_LW;
                `OPCODE_LD_H: mem_op = `MEM_LH;
                `OPCODE_LD_B: mem_op = `MEM_LB;
                default:      mem_op = `MEM_NOP;
            endcase
        end
        // ---- Stores (opcode_10 = 0x298/0x296/0x294) ----
        else if (opcode_10 == `OPCODE_ST_W || opcode_10 == `OPCODE_ST_H || opcode_10 == `OPCODE_ST_B) begin
            reg_write   = 1'b0;
            alu_op      = `ALU_ADD;
            alu_src_imm = 1'b1;
            imm_ext     = imm_12_sext;
            mem_write   = 1'b1;
            case (opcode_10)
                `OPCODE_ST_W: mem_op = `MEM_SW;
                `OPCODE_ST_H: mem_op = `MEM_SH;
                `OPCODE_ST_B: mem_op = `MEM_SB;
                default:      mem_op = `MEM_NOP;
            endcase
        end
        // ---- I-type ALU (opcode_10 = 0x00A~0x00F) ----
        else if (opcode_10 == `OPCODE_ADDI || opcode_10 == `OPCODE_SLTI ||
                 opcode_10 == `OPCODE_SLTIU || opcode_10 == `OPCODE_ANDI ||
                 opcode_10 == `OPCODE_ORI || opcode_10 == `OPCODE_XORI) begin
            rd          = rd_field;
            reg_write   = 1'b1;
            alu_src_imm = 1'b1;
            wb_sel      = `WB_ALU;
            case (opcode_10)
                `OPCODE_ADDI:  begin alu_op = `ALU_ADD;  imm_ext = imm_12_sext; end
                `OPCODE_SLTI:  begin alu_op = `ALU_SLT;  imm_ext = imm_12_sext; end
                `OPCODE_SLTIU: begin alu_op = `ALU_SLTU; imm_ext = imm_12_sext; end
                `OPCODE_ANDI:  begin alu_op = `ALU_AND;  imm_ext = imm_12_zext; end
                `OPCODE_ORI:   begin alu_op = `ALU_OR;   imm_ext = imm_12_zext; end
                `OPCODE_XORI:  begin alu_op = `ALU_XOR;  imm_ext = imm_12_zext; end
                default: alu_op = `ALU_NOP;
            endcase
        end
        // ---- Shift-immediate (opcode_10 = 0x001/0x004/0x006) ----
        else if (opcode_10 == `OPCODE_SLLI || opcode_10 == `OPCODE_SRLI || opcode_10 == `OPCODE_SRAI) begin
            rd          = rd_field;
            reg_write   = 1'b1;
            alu_src_imm = 1'b1;
            imm_ext     = {27'b0, imm_5};
            wb_sel      = `WB_ALU;
            case (opcode_10)
                `OPCODE_SLLI: alu_op = `ALU_SLL;
                `OPCODE_SRLI: alu_op = `ALU_SRL;
                `OPCODE_SRAI: alu_op = `ALU_SRA;
                default: alu_op = `ALU_NOP;
            endcase
        end
        // ---- R-type (opcode_10 = 0x000) ----
        else if (opcode_10 == 10'b0000000000) begin
            rd        = rd_field;
            reg_write = 1'b1;
            wb_sel    = `WB_ALU;
            case (func_10)
                `FUNC_ADD:  alu_op = `ALU_ADD;
                `FUNC_SUB:  alu_op = `ALU_SUB;
                `FUNC_SLT:  alu_op = `ALU_SLT;
                `FUNC_SLTU: alu_op = `ALU_SLTU;
                `FUNC_NOR:  alu_op = `ALU_NOR;
                `FUNC_AND:  alu_op = `ALU_AND;
                `FUNC_OR:   alu_op = `ALU_OR;
                `FUNC_XOR:  alu_op = `ALU_XOR;
                `FUNC_SLL:  alu_op = `ALU_SLL;
                `FUNC_SRL:  alu_op = `ALU_SRL;
                `FUNC_SRA:  alu_op = `ALU_SRA;
                default: begin
                    alu_op    = `ALU_NOP;
                    reg_write = 1'b0;
                end
            endcase
        end
        // else: NOP (all defaults)
    end

endmodule

// ============================================================================
//  LoongArch 32-bit CPU - Global Definitions
//  Defines all ISA opcodes, ALU operations, and pipeline control signals
// ============================================================================

`ifndef DEFINES_VH
`define DEFINES_VH

// ============================================================================
//  Data Widths
// ============================================================================
`define WORD_WIDTH      32
`define REG_ADDR_W      5
`define REG_COUNT       32

// ============================================================================
//  LoongArch Instruction Opcodes (bits [31:25] / bits [31:26] / bits [31:22])
// ============================================================================

// R-type primary opcode (7-bit, bits [31:25])
`define OPCODE_RTYPE    7'b0000000

// R-type secondary opcodes (10-bit, bits [21:10] or bits [14:10])
`define FUNC_ADD        10'b000000100000  // 0x020
`define FUNC_SUB        10'b000000100010  // 0x022
`define FUNC_SLT        10'b000000100100  // 0x024
`define FUNC_SLTU       10'b000000100101  // 0x025
`define FUNC_NOR        10'b000000101000  // 0x028
`define FUNC_AND        10'b000000101001  // 0x029
`define FUNC_OR         10'b000000101010  // 0x02A
`define FUNC_XOR        10'b000000101011  // 0x02B
`define FUNC_SLL        10'b000000001110  // 0x00E
`define FUNC_SRL        10'b000000001111  // 0x00F
`define FUNC_SRA        10'b000000010000  // 0x010

// I-type primary opcodes (10-bit, bits [31:22])
`define OPCODE_ADDI     10'b0000001010    // 0x00A
`define OPCODE_SLTI     10'b0000001011    // 0x00B
`define OPCODE_SLTIU    10'b0000001100    // 0x00C
`define OPCODE_ANDI     10'b0000001101    // 0x00D
`define OPCODE_ORI      10'b0000001110    // 0x00E
`define OPCODE_XORI     10'b0000001111    // 0x00F

// Shift immediate (10-bit primary opcode, bits [31:22])
`define OPCODE_SLLI     10'b0000000001    // 0x001
`define OPCODE_SRLI     10'b0000000100    // 0x004
`define OPCODE_SRAI     10'b0000000110    // 0x006

// Load/Store opcodes (10-bit, bits [31:22])
`define OPCODE_LD_W     10'b0010101000    // 0x0A8
`define OPCODE_LD_H     10'b0010100110    // 0x096
`define OPCODE_LD_B     10'b0010100000    // 0x080
`define OPCODE_ST_W     10'b1010011000    // 0x298
`define OPCODE_ST_H     10'b1010010110    // 0x296
`define OPCODE_ST_B     10'b1010010100    // 0x294

// Branch opcodes (6-bit, bits [31:26])
`define OPCODE_BEQ      6'b010110    // 0x16
`define OPCODE_BNE      6'b010111    // 0x17
`define OPCODE_BLT      6'b011000    // 0x18
`define OPCODE_BGE      6'b011001    // 0x19
`define OPCODE_BLTU     6'b011010    // 0x1A
`define OPCODE_BGEU     6'b011011    // 0x1B

// Jump opcodes
`define OPCODE_JIRL     6'b010011    // 6-bit, bits [31:26], 0x13
`define OPCODE_B        6'b000101    // 6-bit, bits [31:26], 0x05
`define OPCODE_BL       6'b000110    // 6-bit, bits [31:26], 0x06

// ============================================================================
//  ALU Operations (4-bit)
// ============================================================================
`define ALU_OP_W        4
`define ALU_ADD         4'b0000
`define ALU_SUB         4'b0001
`define ALU_AND         4'b0010
`define ALU_OR          4'b0011
`define ALU_XOR         4'b0100
`define ALU_NOR         4'b0101
`define ALU_SLL         4'b0110
`define ALU_SRL         4'b0111
`define ALU_SRA         4'b1000
`define ALU_SLT         4'b1001
`define ALU_SLTU        4'b1010
`define ALU_PASS_B      4'b1011  // Pass operand B through (for LUI)
`define ALU_NOP         4'b1111

// ============================================================================
//  Branch Types (4-bit)
// ============================================================================
`define BRANCH_TYPE_W   4
`define BRANCH_NONE     4'b0000
`define BRANCH_EQ       4'b0001
`define BRANCH_NE       4'b0010
`define BRANCH_LT       4'b0011
`define BRANCH_GE       4'b0100
`define BRANCH_LTU      4'b0101
`define BRANCH_GEU      4'b0110
`define BRANCH_JIRL     4'b0111
`define BRANCH_B        4'b1000
`define BRANCH_BL       4'b1001

// ============================================================================
//  Memory Operations (3-bit)
// ============================================================================
`define MEM_OP_W        3
`define MEM_NOP         3'b000
`define MEM_LW          3'b001
`define MEM_LH          3'b010
`define MEM_LB          3'b011
`define MEM_SW          3'b100
`define MEM_SH          3'b101
`define MEM_SB          3'b110

// ============================================================================
//  Writeback Mux Select (2-bit)
// ============================================================================
`define WB_SEL_W        2
`define WB_ALU          2'b00
`define WB_MEM          2'b01
`define WB_PC4          2'b10

// ============================================================================
//  Forwarding Select (2-bit)
// ============================================================================
`define FWD_NONE        2'b00
`define FWD_EX          2'b01
`define FWD_MEM         2'b10
`define FWD_WB          2'b11

// ============================================================================
//  Cache Parameters
// ============================================================================
`define ICACHE_LINE_W   128   // 16 bytes = 4 words per line
`define ICACHE_LINES    16    // 16 lines
`define ICACHE_TAG_W    24    // 32 - 4(index) - 2(word) - 2(byte)

`define DCACHE_LINE_W   128   // 16 bytes = 4 words per line
`define DCACHE_LINES    16    // 16 lines
`define DCACHE_TAG_W    24

`endif // DEFINES_VH

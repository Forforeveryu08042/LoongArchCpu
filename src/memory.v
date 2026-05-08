// ============================================================================
//  Unified Memory Module (Dual-Port)
//  4KB word-addressable memory with byte-enable support for data port
//  Address space: 0x00000000 - 0x00000FFF (1024 words)
//  Initialized from program.hex via $readmemh
// ============================================================================
`include "defines.vh"

module memory (
    input  wire                    clk,

    // Instruction port (read-only, word-aligned)
    input  wire [`WORD_WIDTH-1:0]  i_addr,
    output wire [`WORD_WIDTH-1:0]  i_rdata,
    input  wire                    i_en,

    // Data port (read/write with byte enables)
    input  wire [`WORD_WIDTH-1:0]  d_addr,
    input  wire [`WORD_WIDTH-1:0]  d_wdata,
    output wire [`WORD_WIDTH-1:0]  d_rdata,
    input  wire                    d_en,
    input  wire                    d_we,
    input  wire [3:0]              d_be
);

    // 4KB memory, word-addressable
    reg [31:0] mem [0:1023];

    // Word index from byte address (bits [11:2])
    wire [9:0] i_idx = i_addr[11:2];
    wire [9:0] d_idx = d_addr[11:2];

    // Instruction read (combinational)
    assign i_rdata = (i_en) ? mem[i_idx] : 32'b0;

    // Data read (combinational)
    assign d_rdata = (d_en && !d_we) ? mem[d_idx] : 32'b0;

    // Data write with byte enables
    always @(posedge clk) begin
        if (d_en && d_we) begin
            if (d_be[0]) mem[d_idx][7:0]   <= d_wdata[7:0];
            if (d_be[1]) mem[d_idx][15:8]  <= d_wdata[15:8];
            if (d_be[2]) mem[d_idx][23:16] <= d_wdata[23:16];
            if (d_be[3]) mem[d_idx][31:24] <= d_wdata[31:24];
        end
    end

    // Initialize from hex file
    initial begin
        $readmemh("program.hex", mem);
    end

endmodule

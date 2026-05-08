// ============================================================================
//  LoongArch Register File
//  32 x 32-bit registers, r0 is hardwired to zero
//  2 read ports, 1 write port (write-first for same-cycle forwarding)
// ============================================================================
`include "defines.vh"

module regfile (
    input  wire                    clk,
    input  wire                    rst_n,
    // Read port 1
    input  wire [`REG_ADDR_W-1:0] raddr1,
    output wire [`WORD_WIDTH-1:0] rdata1,
    // Read port 2
    input  wire [`REG_ADDR_W-1:0] raddr2,
    output wire [`WORD_WIDTH-1:0] rdata2,
    // Write port
    input  wire                    we,
    input  wire [`REG_ADDR_W-1:0] waddr,
    input  wire [`WORD_WIDTH-1:0] wdata
);

    reg [`WORD_WIDTH-1:0] regs [0:`REG_COUNT-1];
    integer i;

    // Write on rising edge
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < `REG_COUNT; i = i + 1)
                regs[i] <= {`WORD_WIDTH{1'b0}};
        end else if (we && waddr != {`REG_ADDR_W{1'b0}}) begin
            regs[waddr] <= wdata;
        end
    end

    // Read with write-first bypass (combinational)
    // r0 always reads as zero
    assign rdata1 = (raddr1 == {`REG_ADDR_W{1'b0}}) ? {`WORD_WIDTH{1'b0}} :
                    (we && raddr1 == waddr) ? wdata : regs[raddr1];

    assign rdata2 = (raddr2 == {`REG_ADDR_W{1'b0}}) ? {`WORD_WIDTH{1'b0}} :
                    (we && raddr2 == waddr) ? wdata : regs[raddr2];

endmodule

// ============================================================================
//  Instruction Cache (Direct-Mapped)
//  Parameters: 16 lines, 16 bytes/line (4 words), 256 bytes total
//  Read-only, single-cycle hit, multi-cycle miss (4 cycles to fill)
//  Address: [31:10] tag | [9:6] index | [5:2] word offset | [1:0] byte
// ============================================================================
`include "defines.vh"

module icache (
    input  wire                    clk,
    input  wire                    rst_n,

    // CPU interface
    input  wire [`WORD_WIDTH-1:0]  cpu_addr,
    output reg  [`WORD_WIDTH-1:0]  cpu_rdata,
    input  wire                    cpu_en,
    output wire                    cpu_stall,  // stall on miss

    // Memory interface
    output reg  [`WORD_WIDTH-1:0]  mem_addr,
    input  wire [`WORD_WIDTH-1:0]  mem_rdata,
    output reg                     mem_en,
    output reg                     mem_we
);

    // Cache parameters
    localparam LINES     = 16;
    localparam LINE_BITS = 4;   // log2(16)
    localparam WORD_BITS = 2;   // log2(4) = 2 bits for word offset within line
    localparam TAG_BITS  = 24;  // 32 - 4(index) - 2(word) - 2(byte) = 24

    // Cache storage
    reg [127:0]          cache_data [0:LINES-1]; // 128-bit line (4 words)
    reg [TAG_BITS-1:0]   cache_tag  [0:LINES-1];
    reg                  cache_valid[0:LINES-1];

    // Address decomposition
    wire [LINE_BITS-1:0]  index      = cpu_addr[7:4];
    wire [WORD_BITS-1:0]  word_offset = cpu_addr[3:2];
    wire [TAG_BITS-1:0]   tag        = cpu_addr[31:8];

    // Cache hit detection
    wire hit = cpu_en & cache_valid[index] & (cache_tag[index] == tag);

    // Word selection from cache line
    wire [127:0] line_data = cache_data[index];
    wire [`WORD_WIDTH-1:0] hit_data =
        (word_offset == 2'b00) ? line_data[31:0]   :
        (word_offset == 2'b01) ? line_data[63:32]  :
        (word_offset == 2'b10) ? line_data[95:64]  :
                                 line_data[127:96];

    // FSM states
    localparam S_IDLE    = 2'b00;
    localparam S_MISS    = 2'b01;
    localparam S_REFILL  = 2'b10;
    localparam S_DONE    = 2'b11;

    reg [1:0] state;
    reg [1:0] burst_cnt;
    reg [TAG_BITS-1:0] miss_tag;
    reg [LINE_BITS-1:0] miss_index;
    reg [`WORD_WIDTH-1:0] refill_addr;
    reg [127:0] refill_data;

    // Word extraction from refill_data
    wire [`WORD_WIDTH-1:0] refill_word =
        (burst_cnt == 2'd0) ? refill_data[31:0]   :
        (burst_cnt == 2'd1) ? refill_data[63:32]  :
        (burst_cnt == 2'd2) ? refill_data[95:64]  :
                              refill_data[127:96];

    assign cpu_stall = (state != S_IDLE) | (cpu_en & ~hit);

    integer i;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE;
            burst_cnt <= 2'b0;
            cpu_rdata <= {`WORD_WIDTH{1'b0}};
            mem_en <= 1'b0;
            mem_we <= 1'b0;
            mem_addr <= {`WORD_WIDTH{1'b0}};
            for (i = 0; i < LINES; i = i + 1) begin
                cache_valid[i] <= 1'b0;
                cache_tag[i]   <= {TAG_BITS{1'b0}};
                cache_data[i]  <= 128'b0;
            end
        end else begin
            case (state)
                S_IDLE: begin
                    if (cpu_en) begin
                        if (hit) begin
                            cpu_rdata <= hit_data;
                        end else begin
                            // Cache miss - start refill
                            state      <= S_MISS;
                            miss_tag   <= tag;
                            miss_index <= index;
                            refill_addr <= {tag, index, 4'b0000}; // aligned address
                            burst_cnt  <= 2'd0;
                            mem_en     <= 1'b1;
                            mem_we     <= 1'b0;
                            mem_addr   <= {tag, index, 4'b0000};
                        end
                    end
                end

                S_MISS: begin
                    // Wait for memory, start collecting words
                    state <= S_REFILL;
                    refill_data[31:0] <= mem_rdata;
                    mem_addr <= refill_addr + 32'd4;
                    burst_cnt <= 2'd1;
                end

                S_REFILL: begin
                    case (burst_cnt)
                        2'd1: begin
                            refill_data[63:32] <= mem_rdata;
                            mem_addr <= refill_addr + 32'd8;
                            burst_cnt <= 2'd2;
                        end
                        2'd2: begin
                            refill_data[95:64] <= mem_rdata;
                            mem_addr <= refill_addr + 32'd12;
                            burst_cnt <= 2'd3;
                        end
                        2'd3: begin
                            refill_data[127:96] <= mem_rdata;
                            // Write to cache
                            cache_data[miss_index] <= {mem_rdata, refill_data[95:0]};
                            cache_tag[miss_index]  <= miss_tag;
                            cache_valid[miss_index]<= 1'b1;
                            mem_en <= 1'b0;
                            state  <= S_DONE;
                        end
                        default: burst_cnt <= 2'd0;
                    endcase
                end

                S_DONE: begin
                    // Return the requested word from the refilled line
                    cpu_rdata <= (word_offset == 2'b00) ? refill_data[31:0]   :
                                 (word_offset == 2'b01) ? refill_data[63:32]  :
                                 (word_offset == 2'b10) ? refill_data[95:64]  :
                                                          refill_data[127:96];
                    state <= S_IDLE;
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule

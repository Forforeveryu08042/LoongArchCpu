// ============================================================================
//  Data Cache (Direct-Mapped)
//  Parameters: 16 lines, 16 bytes/line (4 words), 256 bytes total
//  Supports byte/halfword/word reads and writes
//  Single-cycle hit, multi-cycle miss (4 cycles to fill)
//  Write-through policy (writes go to both cache and memory)
// ============================================================================
`include "defines.vh"

module dcache (
    input  wire                    clk,
    input  wire                    rst_n,

    // CPU interface
    input  wire [`WORD_WIDTH-1:0]  cpu_addr,
    input  wire [`WORD_WIDTH-1:0]  cpu_wdata,
    output reg  [`WORD_WIDTH-1:0]  cpu_rdata,
    input  wire                    cpu_en,
    input  wire                    cpu_we,
    input  wire [3:0]              cpu_be,       // byte enables
    output wire                    cpu_stall,

    // Memory interface
    output reg  [`WORD_WIDTH-1:0]  mem_addr,
    output reg  [`WORD_WIDTH-1:0]  mem_wdata,
    input  wire [`WORD_WIDTH-1:0]  mem_rdata,
    output reg                     mem_en,
    output reg                     mem_we,
    output reg  [3:0]              mem_be
);

    // Cache parameters
    localparam LINES     = 16;
    localparam LINE_BITS = 4;
    localparam WORD_BITS = 2;
    localparam TAG_BITS  = 24;

    // Cache storage
    reg [127:0]          cache_data [0:LINES-1];
    reg [TAG_BITS-1:0]   cache_tag  [0:LINES-1];
    reg                  cache_valid[0:LINES-1];

    // Address decomposition
    wire [LINE_BITS-1:0]  index       = cpu_addr[7:4];
    wire [WORD_BITS-1:0]  word_offset = cpu_addr[3:2];
    wire [TAG_BITS-1:0]   tag         = cpu_addr[31:8];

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
    localparam S_IDLE    = 3'b000;
    localparam S_RD_MISS = 3'b001;
    localparam S_RD_REF  = 3'b010;
    localparam S_RD_DONE = 3'b011;
    localparam S_WR_THRU = 3'b100;  // write-through to memory
    localparam S_WR_DONE = 3'b101;

    reg [2:0] state;
    reg [1:0] burst_cnt;
    reg [TAG_BITS-1:0] miss_tag;
    reg [LINE_BITS-1:0] miss_index;
    reg [`WORD_WIDTH-1:0] miss_addr;
    reg [127:0] refill_data;
    reg [`WORD_WIDTH-1:0] wr_data;
    reg [3:0] wr_be;

    assign cpu_stall = cpu_en & ((~hit & ~cpu_we & state == S_IDLE) |
                                 (cpu_we & state == S_IDLE) |
                                 (state != S_IDLE));

    integer i;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE;
            burst_cnt <= 2'b0;
            cpu_rdata <= {`WORD_WIDTH{1'b0}};
            mem_en <= 1'b0;
            mem_we <= 1'b0;
            mem_addr <= {`WORD_WIDTH{1'b0}};
            mem_wdata <= {`WORD_WIDTH{1'b0}};
            mem_be <= 4'b0;
            for (i = 0; i < LINES; i = i + 1) begin
                cache_valid[i] <= 1'b0;
                cache_tag[i]   <= {TAG_BITS{1'b0}};
                cache_data[i]  <= 128'b0;
            end
        end else begin
            case (state)
                S_IDLE: begin
                    if (cpu_en) begin
                        if (cpu_we) begin
                            // Write hit: update cache and write-through to memory
                            if (hit) begin
                                // Update cache line
                                case (word_offset)
                                    2'b00: begin
                                        if (cpu_be[0]) cache_data[index][7:0]   <= cpu_wdata[7:0];
                                        if (cpu_be[1]) cache_data[index][15:8]  <= cpu_wdata[15:8];
                                        if (cpu_be[2]) cache_data[index][23:16] <= cpu_wdata[23:16];
                                        if (cpu_be[3]) cache_data[index][31:24] <= cpu_wdata[31:24];
                                    end
                                    2'b01: begin
                                        if (cpu_be[0]) cache_data[index][39:32] <= cpu_wdata[7:0];
                                        if (cpu_be[1]) cache_data[index][47:40] <= cpu_wdata[15:8];
                                        if (cpu_be[2]) cache_data[index][55:48] <= cpu_wdata[23:16];
                                        if (cpu_be[3]) cache_data[index][63:56] <= cpu_wdata[31:24];
                                    end
                                    2'b10: begin
                                        if (cpu_be[0]) cache_data[index][71:64] <= cpu_wdata[7:0];
                                        if (cpu_be[1]) cache_data[index][79:72] <= cpu_wdata[15:8];
                                        if (cpu_be[2]) cache_data[index][87:80] <= cpu_wdata[23:16];
                                        if (cpu_be[3]) cache_data[index][95:88] <= cpu_wdata[31:24];
                                    end
                                    2'b11: begin
                                        if (cpu_be[0]) cache_data[index][103:96]  <= cpu_wdata[7:0];
                                        if (cpu_be[1]) cache_data[index][111:104] <= cpu_wdata[15:8];
                                        if (cpu_be[2]) cache_data[index][119:112] <= cpu_wdata[23:16];
                                        if (cpu_be[3]) cache_data[index][127:120] <= cpu_wdata[31:24];
                                    end
                                endcase
                            end
                            // Write-through to memory
                            state    <= S_WR_THRU;
                            mem_en   <= 1'b1;
                            mem_we   <= 1'b1;
                            mem_addr <= cpu_addr;
                            mem_wdata<= cpu_wdata;
                            mem_be   <= cpu_be;
                            wr_data  <= cpu_wdata;
                            wr_be    <= cpu_be;
                        end else begin
                            // Read
                            if (hit) begin
                                cpu_rdata <= hit_data;
                            end else begin
                                // Read miss - start refill
                                state      <= S_RD_MISS;
                                miss_tag   <= tag;
                                miss_index <= index;
                                miss_addr  <= {tag, index, 4'b0000};
                                burst_cnt  <= 2'd0;
                                mem_en     <= 1'b1;
                                mem_we     <= 1'b0;
                                mem_addr   <= {tag, index, 4'b0000};
                            end
                        end
                    end
                end

                // ---- Write-through ----
                S_WR_THRU: begin
                    mem_en <= 1'b0;
                    mem_we <= 1'b0;
                    state  <= S_WR_DONE;
                end

                S_WR_DONE: begin
                    state <= S_IDLE;
                end

                // ---- Read miss refill ----
                S_RD_MISS: begin
                    state <= S_RD_REF;
                    refill_data[31:0] <= mem_rdata;
                    mem_addr <= miss_addr + 32'd4;
                    burst_cnt <= 2'd1;
                end

                S_RD_REF: begin
                    case (burst_cnt)
                        2'd1: begin
                            refill_data[63:32] <= mem_rdata;
                            mem_addr <= miss_addr + 32'd8;
                            burst_cnt <= 2'd2;
                        end
                        2'd2: begin
                            refill_data[95:64] <= mem_rdata;
                            mem_addr <= miss_addr + 32'd12;
                            burst_cnt <= 2'd3;
                        end
                        2'd3: begin
                            refill_data[127:96] <= mem_rdata;
                            cache_data[miss_index] <= {mem_rdata, refill_data[95:0]};
                            cache_tag[miss_index]  <= miss_tag;
                            cache_valid[miss_index]<= 1'b1;
                            mem_en <= 1'b0;
                            state  <= S_RD_DONE;
                        end
                        default: burst_cnt <= 2'd0;
                    endcase
                end

                S_RD_DONE: begin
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

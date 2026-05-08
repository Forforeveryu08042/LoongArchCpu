// ============================================================================
//  LoongArch 5-Stage Pipelined CPU
//  Stages: IF -> ID -> EX -> MEM -> WB
//  Features: Data forwarding, load-use hazard stalling, branch handling
// ============================================================================
`include "defines.vh"

module cpu (
    input  wire                    clk,
    input  wire                    rst_n,

    // Instruction memory interface
    output wire [`WORD_WIDTH-1:0]  imem_addr,
    input  wire [`WORD_WIDTH-1:0]  imem_rdata,
    output wire                    imem_en,

    // Data memory interface
    output wire [`WORD_WIDTH-1:0]  dmem_addr,
    output wire [`WORD_WIDTH-1:0]  dmem_wdata,
    input  wire [`WORD_WIDTH-1:0]  dmem_rdata,
    output wire                    dmem_en,
    output wire                    dmem_we,
    output wire [3:0]              dmem_be,       // byte enables

    // Stall request from cache/memory
    input  wire                    stall_from_mem,

    // Debug outputs
    output wire [`WORD_WIDTH-1:0]  debug_pc,
    output wire [31:0]             debug_instr,
    output wire                    debug_stall
);

    // =========================================================================
    //  Wire declarations
    // =========================================================================

    // Stall and flush signals
    wire stall_pipeline = stall_from_mem;
    wire stall;
    wire flush_if_id;
    wire flush_id_ex;

    // ---- IF stage wires ----
    reg  [`WORD_WIDTH-1:0] pc;
    wire [`WORD_WIDTH-1:0] pc_next;
    wire [`WORD_WIDTH-1:0] pc_plus4;
    wire [`WORD_WIDTH-1:0] if_instr;

    // ---- IF/ID pipeline register ----
    reg  [`WORD_WIDTH-1:0] ifid_pc;
    reg  [`WORD_WIDTH-1:0] ifid_instr;
    reg                    ifid_valid;

    // ---- ID stage wires ----
    wire [`ALU_OP_W-1:0]      id_alu_op;
    wire                       id_alu_src_imm;
    wire [`REG_ADDR_W-1:0]    id_rs1;
    wire [`REG_ADDR_W-1:0]    id_rs2;
    wire [`REG_ADDR_W-1:0]    id_rd;
    wire                       id_reg_write;
    wire [`WORD_WIDTH-1:0]    id_imm_ext;
    wire [`BRANCH_TYPE_W-1:0] id_branch_type;
    wire [`MEM_OP_W-1:0]      id_mem_op;
    wire                       id_mem_write;
    wire [`WB_SEL_W-1:0]      id_wb_sel;

    wire [`WORD_WIDTH-1:0]    id_rs1_data;
    wire [`WORD_WIDTH-1:0]    id_rs2_data;

    // Branch computation in ID stage
    wire [`WORD_WIDTH-1:0]    branch_target;
    wire                       branch_taken;
    wire                       branch_condition;

    // ---- ID/EX pipeline register ----
    reg  [`WORD_WIDTH-1:0]    idex_pc;
    reg  [`ALU_OP_W-1:0]      idex_alu_op;
    reg                        idex_alu_src_imm;
    reg  [`REG_ADDR_W-1:0]    idex_rs1;
    reg  [`REG_ADDR_W-1:0]    idex_rs2;
    reg  [`REG_ADDR_W-1:0]    idex_rd;
    reg                        idex_reg_write;
    reg  [`WORD_WIDTH-1:0]    idex_rs1_data;
    reg  [`WORD_WIDTH-1:0]    idex_rs2_data;
    reg  [`WORD_WIDTH-1:0]    idex_imm_ext;
    reg  [`BRANCH_TYPE_W-1:0] idex_branch_type;
    reg  [`MEM_OP_W-1:0]      idex_mem_op;
    reg                        idex_mem_write;
    reg  [`WB_SEL_W-1:0]      idex_wb_sel;
    reg                        idex_valid;

    // ---- EX stage wires ----
    wire [`WORD_WIDTH-1:0]    ex_alu_a;
    wire [`WORD_WIDTH-1:0]    ex_alu_b;
    wire [`WORD_WIDTH-1:0]    ex_alu_result;
    wire [1:0]                ex_fwd_a;
    wire [1:0]                ex_fwd_b;
    wire [`WORD_WIDTH-1:0]    ex_fwd_a_data;
    wire [`WORD_WIDTH-1:0]    ex_fwd_b_data;

    // ---- EX/MEM pipeline register ----
    reg  [`WORD_WIDTH-1:0]    exmem_alu_result;
    reg  [`REG_ADDR_W-1:0]    exmem_rd;
    reg                        exmem_reg_write;
    reg  [`WORD_WIDTH-1:0]    exmem_rs2_data;     // for stores
    reg  [`MEM_OP_W-1:0]      exmem_mem_op;
    reg                        exmem_mem_write;
    reg  [`WB_SEL_W-1:0]      exmem_wb_sel;
    reg  [`WORD_WIDTH-1:0]    exmem_pc_plus4;
    reg                        exmem_valid;

    // ---- MEM stage wires ----
    wire [`WORD_WIDTH-1:0]    mem_read_data;
    wire [`WORD_WIDTH-1:0]    mem_read_data_ext;
    wire [3:0]                mem_byte_en;
    wire [`WORD_WIDTH-1:0]    mem_write_data;

    // ---- MEM/WB pipeline register ----
    reg  [`WORD_WIDTH-1:0]    memwb_alu_result;
    reg  [`REG_ADDR_W-1:0]    memwb_rd;
    reg                        memwb_reg_write;
    reg  [`WORD_WIDTH-1:0]    memwb_mem_data;
    reg  [`WB_SEL_W-1:0]      memwb_wb_sel;
    reg  [`WORD_WIDTH-1:0]    memwb_pc_plus4;
    reg                        memwb_valid;

    // ---- WB stage wires ----
    wire [`WORD_WIDTH-1:0]    wb_result;
    wire                       wb_reg_write;
    wire [`REG_ADDR_W-1:0]    wb_rd;

    // =========================================================================
    //  IF Stage
    // =========================================================================

    assign pc_plus4 = pc + 32'd4;

    // PC next value selection
    assign pc_next = (stall | stall_pipeline) ? pc :
                     branch_taken ? branch_target :
                     pc_plus4;

    // PC register
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            pc <= 32'h00000000;
        else
            pc <= pc_next;
    end

    // Instruction memory interface
    assign imem_addr = pc;
    assign imem_en   = 1'b1;
    assign if_instr  = imem_rdata;

    // Debug
    assign debug_pc    = pc;
    assign debug_instr = if_instr;
    assign debug_stall = stall;

    // ---- IF/ID Pipeline Register ----
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ifid_pc    <= {`WORD_WIDTH{1'b0}};
            ifid_instr <= {`WORD_WIDTH{1'b0}};
            ifid_valid <= 1'b0;
        end else if (flush_if_id | branch_taken) begin
            ifid_pc    <= {`WORD_WIDTH{1'b0}};
            ifid_instr <= {`WORD_WIDTH{1'b0}};
            ifid_valid <= 1'b0;
        end else if (!stall & !stall_pipeline) begin
            ifid_pc    <= pc;
            ifid_instr <= if_instr;
            ifid_valid <= 1'b1;
        end
        // If stalled, hold current values (no assignment needed)
    end

    // =========================================================================
    //  ID Stage - Instruction Decode
    // =========================================================================

    decode u_decode (
        .instr      (ifid_instr),
        .alu_op     (id_alu_op),
        .alu_src_imm(id_alu_src_imm),
        .rs1        (id_rs1),
        .rs2        (id_rs2),
        .rd         (id_rd),
        .reg_write  (id_reg_write),
        .imm_ext    (id_imm_ext),
        .branch_type(id_branch_type),
        .mem_op     (id_mem_op),
        .mem_write  (id_mem_write),
        .wb_sel     (id_wb_sel)
    );

    // Register file
    regfile u_regfile (
        .clk   (clk),
        .rst_n (rst_n),
        .raddr1(id_rs1),
        .rdata1(id_rs1_data),
        .raddr2(id_rs2),
        .rdata2(id_rs2_data),
        .we    (wb_reg_write),
        .waddr (wb_rd),
        .wdata (wb_result)
    );

    // ---- Branch computation in ID stage ----
    // We use the forwarded data from EX/MEM stages for branch comparison
    wire [`WORD_WIDTH-1:0] id_rs1_fwd;
    wire [`WORD_WIDTH-1:0] id_rs2_fwd;

    // BUG 5 FIX: For loads in MEM stage, forward the loaded data, not the address
    wire [`WORD_WIDTH-1:0] mem_fwd_data = (exmem_wb_sel == `WB_MEM) ? mem_read_data_ext : exmem_alu_result;

    // Forward from EX/MEM to branch comparison
    // Priority: MEM result > WB result > register file
    assign id_rs1_fwd = (exmem_reg_write && exmem_rd != 0 && exmem_rd == id_rs1) ? mem_fwd_data :
                         (wb_reg_write && wb_rd != 0 && wb_rd == id_rs1) ? wb_result :
                         id_rs1_data;

    assign id_rs2_fwd = (exmem_reg_write && exmem_rd != 0 && exmem_rd == id_rs2) ? mem_fwd_data :
                         (wb_reg_write && wb_rd != 0 && wb_rd == id_rs2) ? wb_result :
                         id_rs2_data;

    // Branch condition evaluation
    // BUG 8 FIX: removed unused branch_condition wire
    reg branch_cond;
    always @(*) begin
        case (id_branch_type)
            `BRANCH_EQ:  branch_cond = (id_rs1_fwd == id_rs2_fwd);
            `BRANCH_NE:  branch_cond = (id_rs1_fwd != id_rs2_fwd);
            `BRANCH_LT:  branch_cond = ($signed(id_rs1_fwd) < $signed(id_rs2_fwd));
            `BRANCH_GE:  branch_cond = ($signed(id_rs1_fwd) >= $signed(id_rs2_fwd));
            `BRANCH_LTU: branch_cond = (id_rs1_fwd < id_rs2_fwd);
            `BRANCH_GEU: branch_cond = (id_rs1_fwd >= id_rs2_fwd);
            `BRANCH_JIRL: branch_cond = 1'b1;
            `BRANCH_B:   branch_cond = 1'b1;
            `BRANCH_BL:  branch_cond = 1'b1;
            default:     branch_cond = 1'b0;
        endcase
    end

    // Branch target computation
    assign branch_target = (id_branch_type == `BRANCH_JIRL) ?
                           (id_rs1_fwd + id_imm_ext) :
                           (ifid_pc + id_imm_ext);

    assign branch_taken = branch_cond & (id_branch_type != `BRANCH_NONE) & ifid_valid;

    // Is rs1/rs2 actually used by this instruction?
    // BUG 6 FIX: rs1 is always used by ALU (as operand A), even for stores (base addr)
    wire id_rs1_used = (id_branch_type != `BRANCH_NONE) ||
                       (id_alu_op != `ALU_NOP) ||
                       (id_mem_op != `MEM_NOP);
    wire id_rs2_used = (id_branch_type != `BRANCH_NONE && id_branch_type != `BRANCH_JIRL &&
                        id_branch_type != `BRANCH_B && id_branch_type != `BRANCH_BL) ||
                       (id_alu_op != `ALU_NOP && !id_alu_src_imm) ||
                       id_mem_write;

    // ---- Hazard Detection ----
    hazard_detect u_hazard (
        .id_rs1      (id_rs1),
        .id_rs2      (id_rs2),
        .id_rs1_used (id_rs1_used),
        .id_rs2_used (id_rs2_used),
        .ex_rd       (idex_rd),
        .ex_reg_write(idex_reg_write),
        .ex_mem_read (idex_mem_op == `MEM_LW || idex_mem_op == `MEM_LH || idex_mem_op == `MEM_LB),
        .branch_taken(branch_taken),
        .stall       (stall),
        .flush_if_id (flush_if_id),
        .flush_id_ex (flush_id_ex)
    );

    // ---- ID/EX Pipeline Register ----
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            idex_pc         <= {`WORD_WIDTH{1'b0}};
            idex_alu_op     <= `ALU_NOP;
            idex_alu_src_imm<= 1'b0;
            idex_rs1        <= {`REG_ADDR_W{1'b0}};
            idex_rs2        <= {`REG_ADDR_W{1'b0}};
            idex_rd         <= {`REG_ADDR_W{1'b0}};
            idex_reg_write  <= 1'b0;
            idex_rs1_data   <= {`WORD_WIDTH{1'b0}};
            idex_rs2_data   <= {`WORD_WIDTH{1'b0}};
            idex_imm_ext    <= {`WORD_WIDTH{1'b0}};
            idex_branch_type<= `BRANCH_NONE;
            idex_mem_op     <= `MEM_NOP;
            idex_mem_write  <= 1'b0;
            idex_wb_sel     <= `WB_ALU;
            idex_valid      <= 1'b0;
        end else if (flush_id_ex | stall) begin
            idex_pc         <= {`WORD_WIDTH{1'b0}};
            idex_alu_op     <= `ALU_NOP;
            idex_alu_src_imm<= 1'b0;
            idex_rs1        <= {`REG_ADDR_W{1'b0}};
            idex_rs2        <= {`REG_ADDR_W{1'b0}};
            idex_rd         <= {`REG_ADDR_W{1'b0}};
            idex_reg_write  <= 1'b0;
            idex_rs1_data   <= {`WORD_WIDTH{1'b0}};
            idex_rs2_data   <= {`WORD_WIDTH{1'b0}};
            idex_imm_ext    <= {`WORD_WIDTH{1'b0}};
            idex_branch_type<= `BRANCH_NONE;
            idex_mem_op     <= `MEM_NOP;
            idex_mem_write  <= 1'b0;
            idex_wb_sel     <= `WB_ALU;
            idex_valid      <= 1'b0;
        end else if (!stall_pipeline) begin
            idex_pc          <= ifid_pc;
            idex_alu_op      <= id_alu_op;
            idex_alu_src_imm <= id_alu_src_imm;
            idex_rs1         <= id_rs1;
            idex_rs2         <= id_rs2;
            idex_rd          <= id_rd;
            idex_reg_write   <= id_reg_write;
            idex_rs1_data    <= id_rs1_data;
            idex_rs2_data    <= id_rs2_data;
            idex_imm_ext     <= id_imm_ext;
            idex_branch_type <= id_branch_type;
            idex_mem_op      <= id_mem_op;
            idex_mem_write   <= id_mem_write;
            idex_wb_sel      <= id_wb_sel;
            idex_valid       <= ifid_valid;
        end
    end

    // =========================================================================
    //  EX Stage - Execute / ALU
    // =========================================================================

    // Forwarding unit
    forwarding u_forwarding (
        .ex_rs1       (idex_rs1),
        .ex_rs2       (idex_rs2),
        .mem_rd       (exmem_rd),
        .mem_reg_write(exmem_reg_write),
        .mem_alu_result(mem_fwd_data),  // BUG 5 FIX: forward loaded data for loads
        .wb_rd        (wb_rd),
        .wb_reg_write (wb_reg_write),
        .wb_result    (wb_result),
        .fwd_a        (ex_fwd_a),
        .fwd_b        (ex_fwd_b)
    );

    // Forwarding muxes for ALU inputs
    assign ex_fwd_a_data = (ex_fwd_a == `FWD_EX)  ? mem_fwd_data :  // BUG 5 FIX
                           (ex_fwd_a == `FWD_MEM) ? wb_result :
                           idex_rs1_data;

    assign ex_fwd_b_data = (ex_fwd_b == `FWD_EX)  ? mem_fwd_data :  // BUG 5 FIX
                           (ex_fwd_b == `FWD_MEM) ? wb_result :
                           idex_rs2_data;

    // ALU operand selection
    assign ex_alu_a = ex_fwd_a_data;
    assign ex_alu_b = idex_alu_src_imm ? idex_imm_ext : ex_fwd_b_data;

    // ALU instantiation
    alu u_alu (
        .a      (ex_alu_a),
        .b      (ex_alu_b),
        .alu_op (idex_alu_op),
        .result (ex_alu_result)
    );

    // ---- EX/MEM Pipeline Register ----
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            exmem_alu_result <= {`WORD_WIDTH{1'b0}};
            exmem_rd         <= {`REG_ADDR_W{1'b0}};
            exmem_reg_write  <= 1'b0;
            exmem_rs2_data   <= {`WORD_WIDTH{1'b0}};
            exmem_mem_op     <= `MEM_NOP;
            exmem_mem_write  <= 1'b0;
            exmem_wb_sel     <= `WB_ALU;
            exmem_pc_plus4   <= {`WORD_WIDTH{1'b0}};
            exmem_valid      <= 1'b0;
        end else if (!stall_pipeline) begin
            exmem_alu_result <= ex_alu_result;
            exmem_rd         <= idex_rd;
            exmem_reg_write  <= idex_reg_write;
            exmem_rs2_data   <= ex_fwd_b_data;
            exmem_mem_op     <= idex_mem_op;
            exmem_mem_write  <= idex_mem_write;
            exmem_wb_sel     <= idex_wb_sel;
            exmem_pc_plus4   <= idex_pc + 32'd4;
            exmem_valid      <= idex_valid;
        end
    end

    // =========================================================================
    //  MEM Stage - Memory Access
    // =========================================================================

    // Data memory interface
    assign dmem_addr  = exmem_alu_result;
    assign dmem_en    = (exmem_mem_op != `MEM_NOP) & exmem_valid;
    assign dmem_we    = exmem_mem_write & exmem_valid;

    // Byte enable generation for stores
    assign mem_byte_en = (exmem_mem_op == `MEM_SW) ? 4'b1111 :
                         (exmem_mem_op == `MEM_SH) ? (exmem_alu_result[1] ? 4'b1100 : 4'b0011) :
                         (exmem_mem_op == `MEM_SB) ? (4'b0001 << exmem_alu_result[1:0]) :
                         4'b1111;

    assign dmem_be = mem_byte_en;

    // Write data alignment for stores
    assign mem_write_data = (exmem_mem_op == `MEM_SW) ? exmem_rs2_data :
                            (exmem_mem_op == `MEM_SH) ? {2{exmem_rs2_data[15:0]}} :
                            (exmem_mem_op == `MEM_SB) ? {4{exmem_rs2_data[7:0]}} :
                            exmem_rs2_data;

    assign dmem_wdata = mem_write_data;

    // Read data alignment for loads
    wire [1:0] mem_offset = exmem_alu_result[1:0];

    assign mem_read_data = dmem_rdata;

    // Load data sign/zero extension
    assign mem_read_data_ext =
        (exmem_mem_op == `MEM_LW) ? mem_read_data :
        (exmem_mem_op == `MEM_LH) ? (mem_offset[1] ?
            {{16{mem_read_data[31]}}, mem_read_data[31:16]} :
            {{16{mem_read_data[15]}}, mem_read_data[15:0]}) :
        (exmem_mem_op == `MEM_LB) ? (
            (mem_offset == 2'b00) ? {{24{mem_read_data[7]}},  mem_read_data[7:0]}  :
            (mem_offset == 2'b01) ? {{24{mem_read_data[15]}}, mem_read_data[15:8]} :
            (mem_offset == 2'b10) ? {{24{mem_read_data[23]}}, mem_read_data[23:16]}:
                                    {{24{mem_read_data[31]}}, mem_read_data[31:24]}) :
        mem_read_data;

    // ---- MEM/WB Pipeline Register ----
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            memwb_alu_result <= {`WORD_WIDTH{1'b0}};
            memwb_rd         <= {`REG_ADDR_W{1'b0}};
            memwb_reg_write  <= 1'b0;
            memwb_mem_data   <= {`WORD_WIDTH{1'b0}};
            memwb_wb_sel     <= `WB_ALU;
            memwb_pc_plus4   <= {`WORD_WIDTH{1'b0}};
            memwb_valid      <= 1'b0;
        end else if (!stall_pipeline) begin
            memwb_alu_result <= exmem_alu_result;
            memwb_rd         <= exmem_rd;
            memwb_reg_write  <= exmem_reg_write;
            memwb_mem_data   <= mem_read_data_ext;
            memwb_wb_sel     <= exmem_wb_sel;
            memwb_pc_plus4   <= exmem_pc_plus4;
            memwb_valid      <= exmem_valid;
        end
    end

    // =========================================================================
    //  WB Stage - Write Back
    // =========================================================================

    assign wb_result    = (memwb_wb_sel == `WB_ALU) ? memwb_alu_result :
                          (memwb_wb_sel == `WB_MEM) ? memwb_mem_data :
                          (memwb_wb_sel == `WB_PC4) ? memwb_pc_plus4 :
                          memwb_alu_result;

    assign wb_reg_write = memwb_reg_write & memwb_valid;
    assign wb_rd        = memwb_rd;

endmodule

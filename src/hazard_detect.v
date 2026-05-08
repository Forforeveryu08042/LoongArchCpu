// ============================================================================
//  Hazard Detection Unit
//  Detects load-use hazards that require pipeline stalls
//  Detects branch taken hazards that require IF/ID flush
// ============================================================================
`include "defines.vh"

module hazard_detect (
    // From ID stage
    input  wire [`REG_ADDR_W-1:0] id_rs1,
    input  wire [`REG_ADDR_W-1:0] id_rs2,
    input  wire                    id_rs1_used,  // rs1 is actually read
    input  wire                    id_rs2_used,  // rs2 is actually read

    // From EX stage
    input  wire [`REG_ADDR_W-1:0] ex_rd,
    input  wire                    ex_reg_write,
    input  wire                    ex_mem_read,  // EX stage is a load

    // Branch taken signal
    input  wire                    branch_taken,

    // Outputs
    output wire                    stall,        // stall IF and ID stages
    output wire                    flush_if_id,  // flush IF/ID pipeline register
    output wire                    flush_id_ex   // flush ID/EX pipeline register
);

    // Load-use hazard: stall if EX stage has a load whose destination
    // matches a source register needed by the ID stage
    wire load_hazard = ex_mem_read & ex_reg_write &
                      ((id_rs1_used & (id_rs1 == ex_rd)) |
                       (id_rs2_used & (id_rs2 == ex_rd)));

    assign stall      = load_hazard;
    assign flush_if_id = branch_taken;
    assign flush_id_ex = branch_taken | load_hazard;

endmodule

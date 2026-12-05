module forwarding_unit
  import riscv_pkg::*;
(
  // From ID
  input  logic [REG_ADDR_W-1:0] id_rs1_i,
  input  logic [REG_ADDR_W-1:0] id_rs2_i,

  // From EX (previous instruction result)
  input  logic                  ex_reg_we_i,
  input  logic [REG_ADDR_W-1:0] ex_rd_i,
  input  logic [XLEN-1:0]       ex_alu_result_i,

  // Forwarding control & data
  output logic                  forward_rs1_en_o,
  output logic                  forward_rs2_en_o,
  output logic [XLEN-1:0]       forward_rs1_o,
  output logic [XLEN-1:0]       forward_rs2_o
);

  // 2-stage core: ID and EX are the same cycle, so same-cycle forwarding is a
  // combinational loop (rd==rs) AND unnecessary — a dependent instruction reads
  // the regfile one cycle later, after write-back. Disable forwarding.
  assign forward_rs1_en_o = 1'b0;
  assign forward_rs2_en_o = 1'b0;

  assign forward_rs1_o = ex_alu_result_i;
  assign forward_rs2_o = ex_alu_result_i;

endmodule
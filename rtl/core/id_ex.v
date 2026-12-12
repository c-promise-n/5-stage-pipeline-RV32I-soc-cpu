`timescale 1ns / 1ps
`default_nettype none

module id_ex (
    input  wire        clk,
    input  wire        rst,
    input  wire        flush,
    input  wire        stall,

    //ID
    input  wire        id_valid,
    input  wire [31:0] id_pc,
    input  wire [31:0] id_pc_plus4,
    input  wire [31:0] id_rs1_data,
    input  wire [31:0] id_rs2_data,
    input  wire [4:0]  id_rs1_addr,
    input  wire [4:0]  id_rs2_addr,
    input  wire [31:0] id_imm,
    input  wire [4:0]  id_rd,
    input  wire [2:0]  id_funct3,

    input  wire        id_ctrl_reg_write,
    input  wire        id_ctrl_mem_read,
    input  wire        id_ctrl_mem_write,
    input  wire [1:0]  id_ctrl_wb_sel,
    input  wire        id_ctrl_alu_src_a,
    input  wire        id_ctrl_alu_src_b,
    input  wire [3:0]  id_ctrl_alu_ctrl,
    input  wire        id_ctrl_is_branch,
    input  wire [2:0]  id_ctrl_branch_op,
    input  wire        id_ctrl_jump,
    input  wire        id_ctrl_jalr,
    input  wire        id_ctrl_halt,

    //EX
    output reg         id_ex_valid,
    output reg  [31:0] id_ex_pc,
    output reg  [31:0] id_ex_pc_plus4,
    output reg  [31:0] id_ex_rs1_data,
    output reg  [31:0] id_ex_rs2_data,
    output reg  [4:0]  id_ex_rs1_addr,
    output reg  [4:0]  id_ex_rs2_addr,
    output reg  [31:0] id_ex_imm,
    output reg  [4:0]  id_ex_rd,
    output reg  [2:0]  id_ex_funct3,

    output reg         id_ex_ctrl_reg_write,
    output reg         id_ex_ctrl_mem_read,
    output reg         id_ex_ctrl_mem_write,
    output reg  [1:0]  id_ex_ctrl_wb_sel,
    output reg         id_ex_ctrl_alu_src_a,
    output reg         id_ex_ctrl_alu_src_b,
    output reg  [3:0]  id_ex_ctrl_alu_ctrl,
    output reg         id_ex_ctrl_is_branch,
    output reg  [2:0]  id_ex_ctrl_branch_op,
    output reg         id_ex_ctrl_jump,
    output reg         id_ex_ctrl_jalr,
    output reg         id_ex_ctrl_halt
);

    always @(posedge clk) begin
        if (rst) begin
            id_ex_valid            <= 1'b0;
            id_ex_pc               <= 32'd0;
            id_ex_pc_plus4         <= 32'd0;
            id_ex_rs1_data         <= 32'd0;
            id_ex_rs2_data         <= 32'd0;
            id_ex_rs1_addr         <= 5'd0;
            id_ex_rs2_addr         <= 5'd0;
            id_ex_imm              <= 32'd0;
            id_ex_rd               <= 5'd0;
            id_ex_funct3           <= 3'd0;
            id_ex_ctrl_reg_write   <= 1'b0;
            id_ex_ctrl_mem_read    <= 1'b0;
            id_ex_ctrl_mem_write   <= 1'b0;
            id_ex_ctrl_wb_sel      <= 2'd0;
            id_ex_ctrl_alu_src_a   <= 1'b0;
            id_ex_ctrl_alu_src_b   <= 1'b0;
            id_ex_ctrl_alu_ctrl    <= 4'd0;
            id_ex_ctrl_is_branch   <= 1'b0;
            id_ex_ctrl_branch_op   <= 3'd0;
            id_ex_ctrl_jump        <= 1'b0;
            id_ex_ctrl_jalr        <= 1'b0;
            id_ex_ctrl_halt        <= 1'b0;
        end else begin
            //valid：flush > stall > input
            if (flush)       id_ex_valid <= 1'b0;
            else if (stall)  id_ex_valid <= id_ex_valid;
            else             id_ex_valid <= id_valid;

            //ctrl：clear when flush
            if (flush) begin
                id_ex_ctrl_reg_write <= 1'b0;
                id_ex_ctrl_mem_read  <= 1'b0;
                id_ex_ctrl_mem_write <= 1'b0;
                id_ex_ctrl_wb_sel    <= 2'd0;
                id_ex_ctrl_alu_src_a <= 1'b0;
                id_ex_ctrl_alu_src_b <= 1'b0;
                id_ex_ctrl_alu_ctrl  <= 4'd0;
                id_ex_ctrl_is_branch <= 1'b0;
                id_ex_ctrl_branch_op <= 3'd0;
                id_ex_ctrl_jump      <= 1'b0;
                id_ex_ctrl_jalr      <= 1'b0;
                id_ex_ctrl_halt      <= 1'b0;
            end else if (!stall) begin
                id_ex_ctrl_reg_write <= id_ctrl_reg_write;
                id_ex_ctrl_mem_read  <= id_ctrl_mem_read;
                id_ex_ctrl_mem_write <= id_ctrl_mem_write;
                id_ex_ctrl_wb_sel    <= id_ctrl_wb_sel;
                id_ex_ctrl_alu_src_a <= id_ctrl_alu_src_a;
                id_ex_ctrl_alu_src_b <= id_ctrl_alu_src_b;
                id_ex_ctrl_alu_ctrl  <= id_ctrl_alu_ctrl;
                id_ex_ctrl_is_branch <= id_ctrl_is_branch;
                id_ex_ctrl_branch_op <= id_ctrl_branch_op;
                id_ex_ctrl_jump      <= id_ctrl_jump;
                id_ex_ctrl_jalr      <= id_ctrl_jalr;
                id_ex_ctrl_halt      <= id_ctrl_halt;
            end

            // data：froze when stall or flush
            if (!stall && !flush) begin
                id_ex_pc       <= id_pc;
                id_ex_pc_plus4 <= id_pc_plus4;
                id_ex_rs1_data <= id_rs1_data;
                id_ex_rs2_data <= id_rs2_data;
                id_ex_rs1_addr <= id_rs1_addr;
                id_ex_rs2_addr <= id_rs2_addr;
                id_ex_imm      <= id_imm;
                id_ex_rd       <= id_rd;
                id_ex_funct3   <= id_funct3;
            end
        end
    end

endmodule

`default_nettype wire

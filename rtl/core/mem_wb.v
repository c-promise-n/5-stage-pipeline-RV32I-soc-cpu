//=============================================================================
//  File    : mem_wb.v
//  Module  : mem_wb
//  Brief   : MEM/WB 流水线寄存器
//  Author  : 边思源
//  Rev     : 3.0                                          2026-12-15
//-----------------------------------------------------------------------------
//  RAM 数据由 unified_ram 的同步输出寄存器提供。
//  顶层连线：
//    clk/rst/flush/stall 接顶层控制；
//    mem_* 接 mem_stage.mem_*；wb_* 接 wb_stage.wb_*。
//=============================================================================
`timescale 1ns/1ps

module mem_wb (
    input  wire        clk,
    input  wire        rst,
    input  wire        flush,
    input  wire        stall,

    input  wire        mem_valid,
    input  wire [31:0] mem_pc_plus4,
    input  wire [31:0] mem_alu_result,
    input  wire [4:0]  mem_rd,
    input  wire [2:0]  mem_funct3,
    input  wire        mem_reg_write,
    input  wire [1:0]  mem_wb_sel,

    output reg         wb_valid,
    output reg  [31:0] wb_pc_plus4,
    output reg  [31:0] wb_alu_result,
    output reg  [4:0]  wb_rd,
    output reg  [2:0]  wb_funct3,
    output reg         wb_reg_write,
    output reg  [1:0]  wb_sel
);

    always @(posedge clk) begin
        if (rst) begin
            wb_valid      <= 1'b0;
            wb_pc_plus4   <= 32'd0;
            wb_alu_result <= 32'd0;
            wb_rd         <= 5'd0;
            wb_funct3     <= 3'd0;
            wb_reg_write  <= 1'b0;
            wb_sel        <= 2'd0;
        end else begin
            if (flush)
                wb_valid <= 1'b0;
            else if (stall)
                wb_valid <= wb_valid;
            else
                wb_valid <= mem_valid;

            if (flush) begin
                wb_reg_write <= 1'b0;
                wb_sel       <= 2'd0;
            end else if (!stall) begin
                wb_reg_write <= mem_reg_write;
                wb_sel       <= mem_wb_sel;
            end

            if (!stall && !flush) begin
                wb_pc_plus4   <= mem_pc_plus4;
                wb_alu_result <= mem_alu_result;
                wb_rd         <= mem_rd;
                wb_funct3     <= mem_funct3;
            end
        end
    end

endmodule

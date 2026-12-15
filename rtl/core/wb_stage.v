//=============================================================================
//  File    : wb_stage.v
//  Module  : wb_stage
//  Brief   : WB 级：load 扩展 + 写回数据选择
//  Author  : 边思源
//  Rev     : 3.0                                          2026-12-15
//-----------------------------------------------------------------------------
//  load_ext 直接使用 unified_ram 的同步输出寄存器。
//  wb_sel 负责最终选择 ALU / load / PC+4；未映射 load 行为不做处理。
//  顶层连线：
//    wb_* 来自 mem_wb.wb_*；ram_rdata 接 unified_ram.data_rdata；
//    write_en/write_reg/write_data 接 B 组 regfile.write_en/WriteReg/WriteData；
//    write_data 同时接 forward_mux.mem_wb_wdata。
//=============================================================================
`timescale 1ns/1ps

module wb_stage (
    input  wire        wb_valid,
    input  wire [31:0] wb_pc_plus4,
    input  wire [31:0] wb_alu_result,
    input  wire [4:0]  wb_rd,
    input  wire [2:0]  wb_funct3,
    input  wire        wb_reg_write,
    input  wire [1:0]  wb_sel,
    input  wire [31:0] ram_rdata,

    output wire        write_en,
    output wire [4:0]  write_reg,
    output wire [31:0] write_data
);

    wire [31:0] load_data;

    load_ext u_load_ext (
        .mem_rdata (ram_rdata),
        .funct3    (wb_funct3),
        .addr_off  (wb_alu_result[1:0]),
        .load_data (load_data)
    );

    wb_mux u_wb_mux (
        .alu_result (wb_alu_result),
        .mem_data   (load_data),
        .pc_plus4   (wb_pc_plus4),
        .wb_sel     (wb_sel),
        .wb_data    (write_data)
    );

    assign write_en     = wb_valid && wb_reg_write;
    assign write_reg    = wb_rd;

endmodule

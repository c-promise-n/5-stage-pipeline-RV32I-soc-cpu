//=============================================================================
//  File    : wb_mux.v
//  Module  : wb_mux
//  Brief   : 写回数据选择器
//  Author  : 边思源
//  Rev     : 1.0                                          2026-11-23
//-----------------------------------------------------------------------------
//  顶层连线：由 wb_stage 内部例化；
//    alu_result/pc_plus4/wb_sel 来自 mem_wb，mem_data 来自 load_ext.load_data；
//    wb_data 接 wb_stage.write_data。
//-----------------------------------------------------------------------------
//  写回源
//    wb_sel = 00 : alu_result   算术/逻辑/移位/比较/lui/auipc
//    wb_sel = 01 : mem_data     所有 load（LB/LH/LW/LBU/LHU）
//    wb_sel = 10 : pc_plus4     JAL / JALR 的返回地址
//    wb_sel = 11 : 保留，输出 0
//=============================================================================
`timescale 1ns/1ps

module wb_mux (
    input  wire [31:0] alu_result,   // ALU 结果
    input  wire [31:0] mem_data,     // load 读出的数据（已扩展）
    input  wire [31:0] pc_plus4,     // PC + 4
    input  wire [1:0]  wb_sel,       // 写回源选择
    output reg  [31:0] wb_data       // 写回数据
);

    always @(*) begin
        case (wb_sel)
            2'b00:   wb_data = alu_result;
            2'b01:   wb_data = mem_data;
            2'b10:   wb_data = pc_plus4;
            default: wb_data = 32'b0;
        endcase
    end

endmodule

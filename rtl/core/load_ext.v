//=============================================================================
//  File    : load_ext.v
//  Module  : load_ext
//  Brief   : load 数据提取与符号/零扩展（WB 级使用）
//  Author  : 边思源
//  Rev     : 1.0                                          2026-12-15
//-----------------------------------------------------------------------------
//  顶层连线：由 wb_stage 内部例化；
//    mem_rdata 接 unified_ram.data_rdata；funct3/addr_off 来自 mem_wb；
//    load_data 接 wb_mux.mem_data。
//=============================================================================
`timescale 1ns/1ps

module load_ext (
    input  wire [31:0] mem_rdata,
    input  wire [2:0]  funct3,
    input  wire [1:0]  addr_off,
    output reg  [31:0] load_data
);

    wire [31:0] shifted = mem_rdata >> (8 * addr_off);

    always @(*) begin
        case (funct3)
            3'b000:  load_data = {{24{shifted[7]}},  shifted[7:0]};   // LB
            3'b100:  load_data = {24'b0,             shifted[7:0]};   // LBU
            3'b001:  load_data = {{16{shifted[15]}}, shifted[15:0]};  // LH
            3'b101:  load_data = {16'b0,             shifted[15:0]};  // LHU
            3'b010:  load_data = mem_rdata;                           // LW
            default: load_data = 32'b0;
        endcase
    end

endmodule

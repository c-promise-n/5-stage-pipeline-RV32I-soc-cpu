//=============================================================================
//  File    : lsu_addr.v
//  Module  : lsu_addr
//  Brief   : 访存地址/写选通/写数据部分（MEM 级使用）
//  Author  : 边思源
//  Rev     : 1.0                                          2026-12-15
//-----------------------------------------------------------------------------
//  顶层连线：由 mem_stage 内部例化；
//    addr/store_data/funct3 来自 EX/MEM；mem_addr/mem_wstrb/mem_wdata 接 bus。
//=============================================================================
`timescale 1ns/1ps

module lsu_addr (
    input  wire [31:0] addr,
    input  wire [31:0] store_data,
    input  wire [2:0]  funct3,
    output wire [31:0] mem_addr,
    output wire [3:0]  mem_wstrb,
    output wire [31:0] mem_wdata
);

    wire [1:0] off = addr[1:0];

    assign mem_addr = {addr[31:2], 2'b00};

    assign mem_wstrb = (funct3[1:0] == 2'b10) ? 4'b1111           :
                       (funct3[1:0] == 2'b01) ? (4'b0011 << off) :
                                                (4'b0001 << off) ;

    assign mem_wdata = store_data << (8 * off);

endmodule

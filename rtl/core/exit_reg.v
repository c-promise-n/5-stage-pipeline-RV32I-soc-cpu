//=============================================================================
//  File    : exit_reg.v
//  Module  : exit_reg
//  Brief   : 退出寄存器（MMIO），锁存退出码并置退出有效标志
//  Author  : 边思源
//  Rev     : 1.0                                          2026-12-15
//-----------------------------------------------------------------------------
//  写地址 0x8000_2010 时：
//    - 按 wstrb 更新 exit_code 的对应字节
//    - 任一次有效字节写都将 exit_valid 置 1
//    - rst 清空退出状态；同步复位
//
//  顶层连线：
//    clk/rst 接系统时钟/复位；
//    we/wstrb/wdata 接 mem_stage.exit_we/exit_wstrb/exit_wdata；
//    exit_valid/exit_code 接仿真顶层或状态输出。
//=============================================================================
`timescale 1ns/1ps

module exit_reg (
    input  wire        clk,
    input  wire        rst,
    input  wire        we,
    input  wire [3:0]  wstrb,
    input  wire [31:0] wdata,
    output reg         exit_valid,
    output reg  [31:0] exit_code
);

    always @(posedge clk) begin
        if (rst) begin
            exit_valid <= 1'b0;
            exit_code  <= 32'h0000_0000;
        end else if (we && (|wstrb)) begin
            if (wstrb[0]) exit_code[ 7: 0] <= wdata[ 7: 0];
            if (wstrb[1]) exit_code[15: 8] <= wdata[15: 8];
            if (wstrb[2]) exit_code[23:16] <= wdata[23:16];
            if (wstrb[3]) exit_code[31:24] <= wdata[31:24];
            exit_valid <= 1'b1;
        end
    end

endmodule

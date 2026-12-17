//=============================================================================
//  File    : unified_ram.v
//  Module  : unified_ram
//  Brief   : 32 KB 统一 RAM，口 A 取指只读，口 B 数据读写
//  Author  : 边思源
//  Rev     : 1.0                                          2026-12-15
//-----------------------------------------------------------------------------
//  顶层连线：
//    if_addr  <- pc_fetch.pc_o；if_rdata -> if_id.if_inst；
//    data_addr/data_wdata/data_wstrb/data_we <- mem_stage.ram_*；
//    data_rdata -> wb_stage.ram_rdata（同步输出，不能在 MEM 级直接使用）；
//    clk <- 系统时钟。
//=============================================================================
`timescale 1ns/1ps

module unified_ram #(
    parameter integer WORDS     = 8192,   // 8192 字 × 4 = 32 KB
    parameter         INIT_FILE = ""
) (
    input  wire        clk,

    // 口 A：取指，只读
    input  wire [31:0] if_addr,
    output reg  [31:0] if_rdata,

    // 口 B：数据访存，可读写
    input  wire [31:0] data_addr,
    input  wire [31:0] data_wdata,
    input  wire [3:0]  data_wstrb,
    input  wire        data_we,
    output reg  [31:0] data_rdata
);

    reg [31:0] mem [0:WORDS-1];

    // 口 A：同步读
    always @(posedge clk) begin
        if_rdata <= mem[if_addr[14:2]];
    end

    // 口 B：同步读 + 字节写
    always @(posedge clk) begin
        data_rdata <= mem[data_addr[14:2]];

        if (data_we) begin
            if (data_wstrb[0]) mem[data_addr[14:2]][ 7: 0] <= data_wdata[ 7: 0];
            if (data_wstrb[1]) mem[data_addr[14:2]][15: 8] <= data_wdata[15: 8];
            if (data_wstrb[2]) mem[data_addr[14:2]][23:16] <= data_wdata[23:16];
            if (data_wstrb[3]) mem[data_addr[14:2]][31:24] <= data_wdata[31:24];
        end
    end

    // 初始化：仿真开始一次 / 综合成 BRAM 初值
    integer i;
    initial begin
        if (INIT_FILE != "") begin
            $readmemh(INIT_FILE, mem);
        end else begin
            for (i = 0; i < WORDS; i = i + 1)
                mem[i] = 32'h0000_0000;
        end
    end

endmodule

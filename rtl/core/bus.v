//=============================================================================
//  File    : bus.v
//  Module  : bus
//  Brief   : 地址译码与读写请求分发
//  Author  : 边思源
//  Rev     : 3.0                                          2026-12-16
//-----------------------------------------------------------------------------
//  地址映射
//    0x0000_0000 - 0x0000_7FFF   RAM（32 KB）
//    0x8000_0000                  UART TXDATA（写）
//    0x8000_0004                  UART RXDATA（读）
//    0x8000_0008                  UART STATUS（读）
//    0x8000_2010                  退出寄存器（写）
//    其余地址未映射，写丢弃。
//
//  顶层连线：
//    bus 已由 mem_stage 内部例化，顶层无需再例化。
//    单独使用时：addr/wdata/wstrb/we/re 来自访存控制；ram_* 接 unified_ram 数据口 B；
//    uart_* 接 uart_top；uart_re 接 uart_top.bus_re；uart_rdata 来自 uart_top.rdata；
//    exit_* 接 exit_reg。
//=============================================================================
`timescale 1ns/1ps
`include "../core/defines.vh"

module bus (
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    input  wire [3:0]  wstrb,
    input  wire        we,
    input  wire        re,

    output wire [31:0] ram_addr,
    output wire [31:0] ram_wdata,
    output wire [3:0]  ram_wstrb,
    output wire        ram_we,

    output wire [31:0] uart_addr,
    output wire [31:0] uart_wdata,
    output wire [3:0]  uart_wstrb,
    output wire        uart_we,
    output wire        uart_re,

    output wire        exit_we,
    output wire [3:0]  exit_wstrb,
    output wire [31:0] exit_wdata
);

    localparam [31:0] RAM_MASK  = 32'hFFFF_8000;
    localparam [31:0] EXIT_ADDR = 32'h8000_2010;

    wire sel_ram  = ((addr & RAM_MASK) == 32'h0000_0000);
    wire sel_uart = (addr == `MMIO_ADDR_UART_TXDATA) ||
                    (addr == `MMIO_ADDR_UART_RXDATA) ||
                    (addr == `MMIO_ADDR_UART_STATUS);
    wire sel_exit = (addr == EXIT_ADDR);

    assign ram_addr  = {addr[31:2], 2'b00};
    assign ram_wdata = wdata;
    assign ram_wstrb = wstrb;
    assign ram_we    = we && sel_ram;

    assign uart_addr  = addr;
    assign uart_wdata = wdata;
    assign uart_wstrb = wstrb;
    assign uart_we    = we && sel_uart;
    assign uart_re    = re && sel_uart;

    assign exit_wdata = wdata;
    assign exit_wstrb = wstrb;
    assign exit_we    = we && sel_exit;

endmodule

//=============================================================================
//  File    : mem_stage.v
//  Module  : mem_stage
//  Brief   : MEM 级（访问地址生成 + 总线译码 + 请求握手）
//  Author  : 边思源
//  Rev     : 5.0                                          2026-12-16
//-----------------------------------------------------------------------------
//  unified_ram 由顶层例化。
//
//  顶层连线：
//    clk/rst 接系统时钟/复位；
//    EX/MEM（B 组 ex_mem）-> mem_stage：
//      ex_mem_valid -> valid；ex_mem_pc_plus4 -> pc_plus4；
//      ex_mem_alu_result -> alu_result；ex_mem_store_data -> store_data；
//      ex_mem_rd -> rd；ex_mem_funct3 -> funct3；
//      ex_mem_ctrl_reg_write -> reg_write；ex_mem_ctrl_mem_read -> mem_read；
//      ex_mem_ctrl_mem_write -> mem_write；ex_mem_ctrl_wb_sel -> wb_sel
//    mem_stage -> mem_wb：mem_valid/mem_pc_plus4/mem_alu_result/mem_rd/
//      mem_funct3/mem_reg_write/mem_wb_sel/mem_from_uart/mem_uart_rdata
//    ram_* -> unified_ram 数据口 B；uart_* -> uart_top（uart_re 接 uart_top.bus_re，
//    uart_rdata <- uart_top.rdata）；exit_* -> exit_reg。
//    mem_stall -> 顶层 PC/流水线 stall（RAM 读请求周期拉高、数据有效周期拉低；
//    UART TX 写且 tx_busy=1、wstrb=4'b0001 时拉高）。
//=============================================================================
`timescale 1ns/1ps

module mem_stage (
    input  wire clk,
    input  wire rst,

    // 来自 EX/MEM 寄存器
    input  wire        valid,
    input  wire [31:0] pc_plus4,
    input  wire [31:0] alu_result,
    input  wire [31:0] store_data,
    input  wire [4:0]  rd,
    input  wire [2:0]  funct3,
    input  wire        reg_write,
    input  wire        mem_read,
    input  wire        mem_write,
    input  wire [1:0]  wb_sel,

    // 统一 RAM 数据口 B（写/地址）
    output wire [31:0] ram_addr,
    output wire [31:0] ram_wdata,
    output wire [3:0]  ram_wstrb,
    output wire        ram_we,

    // UART 读写口
    output wire [31:0] uart_addr,
    output wire [31:0] uart_wdata,
    output wire [3:0]  uart_wstrb,
    output wire        uart_we,
    output wire        uart_re,
    input  wire [31:0] uart_rdata,

    // 退出寄存器
    output wire        exit_we,
    output wire [3:0]  exit_wstrb,
    output wire [31:0] exit_wdata,

    // 送往 MEM/WB 寄存器
    output wire        mem_valid,
    output wire [31:0] mem_pc_plus4,
    output wire [31:0] mem_alu_result,
    output wire [4:0]  mem_rd,
    output wire [2:0]  mem_funct3,
    output wire        mem_reg_write,
    output wire [1:0]  mem_wb_sel,
    output wire        mem_from_uart,
    output wire [31:0] mem_uart_rdata,

    output wire mem_stall
);

    wire [31:0] addr;
    wire [31:0] wdata;
    wire [3:0]  wstrb;
    wire bus_we = valid && mem_write;
    wire bus_re = valid && mem_read;
    wire ram_sel;
    wire ram_read_req = bus_re && ram_sel;

    lsu_addr u_lsu_addr (
        .addr       (alu_result),
        .store_data (store_data),
        .funct3     (funct3),
        .mem_addr   (addr),
        .mem_wstrb  (wstrb),
        .mem_wdata  (wdata)
    );

    bus u_bus (
        .addr       (addr),
        .wdata      (wdata),
        .wstrb      (wstrb),
        .we         (bus_we),
        .re         (bus_re),
        .ram_addr   (ram_addr),
        .ram_wdata  (ram_wdata),
        .ram_wstrb  (ram_wstrb),
        .ram_we     (ram_we),
        .ram_sel    (ram_sel),
        .uart_addr  (uart_addr),
        .uart_wdata (uart_wdata),
        .uart_wstrb (uart_wstrb),
        .uart_we    (uart_we),
        .uart_re    (uart_re),
        .exit_we    (exit_we),
        .exit_wstrb (exit_wstrb),
        .exit_wdata (exit_wdata)
    );
    
    //读等待
    reg  ram_read_wait;

    always @(posedge clk) begin
        if (rst)
            ram_read_wait <= 1'b0;
        else if (ram_read_req && !ram_read_wait)
            ram_read_wait <= 1'b1;
        else if (ram_read_wait)
            ram_read_wait <= 1'b0;
    end

    wire uart_tx_busy = uart_we &&
                    (uart_addr == 32'h8000_0000) &&
                    uart_rdata[0];

    assign mem_stall = (ram_read_req && !ram_read_wait) || (uart_tx_busy && (uart_wstrb == 4'b0001));


    assign mem_valid      = valid;
    assign mem_pc_plus4   = pc_plus4;
    assign mem_alu_result = alu_result;
    assign mem_rd         = rd;
    assign mem_funct3     = funct3;
    assign mem_reg_write  = valid && reg_write;
    assign mem_wb_sel     = wb_sel;
    assign mem_from_uart  = uart_re;
    assign mem_uart_rdata = uart_rdata;

endmodule

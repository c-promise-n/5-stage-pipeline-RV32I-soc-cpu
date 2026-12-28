`timescale 1ns/1ps
//////////////////////////////////////////////////////////////////////////////////
// Engineer: Pinfeng_Song
// 
// Create Date: 2026/12/09 10:36
// Design Name: uart_top module
// Module Name: uart_top
// Project Name: digital-logic-homework
// Description: 
// UART 顶层，连接总线寄存器、发送器、接收器和 RX FIFO
//
// Dependencies: uart_reg.v, uart_tx.v, uart_rx.v, uart_fifo.v, uart_baud_gen.v
// 
// Additional Comments:
// 地址映射：TXDATA=0x8000_0000，RXDATA=0x8000_0004，STATUS=0x8000_0008
// TX 波特率及 RX 采样波特率共用 BAUD_RATE 参数
// 默认传入时钟频率为100MHz，如不一致需要更改uart_baud_gen中的参数
//////////////////////////////////////////////////////////////////////////////////

module uart_top (
    input clk_100MHz,
    input rst,
    input rx_i,

    input [31:0] addr,
    input [31:0] wdata,
    input [3:0] strb,
    input bus_we,
    input bus_re,
    output [31:0] rdata,
    output invalid_addr,    //if addr is not 0x8000_0000 or 0x8000_0004, active
    output invalid_strb,

    output tx_o
);
    parameter BAUD_RATE = 115200;

    localparam [31:0] UART_RXDATA_ADDR = 32'h8000_0004;
    localparam [3:0] UART_BYTE_STRB = 4'b0001;

    wire tx_busy;
    wire tx_valid_pulse;
    wire[7:0] tx_data;
    wire rx_valid_pulse;
    wire [7:0] rx_received_data;
    wire [7:0] rx_fifo_data;
    wire rx_fifo_full;
    wire rx_fifo_empty;
    wire [4:0] rx_fifo_count;
    wire rx_fifo_pop;
    assign rx_fifo_pop = !rst && bus_re && (addr == UART_RXDATA_ADDR) && (strb == UART_BYTE_STRB);

    uart_rx #(
        .BAUD_RATE(BAUD_RATE)
    ) U_RX (
        .clk_100MHz(clk_100MHz),
        .rst(rst),
        .rx_i(rx_i),
        .rx_data(rx_received_data),
        .rx_valid_pulse(rx_valid_pulse)
    );

    uart_fifo U_RX_FIFO (
        .clk(clk_100MHz),
        .rst(rst),
        .pop(rx_fifo_pop),
        .push(rx_valid_pulse),
        .push_data(rx_received_data),
        .pop_data(rx_fifo_data),
        .fifo_count(rx_fifo_count),
        .fifo_full(rx_fifo_full),
        .fifo_empty(rx_fifo_empty)
    );

    uart_reg U1 (
        .clk(clk_100MHz),
        .rst(rst),
        .addr(addr),
        .wdata(wdata),
        .strb(strb),
        .bus_we(bus_we),
        .bus_re(bus_re),
        .rdata(rdata),
        .invalid_addr(invalid_addr),
        .invalid_strb(invalid_strb),

        .fifo_full(rx_fifo_full),
        .fifo_empty(rx_fifo_empty),
        .tx_busy(tx_busy),
        .rx_data(rx_fifo_data),
        .tx_valid_pulse(tx_valid_pulse),
        .tx_data(tx_data)
    );

    uart_tx 
    #(
        .BAUD_RATE(BAUD_RATE)
    ) U2(
        .clk_100MHz(clk_100MHz),
        .rst(rst),
        .tx_data(tx_data),
        .tx_valid_pulse(tx_valid_pulse),
        .tx_o(tx_o),
        .tx_busy(tx_busy)
    );


endmodule
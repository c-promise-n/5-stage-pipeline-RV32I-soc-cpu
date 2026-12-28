`timescale 1ns/1ps
//////////////////////////////////////////////////////////////////////////////////
// Engineer: Pinfeng_Song
// 
// Create Date: 2026/12/09 10:36
// Design Name: uart_reg module for uart top
// Module Name: uart_reg
// Project Name: digital-logic-homework
// Description: 
// uart top模块的子模块，为uart_tx模块提供uart_tx_valid等信号.
// uart与数据总线的接口模块
//
// Dependencies: 
// 
// Revision:
// - Revision 0.0.1: 2026/12/9
//      - （输出）状态寄存器反应当前uart的状态，目前只实现tx有关部分：
//          rdata[0]:TX_BUSY, 1'b1 busy, 1'b0 avaiable
//          其余位默认置0
//      - 写入请求后， tx_valid_pulse和tx_busy 在下一个时钟沿才会改变，
//          所以刚接受请求后的一个周期内状态读数可能仍显示为忙【注意此时序问题！】
// - Revision 0.0.2: 2026/12/28
//      - 新增UART RX数据读接口：地址为0x8000_0004且strb为0001时，返回rx_data低8位；
//          其余位默认置0
//      - 扩展状态寄存器：地址为0x8000_0008时，rdata[0]为tx_busy，rdata[1]为
//          fifo_empty，rdata[2]为fifo_full，其余位默认置0
//
// Additional Comments:
// 当地址不为0x8000_0000 or 0x8000_0004时，不输出tx，同时invalid_addr变为1
// 当strb不为0001时，不输出tx，invalid_strb为1
// 
//////////////////////////////////////////////////////////////////////////////////
`include "../core/defines.vh"
module uart_reg (
    input clk,
    input rst,

    // bus
    input [31:0] addr,
    input [31:0] wdata,
    input [3:0] strb,
    input bus_we,
    input bus_re,
    output reg [31:0] rdata,
    output invalid_addr,    //if addr is not 0x8000_0000 or 0x8000_0004 or 0x8000_0008, active
    output invalid_strb,

    // uart_tx
    input fifo_full,
    input fifo_empty,
    input tx_busy,          //tx_busy signal from uart_tx
    input [7:0] rx_data,
    output reg tx_valid_pulse,
    output [7:0] tx_data
);

assign invalid_addr = (bus_we | bus_re) & (!(addr == `MMIO_ADDR_UART_TXDATA | addr == `MMIO_ADDR_UART_RXDATA | addr == `MMIO_ADDR_UART_STATUS));
assign invalid_strb = (bus_we & addr == `MMIO_ADDR_UART_TXDATA & (!(strb == 4'b0001))) | (bus_re & addr == `MMIO_ADDR_UART_RXDATA & (!(strb == 4'b0001))) | (bus_re & addr == `MMIO_ADDR_UART_STATUS & (!(strb == 4'b0001)));

// uart tx reg
reg [7:0] tx_data_reg;
always @(posedge clk) begin
    if (rst) begin
        tx_data_reg <= 8'b1111_1111;
        tx_valid_pulse <= 1'b0;
    end
    else if (bus_we & addr == `MMIO_ADDR_UART_TXDATA & strb == 4'b0001 & !tx_busy) begin
        tx_data_reg <= wdata[7:0];
        tx_valid_pulse <= 1'b1;
    end
    else
        tx_valid_pulse <= 1'b0;
end
assign tx_data = tx_data_reg;



// uart state reg
// 由于busy本身就是一个寄存器，并且已经在uart_tx中打了一拍延时，此处不要需要再加一层触发器
always @(*) begin
    if (rst)
        rdata = 32'b0;
    else if (bus_re & addr == `MMIO_ADDR_UART_RXDATA & strb == 4'b0001)
        rdata = {24'b0, rx_data};
    else
        rdata = {29'b0, fifo_full, fifo_empty, tx_busy};
end

endmodule
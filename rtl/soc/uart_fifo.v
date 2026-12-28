`timescale 1ns/1ps
//////////////////////////////////////////////////////////////////////////////////
// Engineer: Pinfeng_Song
// 
// Create Date: 2026/12/25 17：28
// Design Name: uart_fifo module
// Module Name: uart_fifo
// Project Name: digital-logic-homework
// Description: 
// 
//
// Dependencies:
// 
// Revision:
// - Revision 0.0.1: 2026/12/25
//      - 默认深度16，如需改动需要同时更改fifo_count的位宽
//      - 在pop后的第一个时钟周期，pop_data就已经是稳定有效的输出，top层不需要考虑晚一拍的延时问题
//      - 如果pop时fifo为空，pop_data保持不变；如果push时fifo满，push_data丢弃
//      - reset时fifo_count清零，fifo_full置0，fifo_empty置1；数据为不定值，不可访问。
//
// Additional Comments:
//
//////////////////////////////////////////////////////////////////////////////////

module uart_fifo (
    input clk,
    input rst,

    input pop,
    input push,
    input [7:0] push_data,
    output [7:0] pop_data,

    output reg [4:0] fifo_count,
    output fifo_full,
    output fifo_empty
);
    
localparam FIFO_DEPTH = 16;


reg [7:0] fifo_mem [FIFO_DEPTH-1:0];

reg [3:0] push_ptr_next;    // this period stores next addr of push
reg [3:0] pop_ptr;
assign pop_data = fifo_mem[pop_ptr];

wire push_ok;
wire pop_ok;
assign push_ok = (push & !fifo_full) | (push & pop & fifo_full);
assign pop_ok = (pop & !fifo_empty);

always @(posedge clk) begin
    if (rst) begin
        fifo_count <= 5'b0;
        push_ptr_next <= 3'b0;
        pop_ptr <= 3'b0;
    end
    else begin
        if (push_ok) begin
            fifo_mem[push_ptr_next] <= push_data;
            push_ptr_next <= push_ptr_next + 1'b1;
        end

        if (pop_ok) begin
            pop_ptr <= pop_ptr + 1'b1;
        end

        case ({push_ok, pop_ok})
            2'b10: fifo_count <= fifo_count + 1'b1;
            2'b01: fifo_count <= fifo_count - 1'b1;
            default: fifo_count <= fifo_count;
        endcase
    end
end

    assign fifo_full = (fifo_count == FIFO_DEPTH);
    assign fifo_empty = (fifo_count == 5'b0);

endmodule
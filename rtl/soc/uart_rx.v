`timescale 1ns/1ps
//////////////////////////////////////////////////////////////////////////////////
// Engineer: Pinfeng_Song
// 
// Create Date: 2026/12/25 17：38
// Design Name: uart_rx module
// Module Name: uart_rx
// Project Name: digital-logic-homework
// Description: 
// 负责uart接收数据的模块，采样rx_i信号，并在接收完成后输出rx_data和rx_valid_pulse
//
// Dependencies:
// 
// Revision:
// - Revision 0.0.1: 2026/12/25
//      - 完全移植自己原有的工程文件，默认波特率115200，时钟频率100MHz
// Additional Comments:
//  
//////////////////////////////////////////////////////////////////////////////////
module uart_rx #(
    parameter BAUD_RATE = 115200
)
(
    input clk_100MHz,
    input rst,
    input rx_i,                 // uart data in
    //r3, r2, r1, r0, g3, g2, g1, g0, b3, b2, b1, b0,...
    output reg [7:0] rx_data,       // sampled data per Byte
    //[a3, a2, a1, a0, b3, b2, b1, b0]
    output reg  rx_valid_pulse             // rx finished pulse
);

// rx begin signal negedge detact
wire negedge_pulse;
reg boud_refresh;
uart_negedge_detact U1 (
    .clk_100MHz(clk_100MHz),
    .rst(rst),
    .rx_i(rx_i),
    .negedge_pulse(negedge_pulse)
);

// half boud signal generate
wire half_boud_tick;
uart_boud_gen 
#(
    .BAUD_RATE(BAUD_RATE)
)U2(
    .clk_100MHz(clk_100MHz),
    .rst(rst),
    .phase_refresh(boud_refresh),
    .half_boud_tick(half_boud_tick)
);

// sampling process
// sampling in center of every bit
// do NOT sample at the edge of each bit
localparam IDLE = 2'b00;
localparam START = 2'b01;
localparam DATA = 2'b11;
localparam STOP = 2'b10;

reg [1:0] state;
reg [2:0] bit_index;
reg flag;
always @(posedge clk_100MHz) begin
    if (rst) begin
        state <= IDLE;
        flag <= 1'b0;
        bit_index <= 3'd0;
        rx_data <= 8'b0;
        rx_valid_pulse <= 1'b0;
        boud_refresh <= 1'b0;
    end
    else begin
        case (state)
        IDLE: begin
            rx_valid_pulse <= 1'b0;
            if (negedge_pulse) begin        //if receive start signal, turn to START state
                state <= START;
                flag <= 1'b1;
                boud_refresh <= 1'b1;       //need to refresh NCO and start counting
            end
            else begin
                state <= IDLE;
            end
        end

        START: begin
            boud_refresh <= 1'b0;       //make sure do not refresh all the time
            if(half_boud_tick & flag == 1'b1) begin        //only sampling when it's half boud
                if (rx_i == 1'b0) begin     //if rx is still 0 in the middle of start bit, we say it's a real start point
                    state <= DATA;
                    flag <= 1'b0;
                    bit_index <= 3'd0;
                end
                else 
                    state <= IDLE;          //if rx is not 0 in the middle of start bit, return to idle state and not to start sampling
            end
        end
        
        DATA: begin
            if (half_boud_tick) begin
                if (flag == 1'b1) begin     //if flag = 1,tick is in the middle of bit,  enable sampling
                    flag <= 1'b0;
                    rx_data[bit_index] <= rx_i;
                    if (bit_index == 3'd7)begin //if all bits are sampled, jump to STOP state
                        state <= STOP;
                    end
                    else begin
                        bit_index <= bit_index + 3'd1;
                    end
                end
                else begin                  //if tick is not in the middle of bit, do nothing
                    flag <= 1'b1;
                end
            end
        end

        STOP: begin
            if (half_boud_tick) begin
                if (flag == 1'b1) begin
                    flag <= 1'b0;
                    state <= IDLE;
                    if (rx_i == 1'b1)begin   //stop bit == 1, valied
                        rx_valid_pulse <= 1'b1;
                    end
                    else begin
                        rx_valid_pulse <= 1'b0;
                    end
                end
                else
                    flag <= 1'b1;
            end
            else 
                rx_valid_pulse <= 1'b0;
        end
        endcase
    end
end
endmodule
 
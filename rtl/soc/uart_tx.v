`timescale 1ns/1ps
//////////////////////////////////////////////////////////////////////////////////
// Engineer: Pinfeng_Song
// 
// Create Date: 2026/12/09 9:11
// Design Name: uart tx module for uart top
// Module Name: uart_tx
// Project Name: digital-logic-homework
// Description: 
// uart top模块的子模块
//
// Dependencies: uart_baud_gen.v
// 
// Revision:
// - Revision 0.0.1: 2026/12/9
//      实现uart发送功能，需要接收uart_reg发来的信号（在uart_top中连接）
//      tx_busy在STOP后延迟一拍归零，防止在STOP阶段传入数据
// Additional Comments:
//  采用LSB First顺序，需要pc软件侧注意!
//  默认波特率为921600，通过更改BAUD_RATE参数来修改
//////////////////////////////////////////////////////////////////////////////////


module uart_tx 
#(
    parameter BAUD_RATE = 921_600
)
(
    input clk_100MHz,
    input rst,
    input [7:0] tx_data,    //keep active when tx_valid_pulse is active
    input tx_valid_pulse,   //a pulse to tell tx to start, active high
    output reg tx_o,
    output reg tx_busy      //active high
);
    
    wire half_baud_tick;
    uart_boud_gen                  //generate half baud tick
    #(
        .BAUD_RATE(BAUD_RATE)
    )U2(
        .clk_100MHz(clk_100MHz),
        .rst(rst),
        .phase_refresh(tx_valid_pulse),
        .half_boud_tick(half_baud_tick)
    );

    localparam IDLE  = 2'b00;
    localparam START = 2'b01;
    localparam DATA = 2'b11;
    localparam STOP = 2'b10;

    reg [1:0] state;
    reg [2:0] cnt;
    reg flag;
    reg [7:0] tx_data_reg;
    always @(posedge clk_100MHz) begin
        if (rst) begin
            state <= IDLE;
            flag <= 1'b0;
            cnt <= 3'b0;
            tx_busy <= 1'b0;
            tx_o <= 1'b1;
            tx_data_reg <= 8'b1111_1111;

        end
        else if (tx_valid_pulse) begin
            state <= START;
            flag <= 1'b0;
            cnt <= 3'b0;
            tx_busy <= 1'b1;
            tx_o <= 1'b1;
            tx_data_reg <= tx_data;
        end
        else if (half_baud_tick) begin
            flag <= ~flag;
            if(flag == 1'b0) begin
                case (state)
                IDLE: begin
                    state <= IDLE;
                    cnt <= 3'b0;
                    tx_busy <= 1'b0;
                    tx_o <= 1'b1;
                    tx_data_reg <= 8'b1111_1111;
                end
                START: begin
                    state <= DATA;
                    cnt <= 3'b0;
                    tx_busy <= 1'b1;
                    tx_o <= 1'b0;
                end
                DATA: begin
                    if (cnt != 3'd7) begin
                        cnt <= cnt + 1;
                        tx_busy <= 1'b1;
                        tx_o <= tx_data_reg[0];
                        tx_data_reg <={1'b1, tx_data_reg[7:1]};
                    end
                    else begin
                        state <= STOP;
                        cnt <= 3'b0;
                        tx_busy <= 1'b1;
                        tx_o <= tx_data_reg[0];
                        tx_data_reg <= 8'b1111_1111;
                    end
                end
                STOP: begin
                    state <= IDLE;
                    tx_busy <= 1'b1;
                    tx_o <= 1'b1;
                end
                default: begin
                    state <= IDLE;
                    tx_busy <= 1'b1;
                    tx_o <= 1'b1;
                end
                endcase
            end
        end
    end
endmodule


/*旧版代码，弃用
    reg [4:0] cnt;
    reg flag;       //a flag to delay 1 baud paulse for tx_busy return 0
    reg [7:0] tx_data_reg;
    always @(posedge clk_100MHz) begin
        if (rst) begin
            cnt <= 5'b0;
            tx_o <= 1'b1;
            tx_busy <= 1'b0;
            tx_data_reg <= 8'b1111_1111;
        end
            
        if (tx_valid_pulse) begin
            cnt <= 5'b0;
            tx_o <= 1'b0;
            tx_busy <= 1'b1;
            tx_data_reg <= tx_data;
        end
        if (half_baud_tick) begin
            if (cnt >= 5'd0 & cnt <= 5'd1) begin
                cnt <= cnt + 5'd1;
                tx_busy <= 1'b1;
            end
            else if (cnt >= 5'd2 & cnt <= 5'd17) begin
                cnt <= cnt + 5'd1;
                tx_busy <= 1'b1;
                
                if (cnt[0] == 1'b0)begin
                tx_o <= tx_data_reg[0];
                tx_data_reg <= {1'b1, tx_data_reg[7:1]};
                end
            end
            else if(cnt == 5'd18) begin
                flag <= 1'b1;
                tx_busy <= 1'b1;
                tx_o <= 1'b1;
                cnt <= 5'b0;
            end
            
            else if (flag <= 1'b1) begin
                flag <= 1'b0;
                tx_busy <= 1'b0;
                tx_o <= 1'b1;
                cnt <= 5'b0;
                tx_data_reg <= 8'b1111_1111;
            end
        end
    end

endmodule*/
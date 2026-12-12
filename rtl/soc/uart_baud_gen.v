`timescale 1ns/1ps
// a module to generate half boud signal
// basically it's a NCO
// phase_refresh must be connected to negedge detact signal
module uart_boud_gen
#(
    parameter CLK_FREQ = 100_000_000,
    parameter BAUD_RATE = 921_600
)(
    input clk_100MHz,
    input rst,
    input phase_refresh,    //refresh phase to 0 every new start signal
    output half_boud_tick
    );

    localparam [31:0] PHASE_INC =(64'd2 * BAUD_RATE * 64'd4294967296 + CLK_FREQ / 2) / CLK_FREQ;
    // INC for NCO, INC = [2*f_boud*2^N / f_clk], N means total bitswidth of counter
    // "+CLK_FREQ/2" is for round off

    reg [31:0] acc;        //32 bit phase acc for NCO, align with INC calculate
    wire [32:0] sum;
    assign sum = {1'b0, acc} + {1'b0, PHASE_INC};
    always @(posedge clk_100MHz) begin
        if (phase_refresh | rst) 
            acc <= 32'b0;
        else 
            acc <= sum[31:0];
    end

    assign half_boud_tick = sum[32]; 
endmodule

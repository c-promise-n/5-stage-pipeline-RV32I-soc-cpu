`timescale 1ns/1ps
module if_id(
    input wire if_valid,
    input wire [31:0]if_pc,
    input wire [31:0]if_pc_plus4,
    input wire [31:0]if_inst,
    input wire clk,
    input wire rst,//synchronous reset
    input wire flush,
    input wire stall,
    output reg [31:0]if_id_pc,
    output reg [31:0]if_id_pc_plus4,
    output wire [31:0]if_id_inst,
    output reg if_id_valid

);
reg if_id_inst_held;
reg [31:0] if_id_inst_hold;
assign  if_id_inst   =  if_id_valid ? (if_id_inst_held ? if_id_inst_hold :if_inst) : 32'h0000_0013;
always@(posedge clk)begin
    if(rst)begin
        if_id_valid     <=  1'b0;
        if_id_pc        <=  32'b0;
        if_id_pc_plus4  <=  32'b0;
        if_id_inst_held <=  1'b0;
        if_id_inst_hold <=  32'b0;
    end else begin
        //valid：flush > stall > input
        if(flush)       if_id_valid <=  1'b0;
        else if(stall)  if_id_valid <=  if_id_valid;
        else            if_id_valid <=  if_valid;

        //instruction
        if(flush || !stall)       if_id_inst_held  <=  1'b0;
        else if(stall && !if_id_inst_held && if_id_valid)begin
            if_id_inst_held  <= 1'b1;
            if_id_inst_hold  <= if_inst;
        end
        // data：froze when stall or flush
        if(!stall && !flush)begin
        if_id_pc        <=  if_pc;
        if_id_pc_plus4  <=  if_pc_plus4;
        end
    end
end
endmodule

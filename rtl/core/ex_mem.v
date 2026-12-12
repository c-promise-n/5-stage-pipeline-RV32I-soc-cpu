`timescale 1ns / 1ps
`default_nettype none

module ex_mem (
    input  wire        clk,
    input  wire        rst,
    input  wire        flush,
    input  wire        stall,

    //EX
    input  wire        ex_valid,
    input  wire [31:0] ex_pc,
    input  wire [31:0] ex_pc_plus4,
    input  wire [31:0] ex_alu_result,
    input  wire [31:0] ex_store_data,
    input  wire [4:0]  ex_rd,
    input  wire [2:0]  ex_funct3,

    input  wire        ex_ctrl_reg_write,
    input  wire        ex_ctrl_mem_read,
    input  wire        ex_ctrl_mem_write,
    input  wire [1:0]  ex_ctrl_wb_sel,
    input  wire        ex_ctrl_halt,

    //MEM
    output reg         ex_mem_valid,
    output reg  [31:0] ex_mem_pc,
    output reg  [31:0] ex_mem_pc_plus4,
    output reg  [31:0] ex_mem_alu_result,
    output reg  [31:0] ex_mem_store_data,
    output reg  [4:0]  ex_mem_rd,
    output reg  [2:0]  ex_mem_funct3,

    output reg         ex_mem_ctrl_reg_write,
    output reg         ex_mem_ctrl_mem_read,
    output reg         ex_mem_ctrl_mem_write,
    output reg  [1:0]  ex_mem_ctrl_wb_sel,
    output reg         ex_mem_ctrl_halt
);

    always @(posedge clk) begin
        if (rst) begin
            ex_mem_valid            <= 1'b0;
            ex_mem_pc               <= 32'd0;
            ex_mem_pc_plus4         <= 32'd0;
            ex_mem_alu_result       <= 32'd0;
            ex_mem_store_data       <= 32'd0;
            ex_mem_rd               <= 5'd0;
            ex_mem_funct3           <= 3'd0;
            ex_mem_ctrl_reg_write   <= 1'b0;
            ex_mem_ctrl_mem_read    <= 1'b0;
            ex_mem_ctrl_mem_write   <= 1'b0;
            ex_mem_ctrl_wb_sel      <= 2'd0;
            ex_mem_ctrl_halt        <= 1'b0;
        end else begin
            //valid：flush > stall > input
            if (flush)       ex_mem_valid <= 1'b0;
            else if (stall)  ex_mem_valid <= ex_mem_valid;
            else             ex_mem_valid <= ex_valid;

            //ctrl：clear when flush
            if (flush) begin
                ex_mem_ctrl_reg_write <= 1'b0;
                ex_mem_ctrl_mem_read  <= 1'b0;
                ex_mem_ctrl_mem_write <= 1'b0;
                ex_mem_ctrl_wb_sel    <= 2'd0;
                ex_mem_ctrl_halt      <= 1'b0;
            end else if (!stall) begin
                ex_mem_ctrl_reg_write <= ex_ctrl_reg_write;
                ex_mem_ctrl_mem_read  <= ex_ctrl_mem_read;
                ex_mem_ctrl_mem_write <= ex_ctrl_mem_write;
                ex_mem_ctrl_wb_sel    <= ex_ctrl_wb_sel;
                ex_mem_ctrl_halt      <= ex_ctrl_halt;
            end

            // data：froze when stall or flush
            if (!stall && !flush) begin
                ex_mem_pc         <= ex_pc;
                ex_mem_pc_plus4   <= ex_pc_plus4;
                ex_mem_alu_result <= ex_alu_result;
                ex_mem_store_data <= ex_store_data;
                ex_mem_rd         <= ex_rd;
                ex_mem_funct3     <= ex_funct3;
            end
        end
    end

endmodule

`default_nettype wire

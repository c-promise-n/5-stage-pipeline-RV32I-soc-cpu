`timescale 1ns/1ps
`include "defines.vh"
module forward_id(
input wire clk,
input wire rst_n,
input wire stall,
//current id instructions
input wire [4:0] id_rs1_addr,
input wire [4:0] id_rs2_addr,

//current ex
input wire [4:0] id_ex_rd,
input wire       id_ex_valid,
input wire       id_ex_ctrl_reg_write,
input wire       id_ex_ctrl_mem_read,

//current mem
input wire [4:0] ex_mem_rd,
input wire       ex_mem_valid,
input wire       ex_mem_ctrl_reg_write,
input wire       ex_mem_ctrl_mem_read,

output reg [1:0] forward_rs1,
output reg [1:0] forward_rs2,
output reg [1:0] forward_store
);
    wire ex_mem_ok= id_ex_valid && id_ex_ctrl_reg_write
                    &&!id_ex_ctrl_mem_read && (id_ex_rd !=5'b0);

    wire wb_ok= ex_mem_valid && ex_mem_ctrl_reg_write
                    && !ex_mem_ctrl_mem_read && (ex_mem_rd !=5'b0);
    wire ex_hit_rs1 = ex_mem_ok && (id_rs1_addr == id_ex_rd);
    wire ex_hit_rs2 = ex_mem_ok && (id_rs2_addr == id_ex_rd);
    wire wb_hit_rs1 = wb_ok && (id_rs1_addr == ex_mem_rd);
    wire wb_hit_rs2 = wb_ok && (id_rs2_addr == ex_mem_rd);

    wire [1:0] next_rs1 = ex_hit_rs1 ? `FWD_EX_MEM :
                          wb_hit_rs1 ? `FWD_MEM_WB : `FWD_NONE;
    wire [1:0] next_rs2 = ex_hit_rs2 ? `FWD_EX_MEM :
                          wb_hit_rs2 ? `FWD_MEM_WB : `FWD_NONE;
    always @(posedge clk) begin
        if (rst) begin
            forward_rs1   <= `FWD_NONE;
            forward_rs2   <= `FWD_NONE;
            forward_store <= `FWD_NONE;
        end else if (!stall) begin
            forward_rs1   <= next_rs1;
            forward_rs2   <= next_rs2;
            forward_store <= next_rs2;
        end
    end
endmodule

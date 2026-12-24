`timescale 1ns/1ps
`include "defines.vh"
module forward(
input wire [4:0] ex_mem_rd,
input wire [4:0] wb_rd,
input wire [4:0] id_ex_rs1_addr,
input wire [4:0] id_ex_rs2_addr,
input wire       ex_mem_ctrl_reg_write,
input wire       ex_mem_ctrl_mem_read,
input wire       wb_en,
input wire       wb_is_load,
output reg [1:0] forward_rs1,
output reg [1:0] forward_rs2,
output reg [1:0] forward_store
);
    always@(*)begin

        if((id_ex_rs1_addr==ex_mem_rd)
            && ex_mem_ctrl_reg_write && !ex_mem_ctrl_mem_read
            &&(ex_mem_rd!=5'd0))begin
                forward_rs1 = `FWD_EX_MEM;
        end else if((id_ex_rs1_addr == wb_rd) &&
             wb_en && !wb_is_load && (wb_rd != 5'd0))begin
                forward_rs1=`FWD_MEM_WB;
        end else begin
                forward_rs1=`FWD_NONE;
        end

        if((id_ex_rs2_addr==ex_mem_rd)
            && ex_mem_ctrl_reg_write && !ex_mem_ctrl_mem_read
            &&(ex_mem_rd!=5'd0))begin
                forward_rs2 = `FWD_EX_MEM;
        end else if((id_ex_rs2_addr==wb_rd)
        && wb_en && !wb_is_load && (wb_rd!=5'd0))begin
                forward_rs2=`FWD_MEM_WB;
        end else begin
                forward_rs2=`FWD_NONE;
        end

        if (ex_mem_ctrl_reg_write && !ex_mem_ctrl_mem_read
            &&ex_mem_rd != 5'd0 && (ex_mem_rd == id_ex_rs2_addr))begin
            forward_store = `FWD_EX_MEM;
        end else if (wb_en && !wb_is_load && (wb_rd != 5'd0) && (wb_rd == id_ex_rs2_addr))begin
            forward_store = `FWD_MEM_WB;
        end else begin
            forward_store = `FWD_NONE;
        end
    end
endmodule

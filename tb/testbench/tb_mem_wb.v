//=============================================================================
//  File    : tb_mem_wb.v
//  Module  : tb_mem_wb
//  Brief   : MEM/WB 流水寄存器单元测试
//  Author  : 边思源
//  Rev     : 2.0                                          2026-12-15
//=============================================================================
//  本文件仅用于仿真，不参与顶层例化；顶层连线说明见对应 RTL 文件头。
`timescale 1ns/1ps

module tb_mem_wb;
    reg clk = 0;
    always #5 clk = ~clk;

    reg         rst, flush, stall;
    reg         mem_valid;
    reg  [31:0] mem_pc_plus4, mem_alu_result;
    reg  [4:0]  mem_rd;
    reg  [2:0]  mem_funct3;
    reg         mem_reg_write;
    reg  [1:0]  mem_wb_sel;
    reg         mem_from_uart;
    reg  [31:0] mem_uart_rdata;

    wire        wb_valid;
    wire [31:0] wb_pc_plus4, wb_alu_result;
    wire [4:0]  wb_rd;
    wire [2:0]  wb_funct3;
    wire        wb_reg_write;
    wire [1:0]  wb_sel;
    wire        wb_from_uart;
    wire [31:0] wb_uart_rdata;

    mem_wb u_mem_wb (
        .clk(clk), .rst(rst), .flush(flush), .stall(stall),
        .mem_valid(mem_valid), .mem_pc_plus4(mem_pc_plus4),
        .mem_alu_result(mem_alu_result), .mem_rd(mem_rd), .mem_funct3(mem_funct3),
        .mem_reg_write(mem_reg_write), .mem_wb_sel(mem_wb_sel),
        .mem_from_uart(mem_from_uart), .mem_uart_rdata(mem_uart_rdata),
        .wb_valid(wb_valid), .wb_pc_plus4(wb_pc_plus4),
        .wb_alu_result(wb_alu_result), .wb_rd(wb_rd), .wb_funct3(wb_funct3),
        .wb_reg_write(wb_reg_write), .wb_sel(wb_sel),
        .wb_from_uart(wb_from_uart), .wb_uart_rdata(wb_uart_rdata)
    );

    integer errors = 0;
    task chk1(input got, input exp);
        begin
            if (got !== exp) begin
                errors = errors + 1;
                $display("    FAIL got=%b exp=%b", got, exp);
            end else $display("    ok %b", got);
        end
    endtask

    initial begin
        rst = 1; flush = 0; stall = 0;
        mem_valid = 0; mem_pc_plus4 = 0; mem_alu_result = 0;
        mem_rd = 0; mem_funct3 = 0; mem_reg_write = 0;
        mem_wb_sel = 0; mem_from_uart = 0; mem_uart_rdata = 0;
        @(posedge clk); #1;
        chk1(wb_valid, 1'b0);
        chk1(wb_reg_write, 1'b0);
        rst = 0;

        mem_valid = 1; mem_alu_result = 32'h1234_5678;
        mem_rd = 5'd5; mem_reg_write = 1; mem_wb_sel = 2'b01;
        mem_from_uart = 1; mem_uart_rdata = 32'h1234_5678;
        mem_pc_plus4 = 32'h104;
        @(posedge clk); #1;
        chk1(wb_valid, 1'b1);
        chk1(wb_reg_write, 1'b1);
        chk1(wb_rd == 5'd5, 1'b1);
        chk1(wb_from_uart, 1'b1);

        stall = 1; mem_reg_write = 0; mem_alu_result = 32'hFFFF_FFFF;
        @(posedge clk); #1;
        chk1(wb_valid, 1'b1);
        chk1(wb_reg_write, 1'b1);

        stall = 0; flush = 1;
        @(posedge clk); #1;
        chk1(wb_valid, 1'b0);
        chk1(wb_reg_write, 1'b0);
        flush = 0;

        $display("=== %0d errors ===", errors);
        if (errors == 0) begin
            $display("PASS tb_mem_wb");
            $finish;
        end else begin
            $display("FAIL tb_mem_wb");
            $fatal(1);
        end
    end
endmodule

//=============================================================================
//  File    : tb_exit_reg.v
//  Module  : tb_exit_reg
//  Brief   : exit_reg 单元测试
//  Author  : 边思源
//  Rev     : 1.0                                          2026-12-15
//=============================================================================
//  本文件仅用于仿真，不参与顶层例化；顶层连线说明见对应 RTL 文件头。
`timescale 1ns/1ps

module tb_exit_reg;
    reg clk = 0;
    always #5 clk = ~clk;

    reg         rst, we;
    reg  [3:0]  wstrb;
    reg  [31:0] wdata;
    wire        exit_valid;
    wire [31:0] exit_code;

    exit_reg u_dut (
        .clk(clk), .rst(rst), .we(we),
        .wstrb(wstrb), .wdata(wdata),
        .exit_valid(exit_valid), .exit_code(exit_code)
    );

    integer errors = 0;
    task chk1(input got, input exp);
        begin
            if (got !== exp) begin
                errors = errors + 1;
                $display("    FAIL got=%b exp=%b", got, exp);
            end else
                $display("    ok %b", got);
        end
    endtask
    task chk32(input [31:0] got, input [31:0] exp);
        begin
            if (got !== exp) begin
                errors = errors + 1;
                $display("    FAIL got=%08h exp=%08h", got, exp);
            end else
                $display("    ok %08h", got);
        end
    endtask

    initial begin
        rst = 1; we = 0; wstrb = 0; wdata = 0;
        @(posedge clk); #1;
        chk1(exit_valid, 1'b0);
        chk32(exit_code, 32'h0);

        rst = 0;
        we = 1; wstrb = 4'b1111; wdata = 32'h0000_0005;
        @(posedge clk); #1;
        chk1(exit_valid, 1'b1);
        chk32(exit_code, 32'h0000_0005);

        we = 0; wstrb = 0;
        @(posedge clk); #1;
        chk1(exit_valid, 1'b1);       // 保持到复位
        chk32(exit_code, 32'h0000_0005);

        // 写 0 也必须有效退出
        we = 1; wstrb = 4'b1111; wdata = 32'h0;
        @(posedge clk); #1;
        chk1(exit_valid, 1'b1);
        chk32(exit_code, 32'h0);

        // 复位清空
        rst = 1; we = 0;
        @(posedge clk); #1;
        chk1(exit_valid, 1'b0);
        chk32(exit_code, 32'h0);

        $display("=== %0d errors ===", errors);
        if (errors == 0) begin
            $display("PASS tb_exit_reg");
            $finish;
        end else begin
            $display("FAIL tb_exit_reg");
            $fatal(1);
        end
    end
endmodule

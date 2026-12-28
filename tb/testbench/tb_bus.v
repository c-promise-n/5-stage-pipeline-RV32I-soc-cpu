//=============================================================================
//  File    : tb_bus.v
//  Module  : tb_bus
//  Brief   : bus 单元测试：32KB RAM / UART / 退出寄存器写译码
//  Author  : 边思源
//  Rev     : 3.0                                          2026-12-15
//=============================================================================
//  本文件仅用于仿真，不参与顶层例化；顶层连线说明见对应 RTL 文件头。
`timescale 1ns/1ps

module tb_bus;
    reg clk = 0;
    always #5 clk = ~clk;

    reg  [31:0] addr, wdata;
    reg  [3:0]  wstrb;
    reg         we, re;

    wire [31:0] ram_addr, ram_wdata, ram_rdata;
    wire [3:0]  ram_wstrb;
    wire        ram_we;
    wire [31:0] uart_addr, uart_wdata;
    wire [3:0]  uart_wstrb;
    wire        uart_we, uart_re;
    wire        exit_we;
    wire [3:0]  exit_wstrb;
    wire [31:0] exit_wdata;
    wire [31:0] unused_if_rdata;

    bus u_bus (
        .addr(addr), .wdata(wdata), .wstrb(wstrb), .we(we), .re(re),
        .ram_addr(ram_addr), .ram_wdata(ram_wdata),
        .ram_wstrb(ram_wstrb), .ram_we(ram_we),
        .uart_addr(uart_addr), .uart_wdata(uart_wdata),
        .uart_wstrb(uart_wstrb), .uart_we(uart_we), .uart_re(uart_re),
        .exit_we(exit_we), .exit_wstrb(exit_wstrb), .exit_wdata(exit_wdata)
    );

    unified_ram #(.WORDS(8192)) u_ram (
        .clk(clk),
        .if_addr(32'b0), .if_rdata(unused_if_rdata),
        .data_addr(ram_addr), .data_wdata(ram_wdata),
        .data_wstrb(ram_wstrb), .data_we(ram_we),
        .data_rdata(ram_rdata)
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
    task chk32(input [31:0] got, input [31:0] exp);
        begin
            if (got !== exp) begin
                errors = errors + 1;
                $display("    FAIL got=%08h exp=%08h", got, exp);
            end else $display("    ok %08h", got);
        end
    endtask

    task wr(input [31:0] a, input [31:0] d);
        begin addr = a; wdata = d; wstrb = 4'hF; we = 1; re = 0; #1; end
    endtask
    task rd(input [31:0] a);
        begin addr = a; wdata = 0; wstrb = 0; we = 0; re = 1; #1; end
    endtask

    initial begin
        addr = 0; wdata = 0; wstrb = 0; we = 0; re = 0;
        $display("=== tb_bus start ===");

        $display("case1: RAM 0x100");
        wr(32'h100, 32'hDEADBEEF);
        chk1(ram_we, 1'b1);
        chk1(uart_we, 1'b0);
        chk1(exit_we, 1'b0);
        chk32(ram_addr, 32'h100);
        @(posedge clk); #1;
        rd(32'h100);
        @(posedge clk); #1;
        chk32(ram_rdata, 32'hDEADBEEF);

        $display("case2: RAM boundary 0x7FFC");
        wr(32'h7FFC, 32'h1234_5678);
        chk1(ram_we, 1'b1);
        @(posedge clk); #1;

        $display("case3: 0x8000 unmapped");
        wr(32'h8000, 32'h9999_9999);
        chk1(ram_we, 1'b0);
        chk1(uart_we, 1'b0);
        chk1(exit_we, 1'b0);

        $display("case4: UART 0x8000_0000");
        wr(32'h8000_0000, 32'hA5A5_5A5A);
        chk1(uart_we, 1'b1);
        chk1(ram_we, 1'b0);
        chk1(exit_we, 1'b0);
        chk32(uart_addr, 32'h8000_0000);
        rd(32'h8000_0000);
        chk1(uart_re, 1'b1);
        chk1(uart_we, 1'b0);

        $display("case5: UART 0x8000_0004");
        wr(32'h8000_0004, 32'h0000_00AB);
        chk1(uart_we, 1'b1);
        chk1(ram_we, 1'b0);
        chk1(exit_we, 1'b0);
        rd(32'h8000_0004);
        chk1(uart_re, 1'b1);

        $display("case5b: UART status 0x8000_0008");
        rd(32'h8000_0008);
        chk1(uart_re, 1'b1);
        chk1(uart_we, 1'b0);
        chk32(uart_addr, 32'h8000_0008);

        $display("case6: exit 0x8000_2010");
        wr(32'h8000_2010, 32'h0000_0005);
        chk1(exit_we, 1'b1);
        chk32(exit_wdata, 32'h0000_0005);
        chk1(ram_we, 1'b0);
        chk1(uart_we, 1'b0);

        $display("case7: unmapped 0xC000_0000");
        wr(32'hC000_0000, 32'hFFFF_FFFF);
        chk1(ram_we, 1'b0);
        chk1(uart_we, 1'b0);
        chk1(exit_we, 1'b0);

        $display("case8: UART byte write wstrb");
        addr = 32'h8000_0000; wdata = 32'h0000_00AB;
        wstrb = 4'b0001; we = 1; re = 0; #1;
        chk1(uart_we, 1'b1);
        chk32(uart_wstrb, 32'h0000_0001);
        chk32(uart_wdata, 32'h0000_00AB);

        $display("=== %0d errors ===", errors);
        if (errors == 0) begin
            $display("PASS tb_bus");
            $finish;
        end else begin
            $display("FAIL tb_bus");
            $fatal(1);
        end
    end
endmodule

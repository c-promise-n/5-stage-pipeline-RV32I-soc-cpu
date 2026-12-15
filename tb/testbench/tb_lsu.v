//=============================================================================
//  File    : tb_lsu.v
//  Module  : tb_lsu
//  Brief   : lsu_addr + load_ext 单元测试
//  Author  : 边思源
//  Rev     : 2.0                                          2026-12-15
//=============================================================================
//  本文件仅用于仿真，不参与顶层例化；顶层连线说明见对应 RTL 文件头。
`timescale 1ns/1ps

module tb_lsu;
    reg clk = 0;
    always #5 clk = ~clk;

    reg  [31:0] addr, store_data;
    reg  [2:0]  funct3;
    reg         mem_we;

    wire [31:0] mem_addr, mem_wdata, mem_rdata, load_data;
    wire [3:0]  mem_wstrb;
    wire [31:0] unused_if_rdata;

    unified_ram #(.WORDS(256)) u_ram (
        .clk(clk),
        .if_addr(32'b0), .if_rdata(unused_if_rdata),
        .data_addr(mem_addr), .data_wdata(mem_wdata),
        .data_wstrb(mem_wstrb), .data_we(mem_we),
        .data_rdata(mem_rdata)
    );

    lsu_addr u_lsu_addr (
        .addr(addr), .store_data(store_data), .funct3(funct3),
        .mem_addr(mem_addr), .mem_wstrb(mem_wstrb), .mem_wdata(mem_wdata)
    );

    load_ext u_load_ext (
        .mem_rdata(mem_rdata), .funct3(funct3),
        .addr_off(addr[1:0]), .load_data(load_data)
    );

    integer errors = 0;
    task chk32(input [31:0] got, input [31:0] exp);
        begin
            if (got !== exp) begin
                errors = errors + 1;
                $display("    FAIL got=%08h exp=%08h", got, exp);
            end else $display("    ok %08h", got);
        end
    endtask
    task chkm(input [31:0] got, input [31:0] exp, input [31:0] mask);
        begin
            if ((got & mask) !== (exp & mask)) begin
                errors = errors + 1;
                $display("    FAIL got=%08h exp=%08h mask=%08h", got, exp, mask);
            end else $display("    ok %08h (mask %08h)", got, mask);
        end
    endtask
    task chk4(input [3:0] got, input [3:0] exp);
        begin
            if (got !== exp) begin
                errors = errors + 1;
                $display("    FAIL got=%b exp=%b", got, exp);
            end else $display("    ok %b", got);
        end
    endtask

    task wr(input [31:0] a, input [31:0] d, input [2:0] f);
        begin addr = a; store_data = d; funct3 = f; mem_we = 1; #1; end
    endtask
    task rd(input [31:0] a, input [2:0] f);
        begin
            addr = a; store_data = 0; funct3 = f; mem_we = 0;
            #1;
            @(posedge clk); #1;
        end
    endtask

    initial begin
        addr = 0; store_data = 0; funct3 = 0; mem_we = 0;
        $display("=== tb_lsu start ===");

        $display("case1: sw 0xDEADBEEF @0x100 then lw");
        wr(32'h100, 32'hDEADBEEF, 3'b010);
        chk4(mem_wstrb, 4'b1111);
        chk32(mem_wdata, 32'hDEADBEEF);
        @(posedge clk); #1;
        rd(32'h100, 3'b010);
        chk32(load_data, 32'hDEADBEEF);

        $display("case2: sb 0x80 @0x104 then lb/lbu");
        wr(32'h104, 32'h80, 3'b000);
        chk4(mem_wstrb, 4'b0001);
        chkm(mem_wdata, 32'h80, 32'h0000_00FF);
        @(posedge clk); #1;
        rd(32'h104, 3'b000);
        chk32(load_data, 32'hFFFF_FF80);
        rd(32'h104, 3'b100);
        chk32(load_data, 32'h0000_0080);

        $display("case3: sb 0x12 @0x106 off=2");
        wr(32'h106, 32'h12, 3'b000);
        chk4(mem_wstrb, 4'b0100);
        chkm(mem_wdata, 32'h0012_0000, 32'h00FF_0000);
        @(posedge clk); #1;
        rd(32'h106, 3'b001);
        chk32(load_data, 32'h0000_0012);
        rd(32'h106, 3'b101);
        chk32(load_data, 32'h0000_0012);

        $display("case4: sh 0xABCD @0x108 then lh/lhu");
        wr(32'h108, 32'hABCD, 3'b001);
        chk4(mem_wstrb, 4'b0011);
        chkm(mem_wdata, 32'h0000_ABCD, 32'h0000_FFFF);
        @(posedge clk); #1;
        rd(32'h108, 3'b001);
        chk32(load_data, 32'hFFFF_ABCD);
        rd(32'h108, 3'b101);
        chk32(load_data, 32'h0000_ABCD);

        $display("case5: four sb @0x10C..0x10F then lw");
        wr(32'h10C, 32'h11, 3'b000);
        chk4(mem_wstrb, 4'b0001);
        chkm(mem_wdata, 32'h0000_0011, 32'h0000_00FF);
        @(posedge clk); #1;
        wr(32'h10D, 32'h22, 3'b000);
        chk4(mem_wstrb, 4'b0010);
        chkm(mem_wdata, 32'h0000_2200, 32'h0000_FF00);
        @(posedge clk); #1;
        wr(32'h10E, 32'h33, 3'b000);
        chk4(mem_wstrb, 4'b0100);
        chkm(mem_wdata, 32'h0033_0000, 32'h00FF_0000);
        @(posedge clk); #1;
        wr(32'h10F, 32'h44, 3'b000);
        chk4(mem_wstrb, 4'b1000);
        chkm(mem_wdata, 32'h4400_0000, 32'hFF00_0000);
        @(posedge clk); #1;
        rd(32'h10C, 3'b010);
        chk32(load_data, 32'h4433_2211);

        $display("=== %0d errors ===", errors);
        if (errors == 0) begin
            $display("PASS tb_lsu");
            $finish;
        end else begin
            $display("FAIL tb_lsu");
            $fatal(1);
        end
    end
endmodule

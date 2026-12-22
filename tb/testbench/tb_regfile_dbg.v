`timescale 1ns / 1ps
// tb_regfile_dbg.v - regfile 定向 debug 用例
//
// 目的：把 tb_regfile.v 里"断言成正确行为"的两个 bug 单独暴露出来。
//   D1  x0 必须恒 0：写 x0 后读 x0 仍为 0
//   D2  写优先旁路：同一拍 WB 写 rD、ID 读 rD，读口要给新值
//   D3  write_en=0 时不能写
//   D4  32 个寄存器逐个写读（x0 恒 0）
//   D5  两个读口互不干扰
//   D6  写是同步的：沿之后数据保留
`default_nettype none

module tb_regfile_dbg;

    reg         clk;
    reg         we;
    reg  [4:0]  ra, rb, wa;
    reg  [31:0] wd;
    wire [31:0] rd1, rd2;

    reg  [15:0] checks;
    reg  [15:0] errors;

    regfile u_regfile (
        .clk       (clk),
        .write_en  (we),
        .ReadReg1  (ra),
        .ReadReg2  (rb),
        .WriteReg  (wa),
        .WriteData (wd),
        .ReadData1 (rd1),
        .ReadData2 (rd2)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task chk;
        input [31:0] got;
        input [31:0] exp;
        input [8*36-1:0] name;
        begin
            checks = checks + 16'd1;
            if (got !== exp) begin
                errors = errors + 16'd1;
                $display("FAIL @%0t [%0s] got=%08h exp=%08h", $time, name, got, exp);
            end else begin
                $display("ok   @%0t [%0s] %08h", $time, name, got);
            end
        end
    endtask

    task wr;
        input [4:0]  a;
        input [31:0] d;
        begin
            @(negedge clk);
            we = 1'b1; wa = a; wd = d;
            @(negedge clk);
            we = 1'b0;
        end
    endtask

    reg [5:0] i;

    initial begin
        we = 1'b0; ra = 5'd0; rb = 5'd0; wa = 5'd0; wd = 32'd0;
        checks = 16'd0; errors = 16'd0;
        repeat (2) @(negedge clk);

        // ---------------- D1: x0 恒 0 ----------------
        ra = 5'd0; rb = 5'd0; #1;
        chk(rd1, 32'd0, "x0 read (untouched)");
        chk(rd2, 32'd0, "x0 read port2 (untouched)");

        wr(5'd0, 32'hDEAD_BEEF);
        ra = 5'd0; rb = 5'd0; #1;
        chk(rd1, 32'd0, "x0 read after write x0");
        chk(rd2, 32'd0, "x0 port2 after write x0");

        // 写 x0 不能影响别的寄存器
        wr(5'd1, 32'h1234_5678);
        wr(5'd0, 32'hFFFF_FFFF);
        ra = 5'd1; #1;
        chk(rd1, 32'h1234_5678, "x0 write clobbered r1?");

        // ---------------- D2: 写优先旁路 ----------------
        wr(5'd5, 32'h1111_1111);
        @(negedge clk);
        we = 1'b1; wa = 5'd5; wd = 32'h2222_2222;
        ra = 5'd5; rb = 5'd5;
        #1;
        chk(rd1, 32'h2222_2222, "write-first rd1 during write");
        chk(rd2, 32'h2222_2222, "write-first rd2 during write");

        // ---------------- D6: 同步写 / 沿后保留 ----------------
        @(negedge clk);
        we = 1'b0;
        ra = 5'd5; rb = 5'd5; #1;
        chk(rd1, 32'h2222_2222, "r5 kept after write edge");
        chk(rd2, 32'h2222_2222, "r5 port2 after write edge");

        // ---------------- D3: write_en=0 不写 ----------------
        wr(5'd6, 32'hA5A5_5A5A);
        @(negedge clk);
        we = 1'b1; wa = 5'd6; wd = 32'h0; ra = 5'd6;
        #1;
        we = 1'b0;                 // 沿前撤销
        #1;
        @(posedge clk);
        #1;
        ra = 5'd6; rb = 5'd6;
        chk(rd1, 32'hA5A5_5A5A, "write_en=0 must not write");

        // ---------------- D4: 32 个寄存器逐个写读 ----------------
        for (i = 6'd0; i < 6'd32; i = i + 6'd1) begin
            wr(i[4:0], 32'hA5A5_0000 + i);
        end
        for (i = 6'd0; i < 6'd32; i = i + 6'd1) begin
            ra = i[4:0]; rb = i[4:0]; #1;
            if (i == 6'd0)
                chk(rd1, 32'd0, "all: r0 is 0");
            else
                chk(rd1, 32'hA5A5_0000 + i, "all: reg value");
        end

        // ---------------- D5: 两读口独立 ----------------
        ra = 5'd7; rb = 5'd20; #1;
        chk(rd1, 32'hA5A5_0007, "dual read port1");
        chk(rd2, 32'hA5A5_0014, "dual read port2");

        // ---------------- 汇总 ----------------
        if (errors == 16'd0)
            $display("PASS: regfile_dbg, %0d checks, 0 errors", checks);
        else
            $display("FAIL: regfile_dbg, %0d checks, %0d errors", checks, errors);

        $finish;
    end

endmodule

`default_nettype wire

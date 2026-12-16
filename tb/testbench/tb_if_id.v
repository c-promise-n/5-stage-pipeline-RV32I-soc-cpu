`timescale 1ns / 1ps
// tb_if_id.v - IF/ID 流水寄存器自检 testbench
// 注意：if_id_inst 是 BRAM 输出寄存器的透传，不是本模块寄存的。
`default_nettype none

module tb_if_id;

    reg         clk;
    reg         rst;
    reg         flush;
    reg         stall;

    reg         if_valid;
    reg  [31:0] if_pc;
    reg  [31:0] if_pc_plus4;
    reg  [31:0] if_inst;

    wire        if_id_valid;
    wire [31:0] if_id_pc;
    wire [31:0] if_id_pc_plus4;
    wire [31:0] if_id_inst;

    reg  [15:0] checks;
    reg  [15:0] errors;

    if_id u_dut (
        .clk            (clk),
        .rst            (rst),
        .flush          (flush),
        .stall          (stall),
        .if_valid       (if_valid),
        .if_pc          (if_pc),
        .if_pc_plus4    (if_pc_plus4),
        .if_inst        (if_inst),
        .if_id_valid    (if_id_valid),
        .if_id_pc       (if_id_pc),
        .if_id_pc_plus4 (if_id_pc_plus4),
        .if_id_inst     (if_id_inst)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task chk1;
        input             got;
        input             exp;
        input [8*32-1:0]  name;
        begin
            checks = checks + 16'd1;
            if (got !== exp) begin
                errors = errors + 16'd1;
                $display("FAIL @%0t [%0s] got=%b exp=%b", $time, name, got, exp);
            end
        end
    endtask

    task chk32;
        input [31:0]      got;
        input [31:0]      exp;
        input [8*32-1:0]  name;
        begin
            checks = checks + 16'd1;
            if (got !== exp) begin
                errors = errors + 16'd1;
                $display("FAIL @%0t [%0s] got=%08h exp=%08h", $time, name, got, exp);
            end
        end
    endtask

    initial begin
        rst = 1'b1;  flush = 1'b0;  stall = 1'b0;
        if_valid = 1'b0;  if_pc = 32'd0;  if_pc_plus4 = 32'd0;  if_inst = 32'd0;
        checks = 16'd0;  errors = 16'd0;

        // ---------------- T0 复位 ----------------
        repeat (3) @(negedge clk);
        chk1 (if_id_valid, 1'b0,  "T0 rst: valid");
        chk32(if_id_pc,    32'd0, "T0 rst: pc");

        rst = 1'b0;
        @(negedge clk);

        // ---------------- T1 正常推进 ----------------
        if_valid = 1'b1;
        if_pc = 32'h100;  if_pc_plus4 = 32'h104;  if_inst = 32'h1111_1111;
        @(negedge clk);
        chk1 (if_id_valid,    1'b1,        "T1 normal: valid");
        chk32(if_id_pc,       32'h100,     "T1 normal: pc");
        chk32(if_id_pc_plus4, 32'h104,     "T1 normal: pc_plus4");
        chk32(if_id_inst,     32'h1111_1111,"T1 normal: inst");

        // 下一拍继续跟进
        if_pc = 32'h104;  if_pc_plus4 = 32'h108;  if_inst = 32'h2222_2222;
        @(negedge clk);
        chk32(if_id_pc,   32'h104,       "T1b follows: pc");
        chk32(if_id_inst, 32'h2222_2222, "T1b follows: inst");

        // ---------------- T2 stall 保持 ----------------
        // 只改 pc/valid 想推进，inst 保持（模拟 PC 冻结）
        stall = 1'b1;
        if_pc = 32'h200;  if_pc_plus4 = 32'h204;
        @(negedge clk);
        chk1 (if_id_valid,    1'b1,        "T2 stall: valid holds");
        chk32(if_id_pc,       32'h104,     "T2 stall: pc holds");
        chk32(if_id_pc_plus4, 32'h108,     "T2 stall: pc_plus4 holds");
        chk32(if_id_inst,     32'h2222_2222,"T2 stall: inst holds");

        @(negedge clk);                    // 再停一拍
        chk32(if_id_pc,       32'h104,     "T2b stall: pc still holds");
        chk1 (if_id_valid,    1'b1,        "T2b stall: valid still holds");

        // 撤销 stall，应立刻载入最后驱动的一组输入
        stall = 1'b0;
        if_pc = 32'h300;  if_pc_plus4 = 32'h304;  if_inst = 32'h3333_3333;
        @(negedge clk);
        chk32(if_id_pc,   32'h300,       "T2c release: pc loads");
        chk32(if_id_inst, 32'h3333_3333, "T2c release: inst loads");

        // ---------------- T3 flush 清 valid ----------------
        flush = 1'b1;
        if_pc = 32'h400;  if_pc_plus4 = 32'h404;  if_inst = 32'h4444_4444;
        @(negedge clk);
        chk1(if_id_valid, 1'b0, "T3 flush: valid cleared");

        flush = 1'b0;
        @(negedge clk);
        chk1 (if_id_valid, 1'b1,    "T3b flush released: valid");
        chk32(if_id_pc,    32'h400, "T3b flush released: pc");

        // ---------------- T4 flush 优先于 stall ----------------
        // 先让 valid=1
        if_pc = 32'h500;  if_pc_plus4 = 32'h504;  if_inst = 32'h5555_5555;
        @(negedge clk);
        chk1(if_id_valid, 1'b1, "T4 pre: valid=1");

        stall = 1'b1;  flush = 1'b1;       // 同拍
        @(negedge clk);
        chk1(if_id_valid, 1'b0, "T4 stall+flush: flush wins");

        flush = 1'b0;                       // 保持 stall，气泡应保持
        @(negedge clk);
        chk1(if_id_valid, 1'b0, "T4b bubble holds under stall");

        stall = 1'b0;                       // 撤销 stall，valid 跟随输入
        @(negedge clk);
        chk1(if_id_valid, 1'b1, "T4c release: valid follows");

        // ---------------- T5 if_valid=0 透传 ----------------
        if_valid = 1'b0;
        @(negedge clk);
        chk1(if_id_valid, 1'b0, "T5 if_valid=0");

        // ---------------- T6 if_id_inst：有效时透传，气泡时 NOP ----------------
        if_valid = 1'b1;
        if_inst  = 32'hABCD_1234;
        @(negedge clk);                       // 让 if_id_valid 变成 1
        if_inst = 32'hABCD_1234;              // 有效时再检查
        #1;
        chk32(if_id_inst, 32'hABCD_1234, "T6 valid inst pass");

        if_valid = 1'b0;                      // 造一个气泡
        @(negedge clk);                       // if_id_valid -> 0
        if_inst = 32'h0F0F_0F0F;              // 气泡时不管输入是什么
        #1;
        chk32(if_id_inst, 32'h0000_0013, "T6b bubble -> NOP");
        // ---------------- T7 运行中复位 ----------------
        if_valid = 1'b1;
        rst = 1'b1;
        @(negedge clk);
        chk1 (if_id_valid, 1'b0, "T7 rst: valid");
        chk32(if_id_pc,    32'd0, "T7 rst: pc");

        // ---------------- 汇总 ----------------
        if (errors == 16'd0)
            $display("PASS: if_id, %0d checks, 0 errors", checks);
        else
            $display("FAIL: if_id, %0d checks, %0d errors", checks, errors);

        $finish;
    end

endmodule

`default_nettype wire

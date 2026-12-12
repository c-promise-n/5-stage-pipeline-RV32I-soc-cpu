`timescale 1ns / 1ps
// tb_ex_mem.v - EX/MEM 流水寄存器自检
`default_nettype none

module tb_ex_mem;

    reg         clk, rst, flush, stall;
    reg         ex_valid;
    reg  [31:0] ex_pc, ex_pc_plus4, ex_alu_result, ex_store_data;
    reg  [4:0]  ex_rd;
    reg  [2:0]  ex_funct3;
    reg         ex_ctrl_reg_write, ex_ctrl_mem_read, ex_ctrl_mem_write;
    reg  [1:0]  ex_ctrl_wb_sel;
    reg         ex_ctrl_halt;

    wire        ex_mem_valid;
    wire [31:0] ex_mem_pc, ex_mem_pc_plus4, ex_mem_alu_result, ex_mem_store_data;
    wire [4:0]  ex_mem_rd;
    wire [2:0]  ex_mem_funct3;
    wire        ex_mem_ctrl_reg_write, ex_mem_ctrl_mem_read, ex_mem_ctrl_mem_write;
    wire [1:0]  ex_mem_ctrl_wb_sel;
    wire        ex_mem_ctrl_halt;

    reg  [15:0] checks, errors;

    ex_mem u_dut (
        .clk (clk), .rst (rst), .flush (flush), .stall (stall),
        .ex_valid (ex_valid),
        .ex_pc (ex_pc), .ex_pc_plus4 (ex_pc_plus4),
        .ex_alu_result (ex_alu_result), .ex_store_data (ex_store_data),
        .ex_rd (ex_rd), .ex_funct3 (ex_funct3),
        .ex_ctrl_reg_write (ex_ctrl_reg_write),
        .ex_ctrl_mem_read  (ex_ctrl_mem_read),
        .ex_ctrl_mem_write (ex_ctrl_mem_write),
        .ex_ctrl_wb_sel    (ex_ctrl_wb_sel),
        .ex_ctrl_halt      (ex_ctrl_halt),
        .ex_mem_valid (ex_mem_valid),
        .ex_mem_pc (ex_mem_pc), .ex_mem_pc_plus4 (ex_mem_pc_plus4),
        .ex_mem_alu_result (ex_mem_alu_result), .ex_mem_store_data (ex_mem_store_data),
        .ex_mem_rd (ex_mem_rd), .ex_mem_funct3 (ex_mem_funct3),
        .ex_mem_ctrl_reg_write (ex_mem_ctrl_reg_write),
        .ex_mem_ctrl_mem_read  (ex_mem_ctrl_mem_read),
        .ex_mem_ctrl_mem_write (ex_mem_ctrl_mem_write),
        .ex_mem_ctrl_wb_sel    (ex_mem_ctrl_wb_sel),
        .ex_mem_ctrl_halt      (ex_mem_ctrl_halt)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task chk;
        input [31:0]     got;
        input [31:0]     exp;
        input [8*28-1:0] name;
        begin
            checks = checks + 16'd1;
            if (got !== exp) begin
                errors = errors + 16'd1;
                $display("FAIL @%0t [%0s] got=%08h exp=%08h", $time, name, got, exp);
            end
        end
    endtask

    initial begin
        rst = 1; flush = 0; stall = 0;
        ex_valid = 0; ex_pc = 0; ex_pc_plus4 = 0;
        ex_alu_result = 0; ex_store_data = 0; ex_rd = 0; ex_funct3 = 0;
        ex_ctrl_reg_write = 0; ex_ctrl_mem_read = 0; ex_ctrl_mem_write = 0;
        ex_ctrl_wb_sel = 0; ex_ctrl_halt = 0;
        checks = 0; errors = 0;

        // T0 复位
        repeat (3) @(negedge clk);
        chk(ex_mem_valid, 1'b0, "T0 rst: valid");
        chk(ex_mem_pc, 32'd0, "T0 rst: pc");

        rst = 0;
        @(negedge clk);

        // T1 正常透传
        ex_valid = 1;
        ex_pc = 32'h2000;  ex_pc_plus4 = 32'h2004;
        ex_alu_result = 32'h1234_5678;  ex_store_data = 32'h9ABC_DEF0;
        ex_rd = 5'd12;  ex_funct3 = 3'b001;
        ex_ctrl_reg_write = 1;  ex_ctrl_mem_read = 0;  ex_ctrl_mem_write = 1;
        ex_ctrl_wb_sel = 2'b10;  ex_ctrl_halt = 0;
        @(negedge clk);
        chk(ex_mem_valid, 1'b1, "T1 valid");
        chk(ex_mem_pc, 32'h2000, "T1 pc");
        chk(ex_mem_pc_plus4, 32'h2004, "T1 pc_plus4");
        chk(ex_mem_alu_result, 32'h1234_5678, "T1 alu_result");
        chk(ex_mem_store_data, 32'h9ABC_DEF0, "T1 store_data");
        chk(ex_mem_rd, 5'd12, "T1 rd");
        chk(ex_mem_funct3, 3'b001, "T1 funct3");
        chk(ex_mem_ctrl_reg_write, 1'b1, "T1 ctrl_reg_write");
        chk(ex_mem_ctrl_mem_write, 1'b1, "T1 ctrl_mem_write");
        chk(ex_mem_ctrl_wb_sel, 2'b10, "T1 ctrl_wb_sel");

        // T2 stall 保持
        stall = 1;
        ex_pc = 32'h3000;  ex_rd = 5'd13;  ex_ctrl_reg_write = 0;
        @(negedge clk);
        chk(ex_mem_valid, 1'b1, "T2 stall: valid holds");
        chk(ex_mem_pc, 32'h2000, "T2 stall: pc holds");
        chk(ex_mem_rd, 5'd12, "T2 stall: rd holds");
        chk(ex_mem_ctrl_reg_write, 1'b1, "T2 stall: ctrl holds");

        @(negedge clk);
        chk(ex_mem_alu_result, 32'h1234_5678, "T2b stall: alu_result holds");

        // T3 flush：valid 与 ctrl 清零，数据不动
        stall = 0;  flush = 1;
        @(negedge clk);
        chk(ex_mem_valid, 1'b0, "T3 flush: valid");
        chk(ex_mem_ctrl_mem_write, 1'b0, "T3 flush: ctrl_mem_write");
        chk(ex_mem_pc, 32'h2000, "T3 flush: data keeps");

        flush = 0;
        @(negedge clk);
        chk(ex_mem_valid, 1'b1, "T3b release: valid");
        chk(ex_mem_pc, 32'h3000, "T3b release: pc loads");

        // T4 stall+flush
        stall = 1;  flush = 1;
        @(negedge clk);
        chk(ex_mem_valid, 1'b0, "T4 stall+flush: flush wins");
        chk(ex_mem_ctrl_reg_write, 1'b0, "T4 stall+flush: ctrl cleared");
        chk(ex_mem_pc, 32'h3000, "T4 stall+flush: data holds");

        flush = 0;
        @(negedge clk);
        chk(ex_mem_valid, 1'b0, "T4b bubble holds under stall");
        stall = 0;

        // T5 全 1
        ex_valid = 1;
        ex_pc = 32'hFFFF_FFFF;  ex_pc_plus4 = 32'hFFFF_FFFF;
        ex_alu_result = 32'hFFFF_FFFF;  ex_store_data = 32'hFFFF_FFFF;
        ex_rd = 5'h1F;  ex_funct3 = 3'h7;
        ex_ctrl_reg_write = 1;  ex_ctrl_mem_read = 1;  ex_ctrl_mem_write = 1;
        ex_ctrl_wb_sel = 2'h3;  ex_ctrl_halt = 1;
        @(negedge clk);
        chk(ex_mem_valid, 1, "T5 all-ones: valid");
        chk(ex_mem_alu_result, 32'hFFFF_FFFF, "T5 all-ones: alu_result");
        chk(ex_mem_store_data, 32'hFFFF_FFFF, "T5 all-ones: store_data");
        chk(ex_mem_rd, 5'h1F, "T5 all-ones: rd");
        chk(ex_mem_funct3, 3'h7, "T5 all-ones: funct3");
        chk(ex_mem_ctrl_wb_sel, 2'h3, "T5 all-ones: wb_sel");
        chk(ex_mem_ctrl_halt, 1, "T5 all-ones: halt");

        if (errors == 16'd0)
            $display("PASS: ex_mem, %0d checks, 0 errors", checks);
        else
            $display("FAIL: ex_mem, %0d checks, %0d errors", checks, errors);
        $finish;
    end

endmodule

`default_nettype wire

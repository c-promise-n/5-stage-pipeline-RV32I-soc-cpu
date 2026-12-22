`timescale 1ns / 1ps
// tb_id_ex.v - ID/EX 流水寄存器自检
// 注意：flush 只清 valid；数据和 ctrl 是 don't-care（valid=0 后下游须用 valid 门控）
`default_nettype none

module tb_id_ex;

    reg         clk, rst, flush, stall;

    reg         id_valid;
    reg  [31:0] id_pc, id_pc_plus4, id_rs1_data, id_rs2_data, id_imm;
    reg  [4:0]  id_rs1_addr, id_rs2_addr, id_rd;
    reg  [2:0]  id_funct3;

    reg         id_ctrl_reg_write, id_ctrl_mem_read, id_ctrl_mem_write;
    reg  [1:0]  id_ctrl_wb_sel;
    reg         id_ctrl_alu_src_a, id_ctrl_alu_src_b;
    reg  [3:0]  id_ctrl_alu_ctrl;
    reg         id_ctrl_is_branch;
    reg  [2:0]  id_ctrl_branch_op;
    reg         id_ctrl_jump, id_ctrl_jalr, id_ctrl_halt;

    wire        id_ex_valid;
    wire [31:0] id_ex_pc, id_ex_pc_plus4, id_ex_rs1_data, id_ex_rs2_data, id_ex_imm;
    wire [4:0]  id_ex_rs1_addr, id_ex_rs2_addr, id_ex_rd;
    wire [2:0]  id_ex_funct3;
    wire        id_ex_ctrl_reg_write, id_ex_ctrl_mem_read, id_ex_ctrl_mem_write;
    wire [1:0]  id_ex_ctrl_wb_sel;
    wire        id_ex_ctrl_alu_src_a, id_ex_ctrl_alu_src_b;
    wire [3:0]  id_ex_ctrl_alu_ctrl;
    wire        id_ex_ctrl_is_branch;
    wire [2:0]  id_ex_ctrl_branch_op;
    wire        id_ex_ctrl_jump, id_ex_ctrl_jalr, id_ex_ctrl_halt;

    reg  [15:0] checks, errors;

    id_ex u_dut (
        .clk (clk), .rst (rst), .flush (flush), .stall (stall),
        .id_valid (id_valid),
        .id_pc (id_pc), .id_pc_plus4 (id_pc_plus4),
        .id_rs1_data (id_rs1_data), .id_rs2_data (id_rs2_data),
        .id_rs1_addr (id_rs1_addr), .id_rs2_addr (id_rs2_addr),
        .id_imm (id_imm), .id_rd (id_rd), .id_funct3 (id_funct3),
        .id_ctrl_reg_write (id_ctrl_reg_write),
        .id_ctrl_mem_read  (id_ctrl_mem_read),
        .id_ctrl_mem_write (id_ctrl_mem_write),
        .id_ctrl_wb_sel    (id_ctrl_wb_sel),
        .id_ctrl_alu_src_a (id_ctrl_alu_src_a),
        .id_ctrl_alu_src_b (id_ctrl_alu_src_b),
        .id_ctrl_alu_ctrl  (id_ctrl_alu_ctrl),
        .id_ctrl_is_branch (id_ctrl_is_branch),
        .id_ctrl_branch_op (id_ctrl_branch_op),
        .id_ctrl_jump      (id_ctrl_jump),
        .id_ctrl_jalr      (id_ctrl_jalr),
        .id_ctrl_halt      (id_ctrl_halt),
        .id_ex_valid (id_ex_valid),
        .id_ex_pc (id_ex_pc), .id_ex_pc_plus4 (id_ex_pc_plus4),
        .id_ex_rs1_data (id_ex_rs1_data), .id_ex_rs2_data (id_ex_rs2_data),
        .id_ex_rs1_addr (id_ex_rs1_addr), .id_ex_rs2_addr (id_ex_rs2_addr),
        .id_ex_imm (id_ex_imm), .id_ex_rd (id_ex_rd), .id_ex_funct3 (id_ex_funct3),
        .id_ex_ctrl_reg_write (id_ex_ctrl_reg_write),
        .id_ex_ctrl_mem_read  (id_ex_ctrl_mem_read),
        .id_ex_ctrl_mem_write (id_ex_ctrl_mem_write),
        .id_ex_ctrl_wb_sel    (id_ex_ctrl_wb_sel),
        .id_ex_ctrl_alu_src_a (id_ex_ctrl_alu_src_a),
        .id_ex_ctrl_alu_src_b (id_ex_ctrl_alu_src_b),
        .id_ex_ctrl_alu_ctrl  (id_ex_ctrl_alu_ctrl),
        .id_ex_ctrl_is_branch (id_ex_ctrl_is_branch),
        .id_ex_ctrl_branch_op (id_ex_ctrl_branch_op),
        .id_ex_ctrl_jump      (id_ex_ctrl_jump),
        .id_ex_ctrl_jalr      (id_ex_ctrl_jalr),
        .id_ex_ctrl_halt      (id_ex_ctrl_halt)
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

    task zero_in;
        begin
            id_valid = 0; id_pc = 0; id_pc_plus4 = 0;
            id_rs1_data = 0; id_rs2_data = 0; id_imm = 0;
            id_rs1_addr = 0; id_rs2_addr = 0; id_rd = 0; id_funct3 = 0;
            id_ctrl_reg_write = 0; id_ctrl_mem_read = 0; id_ctrl_mem_write = 0;
            id_ctrl_wb_sel = 0; id_ctrl_alu_src_a = 0; id_ctrl_alu_src_b = 0;
            id_ctrl_alu_ctrl = 0; id_ctrl_is_branch = 0; id_ctrl_branch_op = 0;
            id_ctrl_jump = 0; id_ctrl_jalr = 0; id_ctrl_halt = 0;
        end
    endtask

    initial begin
        rst = 1; flush = 0; stall = 0;
        zero_in;
        checks = 0; errors = 0;

        // T0 复位
        repeat (3) @(negedge clk);
        chk(id_ex_valid, 1'b0, "T0 rst: valid");
        chk(id_ex_pc,    32'd0, "T0 rst: pc");

        rst = 0;
        @(negedge clk);

        //T1 正常透传
        id_valid = 1;
        id_pc = 32'h1000;  id_pc_plus4 = 32'h1004;
        id_rs1_data = 32'hAAAA_0001;  id_rs2_data = 32'hBBBB_0002;
        id_rs1_addr = 5'd5;  id_rs2_addr = 5'd6;
        id_imm = 32'hFFFF_F000;  id_rd = 5'd8;  id_funct3 = 3'b010;
        id_ctrl_reg_write = 1;  id_ctrl_mem_read = 0;  id_ctrl_mem_write = 0;
        id_ctrl_wb_sel = 2'b01;  id_ctrl_alu_src_a = 1;  id_ctrl_alu_src_b = 1;
        id_ctrl_alu_ctrl = 4'b0111;  id_ctrl_is_branch = 0;  id_ctrl_branch_op = 3'b101;
        id_ctrl_jump = 1;  id_ctrl_jalr = 0;  id_ctrl_halt = 0;
        @(negedge clk);
        chk(id_ex_valid, 1'b1, "T1 valid");
        chk(id_ex_pc, 32'h1000, "T1 pc");
        chk(id_ex_pc_plus4, 32'h1004, "T1 pc_plus4");
        chk(id_ex_rs1_data, 32'hAAAA_0001, "T1 rs1_data");
        chk(id_ex_rs2_data, 32'hBBBB_0002, "T1 rs2_data");
        chk(id_ex_rs1_addr, 5'd5, "T1 rs1_addr");
        chk(id_ex_rs2_addr, 5'd6, "T1 rs2_addr");
        chk(id_ex_imm, 32'hFFFF_F000, "T1 imm");
        chk(id_ex_rd, 5'd8, "T1 rd");
        chk(id_ex_funct3, 3'b010, "T1 funct3");
        chk(id_ex_ctrl_reg_write, 1'b1, "T1 ctrl_reg_write");
        chk(id_ex_ctrl_wb_sel, 2'b01, "T1 ctrl_wb_sel");
        chk(id_ex_ctrl_alu_src_a, 1'b1, "T1 ctrl_alu_src_a");
        chk(id_ex_ctrl_alu_ctrl, 4'b0111, "T1 ctrl_alu_ctrl");
        chk(id_ex_ctrl_branch_op, 3'b101, "T1 ctrl_branch_op");
        chk(id_ex_ctrl_jump, 1'b1, "T1 ctrl_jump");

        //T2 stall 保持
        stall = 1;
        id_pc = 32'h2000;  id_rd = 5'd9;  id_ctrl_mem_write = 1;
        @(negedge clk);
        chk(id_ex_valid, 1'b1, "T2 stall: valid holds");
        chk(id_ex_pc, 32'h1000, "T2 stall: pc holds");
        chk(id_ex_rd, 5'd8, "T2 stall: rd holds");
        chk(id_ex_ctrl_mem_write, 1'b0, "T2 stall: ctrl holds");

        @(negedge clk);
        chk(id_ex_pc, 32'h1000, "T2b stall: pc still holds");

        //T3 flush：只清 valid；ctrl/data 照常随 ID 输入装入（invalid 时是 don't-care）
        stall = 0;
        flush = 1;
        @(negedge clk);
        chk(id_ex_valid, 1'b0, "T3 flush: valid");
        chk(id_ex_ctrl_reg_write, 1'b1, "T3 flush: ctrl not cleared");
        chk(id_ex_ctrl_mem_write, 1'b1, "T3 flush: ctrl follows id");
        chk(id_ex_pc, 32'h2000, "T3 flush: data follows id");

        flush = 0;
        @(negedge clk);
        chk(id_ex_valid, 1'b1, "T3b release: valid");
        chk(id_ex_pc, 32'h2000, "T3b release: pc loads");

        //T4 stall+flush
        stall = 1;
        flush = 1;
        @(negedge clk);
        chk(id_ex_valid, 1'b0, "T4 stall+flush: flush wins");
        chk(id_ex_ctrl_mem_write, 1'b1, "T4 stall+flush: ctrl holds");
        chk(id_ex_pc, 32'h2000, "T4 stall+flush: data holds");

        flush = 0;
        @(negedge clk);
        chk(id_ex_valid, 1'b0, "T4b bubble holds under stall");
        stall = 0;

        //T5 全 1
        id_valid = 1;
        id_pc = 32'hFFFF_FFFF;  id_pc_plus4 = 32'hFFFF_FFFF;
        id_rs1_data = 32'hFFFF_FFFF;  id_rs2_data = 32'hFFFF_FFFF;
        id_rs1_addr = 5'h1F;  id_rs2_addr = 5'h1F;
        id_imm = 32'hFFFF_FFFF;  id_rd = 5'h1F;  id_funct3 = 3'h7;
        id_ctrl_reg_write = 1;  id_ctrl_mem_read = 1;  id_ctrl_mem_write = 1;
        id_ctrl_wb_sel = 2'h3;  id_ctrl_alu_src_a = 1;  id_ctrl_alu_src_b = 1;
        id_ctrl_alu_ctrl = 4'hF;  id_ctrl_is_branch = 1;  id_ctrl_branch_op = 3'h7;
        id_ctrl_jump = 1;  id_ctrl_jalr = 1;  id_ctrl_halt = 1;
        @(negedge clk);
        chk(id_ex_valid, 1, "T5 all-ones: valid");
        chk(id_ex_pc, 32'hFFFF_FFFF, "T5 all-ones: pc");
        chk(id_ex_rs1_addr, 5'h1F, "T5 all-ones: rs1_addr");
        chk(id_ex_rd, 5'h1F, "T5 all-ones: rd");
        chk(id_ex_funct3, 3'h7, "T5 all-ones: funct3");
        chk(id_ex_ctrl_wb_sel, 2'h3, "T5 all-ones: wb_sel");
        chk(id_ex_ctrl_alu_ctrl, 4'hF, "T5 all-ones: alu_ctrl");
        chk(id_ex_ctrl_branch_op, 3'h7, "T5 all-ones: branch_op");
        chk(id_ex_ctrl_halt, 1, "T5 all-ones: halt");

        //汇总
        if (errors == 16'd0)
            $display("PASS: id_ex, %0d checks, 0 errors", checks);
        else
            $display("FAIL: id_ex, %0d checks, %0d errors", checks, errors);
        $finish;
    end

endmodule

`default_nettype wire

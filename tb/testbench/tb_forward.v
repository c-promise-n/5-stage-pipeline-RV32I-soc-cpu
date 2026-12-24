`timescale 1ns / 1ps
// tb_forward.v - 转发选择自检
// 覆盖：
//   F1 无匹配                 → 全 NONE
//   F2 EX/MEM 命中 rs1        → 01
//   F3 MEM/WB 命中 rs1        → 10
//   F4 两级都命中             → EX/MEM 优先（01）
//   F5 EX/MEM 是 load         → 不能从 EX/MEM 转，走 WB（10）
//   F6 rd=0                   → 不转发
//   F7 wb_en=0                → 不从 WB 转
//   F8 store 数据命中 EX/MEM  → store=01
//   F9 store 数据命中 WB      → store=10
//   F10 store 无匹配          → store=00
//   F11 WB 是 load            → rs1/rs2/store 都不从 WB 前递
//   F12 EX/MEM 非 load        → 仍然优先于 WB load
`default_nettype none

module tb_forward;

    reg  [4:0] ex_mem_rd;
    reg  [4:0] wb_rd;
    reg  [4:0] id_ex_rs1_addr;
    reg  [4:0] id_ex_rs2_addr;
    reg        ex_mem_ctrl_reg_write;
    reg        ex_mem_ctrl_mem_read;     // 高 = EX/MEM 里是 load
    reg        wb_en;
    reg        wb_is_load;               // 高 = WB 里是 load

    wire [1:0] forward_rs1;
    wire [1:0] forward_rs2;
    wire [1:0] forward_store;

    reg  [15:0] checks, errors;

    forward u_dut (
        .ex_mem_rd            (ex_mem_rd),
        .wb_rd                (wb_rd),
        .id_ex_rs1_addr       (id_ex_rs1_addr),
        .id_ex_rs2_addr       (id_ex_rs2_addr),
        .ex_mem_ctrl_reg_write(ex_mem_ctrl_reg_write),
        .ex_mem_ctrl_mem_read(ex_mem_ctrl_mem_read),
        .wb_en                (wb_en),
        .wb_is_load           (wb_is_load),
        .forward_rs1          (forward_rs1),
        .forward_rs2          (forward_rs2),
        .forward_store        (forward_store)
    );

    task chk;
        input [31:0]     got;
        input [31:0]     exp;
        input [8*28-1:0] name;
        begin
            checks = checks + 16'd1;
            if (got !== exp) begin
                errors = errors + 16'd1;
                $display("FAIL @%0t [%0s] got=%0d exp=%0d", $time, name, got, exp);
            end
        end
    endtask

    task apply;
        input [4:0] em_rd;
        input [4:0] w_rd;
        input [4:0] rs1;
        input [4:0] rs2;
        input       em_wr;
        input       em_rd_load;   // 1 = EX/MEM 是 load
        input       w_en;
        input       wb_load;     // 1 = WB 是 load
        begin
            ex_mem_rd             = em_rd;
            wb_rd                 = w_rd;
            id_ex_rs1_addr        = rs1;
            id_ex_rs2_addr        = rs2;
            ex_mem_ctrl_reg_write = em_wr;
            ex_mem_ctrl_mem_read  = em_rd_load;
            wb_en                 = w_en;
            wb_is_load            = wb_load;
            #1;
        end
    endtask

    initial begin
        checks = 16'd0; errors = 16'd0;

        // F1 无匹配
        apply(5'd3, 5'd4, 5'd1, 5'd2, 1'b1, 1'b0, 1'b1, 1'b0);
        chk(forward_rs1,   2'b00, "F1 rs1 none");
        chk(forward_rs2,   2'b00, "F1 rs2 none");
        chk(forward_store, 2'b00, "F1 store none");

        // F2 EX/MEM 命中 rs1
        apply(5'd5, 5'd0, 5'd5, 5'd2, 1'b1, 1'b0, 1'b0, 1'b0);
        chk(forward_rs1,   2'b01, "F2 rs1 ex_mem");

        // F3 MEM/WB 命中 rs1
        apply(5'd3, 5'd5, 5'd5, 5'd2, 1'b0, 1'b0, 1'b1, 1'b0);
        chk(forward_rs1,   2'b10, "F3 rs1 wb");

        // F4 两级都命中：EX/MEM 优先
        apply(5'd5, 5'd5, 5'd5, 5'd2, 1'b1, 1'b0, 1'b1, 1'b0);
        chk(forward_rs1,   2'b01, "F4 priority ex_mem");

        // F5 EX/MEM 是 load：不能转，走 WB
        apply(5'd5, 5'd5, 5'd5, 5'd2, 1'b1, 1'b1, 1'b1, 1'b0);
        chk(forward_rs1,   2'b10, "F5 load in ex_mem -> wb");

        // F6 rd=0 不转
        apply(5'd0, 5'd0, 5'd0, 5'd0, 1'b1, 1'b0, 1'b1, 1'b0);
        chk(forward_rs1,   2'b00, "F6 x0 no forward");

        // F7 wb_en=0 不转
        apply(5'd3, 5'd5, 5'd5, 5'd2, 1'b0, 1'b0, 1'b0, 1'b0);
        chk(forward_rs1,   2'b00, "F7 wb_en=0");

        // F8 store 数据命中 EX/MEM
        apply(5'd6, 5'd0, 5'd1, 5'd6, 1'b1, 1'b0, 1'b0, 1'b0);
        chk(forward_store, 2'b01, "F8 store ex_mem");

        // F9 store 数据命中 WB
        apply(5'd3, 5'd6, 5'd1, 5'd6, 1'b0, 1'b0, 1'b1, 1'b0);
        chk(forward_store, 2'b10, "F9 store wb");

        // F10 store 无匹配
        apply(5'd3, 5'd4, 5'd1, 5'd2, 1'b1, 1'b0, 1'b1, 1'b0);
        chk(forward_store, 2'b00, "F10 store none");

        // F11 WB 是 load：不能把 load 数据从 WB 前递（rs1/rs2/store 都不行）
        apply(5'd9, 5'd5, 5'd5, 5'd5, 1'b1, 1'b0, 1'b1, 1'b1);
        chk(forward_rs1,   2'b00, "F11 WB load rs1 no fwd");
        chk(forward_rs2,   2'b00, "F11 WB load rs2 no fwd");
        chk(forward_store, 2'b00, "F11 WB load store no fwd");

        // F12 EX/MEM 是非 load 的 ALU 结果时，仍然优先于 WB load
        apply(5'd5, 5'd5, 5'd5, 5'd1, 1'b1, 1'b0, 1'b1, 1'b1);
        chk(forward_rs1, 2'b01, "F12 ex_mem priority over WB load");

        if (errors == 16'd0)
            $display("PASS: forward, %0d checks, 0 errors", checks);
        else
            $display("FAIL: forward, %0d checks, %0d errors", checks, errors);
        $finish;
    end

endmodule

`default_nettype wire

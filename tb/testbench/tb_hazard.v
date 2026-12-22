`timescale 1ns / 1ps
// tb_hazard.v - 冒险单元自检
//
// 覆盖：
//   H1 无冒险          → 不停、不冲
//   H2 load-use 命中 rs1 → 停 IF/ID + 冲 ID/EX
//   H3 撤销 load-use     → 全部恢复（抓 latch）
//   H4 load-use 命中 rs2
//   H5 redirect         → 冲 ID/EX 与 IF/ID，但 PC 仍要写（写 target）
//   H6 halt             → 停 PC + 冲 ID/EX
//   H7 rd=x0 / rs=x0    → 不应被当作真依赖
//   H8 不匹配           → 不停
//   H9/H10 EX/MEM load 命中 rs1/rs2 → 额外停一拍
//   H11 EX/MEM 非 load 或 rd=0 → 不 stall
//   H12 mem load 与 redirect 同拍 → PC 仍写 target
//   H13 halt 与 mem load 同拍 → halt 优先
`default_nettype none

module tb_hazard;

    reg         id_ex_ctrl_mem_read;
    reg  [4:0]  id_ex_rd;
    reg         ex_mem_ctrl_mem_read;
    reg  [4:0]  ex_mem_rd;
    reg  [4:0]  if_id_rs1_addr;
    reg  [4:0]  if_id_rs2_addr;
    reg         redirect;
    reg         halt;

    wire        stall_if_id;
    wire        flush_if_id;
    wire        flush_id_ex;
    wire        pc_write;

    reg  [15:0] checks, errors;

    hazard u_dut (
        .id_ex_ctrl_mem_read (id_ex_ctrl_mem_read),
        .id_ex_rd            (id_ex_rd),
        .ex_mem_ctrl_mem_read(ex_mem_ctrl_mem_read),
        .ex_mem_rd           (ex_mem_rd),
        .if_id_rs1_addr      (if_id_rs1_addr),
        .if_id_rs2_addr      (if_id_rs2_addr),
        .redirect            (redirect),
        .halt                (halt),
        .stall_if_id         (stall_if_id),
        .flush_if_id         (flush_if_id),
        .flush_id_ex         (flush_id_ex),
        .pc_write            (pc_write)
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

    task apply_mem;
        input        mr;
        input [4:0]  rd;
        input        em_mr;
        input [4:0]  em_rd;
        input [4:0]  rs1;
        input [4:0]  rs2;
        input        redir;
        input        hlt;
        begin
            id_ex_ctrl_mem_read = mr;
            id_ex_rd            = rd;
            ex_mem_ctrl_mem_read = em_mr;
            ex_mem_rd            = em_rd;
            if_id_rs1_addr      = rs1;
            if_id_rs2_addr      = rs2;
            redirect            = redir;
            halt                = hlt;
            #1;
        end
    endtask

    // 老用例：默认 EX/MEM 里不是 load
    task apply;
        input        mr;
        input [4:0]  rd;
        input [4:0]  rs1;
        input [4:0]  rs2;
        input        redir;
        input        hlt;
        begin
            apply_mem(mr, rd, 1'b0, 5'd0, rs1, rs2, redir, hlt);
        end
    endtask

    initial begin
        checks = 16'd0; errors = 16'd0;

        // ---- H1 无冒险 ----
        apply(1'b0, 5'd5, 5'd1, 5'd2, 1'b0, 1'b0);
        chk(stall_if_id, 1'b0, "H1 stall_if_id");
        chk(flush_id_ex, 1'b0, "H1 flush_id_ex");
        chk(flush_if_id, 1'b0, "H1 flush_if_id");
        chk(pc_write,    1'b1, "H1 pc_write");

        // ---- H2 load-use 命中 rs1 ----
        apply(1'b1, 5'd5, 5'd5, 5'd2, 1'b0, 1'b0);
        chk(stall_if_id, 1'b1, "H2 stall_if_id");
        chk(flush_id_ex, 1'b1, "H2 flush_id_ex");
        chk(pc_write,    1'b0, "H2 pc_write");

        // ---- H3 撤销（抓 latch）----
        apply(1'b1, 5'd6, 5'd1, 5'd2, 1'b0, 1'b0);
        chk(stall_if_id, 1'b0, "H3 release stall_if_id");
        chk(flush_id_ex, 1'b0, "H3 release flush_id_ex");
        chk(pc_write,    1'b1, "H3 release pc_write");

        // ---- H4 load-use 命中 rs2 ----
        apply(1'b1, 5'd7, 5'd1, 5'd7, 1'b0, 1'b0);
        chk(stall_if_id, 1'b1, "H4 stall_if_id (rs2)");
        chk(flush_id_ex, 1'b1, "H4 flush_id_ex (rs2)");

        // ---- H5 redirect：要冲，但 PC 仍要写 target ----
        apply(1'b0, 5'd0, 5'd0, 5'd0, 1'b1, 1'b0);
        chk(flush_id_ex, 1'b1, "H5 redirect flush_id_ex");
        chk(flush_if_id, 1'b1, "H5 redirect flush_if_id");
        chk(pc_write,    1'b1, "H5 redirect pc_write");

        // ---- H6 halt ----
        apply(1'b0, 5'd0, 5'd0, 5'd0, 1'b0, 1'b1);
        chk(flush_id_ex, 1'b1, "H6 halt flush_id_ex");
        chk(pc_write,    1'b0, "H6 halt pc_write");

        // ---- H6b redirect 与 halt 同拍：EX 的跳转优先，ID 里是错路 halt ----
        apply(1'b0, 5'd0, 5'd0, 5'd0, 1'b1, 1'b1);
        chk(flush_id_ex, 1'b1, "H6b redirect+halt flush_id_ex");
        chk(flush_if_id, 1'b1, "H6b redirect+halt flush_if_id");
        chk(pc_write,    1'b1, "H6b redirect+halt pc_write (redirect wins)");

        // ---- H7 x0 不算依赖 ----
        apply(1'b1, 5'd0, 5'd0, 5'd0, 1'b0, 1'b0);
        chk(stall_if_id, 1'b0, "H7 x0 no stall");

        // ---- H8 不匹配 ----
        apply(1'b1, 5'd9, 5'd1, 5'd2, 1'b0, 1'b0);
        chk(stall_if_id, 1'b0, "H8 no match");

        // ---- H8b halt 与 load-use 同拍：halt 优先，不再 stall ----
        apply(1'b1, 5'd5, 5'd5, 5'd2, 1'b0, 1'b1);
        chk(stall_if_id, 1'b0, "H8b halt overrides lwstall");
        chk(flush_if_id, 1'b1, "H8b halt flush_if_id");
        chk(pc_write,    1'b0, "H8b halt pc_write");

        // ---- H9 EX/MEM 里的 load 命中 rs1：额外停一拍 ----
        apply_mem(1'b0, 5'd0, 1'b1, 5'd7, 5'd7, 5'd2, 1'b0, 1'b0);
        chk(stall_if_id, 1'b1, "H9 mem load stall rs1");
        chk(flush_id_ex, 1'b1, "H9 mem load flush_id_ex");
        chk(flush_if_id, 1'b0, "H9 mem load not flush_if_id");
        chk(pc_write,    1'b0, "H9 mem load pc_write");

        // ---- H10 EX/MEM 里的 load 命中 rs2 ----
        apply_mem(1'b0, 5'd0, 1'b1, 5'd7, 5'd1, 5'd7, 1'b0, 1'b0);
        chk(stall_if_id, 1'b1, "H10 mem load stall rs2");
        chk(flush_id_ex, 1'b1, "H10 mem load flush_id_ex");

        // ---- H11 EX/MEM 不是 load / rd=0：不 stall ----
        apply_mem(1'b0, 5'd0, 1'b0, 5'd7, 5'd7, 5'd7, 1'b0, 1'b0);
        chk(stall_if_id, 1'b0, "H11 not mem load no stall");
        apply_mem(1'b0, 5'd0, 1'b1, 5'd0, 5'd0, 5'd0, 1'b0, 1'b0);
        chk(stall_if_id, 1'b0, "H11b x0 mem load no stall");

        // ---- H12 mem load 与 redirect 同拍：PC 仍要写 target ----
        apply_mem(1'b0, 5'd0, 1'b1, 5'd7, 5'd7, 5'd2, 1'b1, 1'b0);
        chk(stall_if_id, 1'b1, "H12 mem load stall under redirect");
        chk(flush_id_ex, 1'b1, "H12 redirect flush_id_ex");
        chk(flush_if_id, 1'b1, "H12 redirect flush_if_id");
        chk(pc_write,    1'b1, "H12 redirect pc_write");

        // ---- H13 halt 与 mem load 同拍：halt 优先 ----
        apply_mem(1'b0, 5'd0, 1'b1, 5'd7, 5'd7, 5'd2, 1'b0, 1'b1);
        chk(stall_if_id, 1'b0, "H13 halt overrides mem load stall");
        chk(flush_if_id, 1'b1, "H13 halt flush_if_id");
        chk(pc_write,    1'b0, "H13 halt pc_write");

        if (errors == 16'd0)
            $display("PASS: hazard, %0d checks, 0 errors", checks);
        else
            $display("FAIL: hazard, %0d checks, %0d errors", checks, errors);
        $finish;
    end

endmodule

`default_nettype wire

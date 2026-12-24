`timescale 1ns / 1ps
// tb_forward_id.v - ID 阶段预先计算前递选择（带时钟）的自检
// 输入代表：
//   ID  : 当前正在 ID 的指令（id_rs1_addr / id_rs2_addr）
//   当前 EX  : 下一拍成为 EX/MEM 来源（id_ex_rd / id_ex_valid / ctrl）
//   当前 MEM : 下一拍成为 MEM/WB 来源（ex_mem_rd / ex_mem_valid / ctrl）
//
// 每个用例施加输入后等一个 posedge，再检查寄存后的 forward_rs*。
// 注意：forward_id 的 stall 必须接 id_ex.stall（mem_stall），不是 load-use stall。
`default_nettype none
`include "defines.vh"

module tb_forward_id;

    reg         clk;
    reg         rst;
    reg         stall;

    reg  [4:0]  id_rs1_addr;
    reg  [4:0]  id_rs2_addr;

    reg  [4:0]  id_ex_rd;
    reg         id_ex_valid;
    reg         id_ex_ctrl_reg_write;
    reg         id_ex_ctrl_mem_read;

    reg  [4:0]  ex_mem_rd;
    reg         ex_mem_valid;
    reg         ex_mem_ctrl_reg_write;
    reg         ex_mem_ctrl_mem_read;

    wire [1:0]  forward_rs1;
    wire [1:0]  forward_rs2;
    wire [1:0]  forward_store;

    reg  [15:0] checks;
    reg  [15:0] errors;

    forward_id u_dut (
        .clk                   (clk),
        .rst                   (rst),
        .stall                 (stall),
        .id_rs1_addr           (id_rs1_addr),
        .id_rs2_addr           (id_rs2_addr),
        .id_ex_rd              (id_ex_rd),
        .id_ex_valid           (id_ex_valid),
        .id_ex_ctrl_reg_write  (id_ex_ctrl_reg_write),
        .id_ex_ctrl_mem_read   (id_ex_ctrl_mem_read),
        .ex_mem_rd             (ex_mem_rd),
        .ex_mem_valid          (ex_mem_valid),
        .ex_mem_ctrl_reg_write (ex_mem_ctrl_reg_write),
        .ex_mem_ctrl_mem_read  (ex_mem_ctrl_mem_read),
        .forward_rs1           (forward_rs1),
        .forward_rs2           (forward_rs2),
        .forward_store         (forward_store)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task chk;
        input [31:0]     got;
        input [31:0]     exp;
        input [8*32-1:0] name;
        begin
            checks = checks + 16'd1;
            if (got !== exp) begin
                errors = errors + 16'd1;
                $display("FAIL @%0t [%0s] got=%0d exp=%0d", $time, name, got, exp);
            end
        end
    endtask

    // 在 negedge 施加一组“当前 EX/MEM + 当前 MEM/WB 来源”和 ID 指令地址，
    // 等下一个 posedge 后检查 forward_id 的寄存输出。
    task apply;
        input [4:0] rs1;
        input [4:0] rs2;
        input [4:0] ex_rd;      // 当前 EX（下一拍 EX/MEM）的 rd
        input [4:0] mem_rd;     // 当前 MEM（下一拍 WB）的 rd
        input       ex_v;
        input       ex_rw;
        input       ex_load;
        input       mem_v;
        input       mem_rw;
        input       mem_read;
        input       st;
        begin
            @(negedge clk);
            id_rs1_addr          = rs1;
            id_rs2_addr          = rs2;
            id_ex_rd             = ex_rd;
            id_ex_valid          = ex_v;
            id_ex_ctrl_reg_write = ex_rw;
            id_ex_ctrl_mem_read  = ex_load;
            ex_mem_rd            = mem_rd;
            ex_mem_valid         = mem_v;
            ex_mem_ctrl_reg_write= mem_rw;
            ex_mem_ctrl_mem_read = mem_read;
            stall                = st;
            @(posedge clk);
            #1;
        end
    endtask

    initial begin
        checks = 16'd0;
        errors = 16'd0;
        rst = 1'b1;
        stall = 1'b0;
        id_rs1_addr = 5'd0;
        id_rs2_addr = 5'd0;
        id_ex_rd = 5'd0;
        id_ex_valid = 1'b0;
        id_ex_ctrl_reg_write = 1'b0;
        id_ex_ctrl_mem_read = 1'b0;
        ex_mem_rd = 5'd0;
        ex_mem_valid = 1'b0;
        ex_mem_ctrl_reg_write = 1'b0;
        ex_mem_ctrl_mem_read = 1'b0;

        // T0 复位
        repeat (2) @(posedge clk);
        #1;
        chk(forward_rs1,   `FWD_NONE, "T0 reset rs1");
        chk(forward_rs2,   `FWD_NONE, "T0 reset rs2");
        chk(forward_store, `FWD_NONE, "T0 reset store");
        @(negedge clk);
        rst = 1'b0;

        // T1 全不匹配
        apply(5'd1, 5'd2, 5'd3, 5'd4, 1'b1, 1'b1, 1'b0, 1'b1, 1'b1, 1'b0, 1'b0);
        chk(forward_rs1,   `FWD_NONE, "T1 rs1 none");
        chk(forward_rs2,   `FWD_NONE, "T1 rs2 none");
        chk(forward_store, `FWD_NONE, "T1 store none");

        // T2 EX/MEM 命中 rs1
        apply(5'd5, 5'd2, 5'd5, 5'd9, 1'b1, 1'b1, 1'b0, 1'b1, 1'b1, 1'b0, 1'b0);
        chk(forward_rs1, `FWD_EX_MEM, "T2 rs1 ex_mem");
        chk(forward_rs2, `FWD_NONE,   "T2 rs2 none");

        // T3 MEM/WB 命中 rs1（ALU 结果，wb_sel=00）
        apply(5'd5, 5'd2, 5'd9, 5'd5, 1'b1, 1'b1, 1'b0, 1'b1, 1'b1, 1'b0, 1'b0);
        chk(forward_rs1, `FWD_MEM_WB, "T3 rs1 wb");

        // T3b MEM/WB JAL/JALR（wb_sel=10）也允许 WB 前递
        apply(5'd5, 5'd2, 5'd9, 5'd5, 1'b1, 1'b1, 1'b0, 1'b1, 1'b1, 1'b0, 1'b0);
        chk(forward_rs1, `FWD_MEM_WB, "T3b rs1 wb pc+4");

        // T4 两级都命中：EX/MEM 优先
        apply(5'd5, 5'd2, 5'd5, 5'd5, 1'b1, 1'b1, 1'b0, 1'b1, 1'b1, 1'b0, 1'b0);
        chk(forward_rs1, `FWD_EX_MEM, "T4 priority ex_mem");

        // T5 rs2 命中 EX/MEM，store 数据使用 rs2 的同一选择
        apply(5'd1, 5'd5, 5'd5, 5'd9, 1'b1, 1'b1, 1'b0, 1'b1, 1'b1, 1'b0, 1'b0);
        chk(forward_rs1,   `FWD_NONE,   "T5 rs1 none");
        chk(forward_rs2,   `FWD_EX_MEM, "T5 rs2 ex_mem");
        chk(forward_store, `FWD_EX_MEM, "T5 store follows rs2");

        // T6 rs2 命中 MEM/WB
        apply(5'd1, 5'd5, 5'd9, 5'd5, 1'b1, 1'b1, 1'b0, 1'b1, 1'b1, 1'b0, 1'b0);
        chk(forward_rs2,   `FWD_MEM_WB, "T6 rs2 wb");
        chk(forward_store, `FWD_MEM_WB, "T6 store wb");

        // T7 rd=x0 / rs=x0 不转发
        apply(5'd0, 5'd0, 5'd0, 5'd0, 1'b1, 1'b1, 1'b0, 1'b1, 1'b1, 1'b0, 1'b0);
        chk(forward_rs1,   `FWD_NONE, "T7 x0 rs1");
        chk(forward_rs2,   `FWD_NONE, "T7 x0 rs2");
        chk(forward_store, `FWD_NONE, "T7 x0 store");

        // T8 当前 EX valid=0：跳过 EX/MEM，仍可命中 WB
        apply(5'd5, 5'd1, 5'd5, 5'd5, 1'b0, 1'b1, 1'b0, 1'b1, 1'b1, 1'b0, 1'b0);
        chk(forward_rs1, `FWD_MEM_WB, "T8 ex invalid -> wb");

        // T9 当前 EX 是 load：不从 EX/MEM 转，可命中 WB
        apply(5'd5, 5'd1, 5'd5, 5'd5, 1'b1, 1'b1, 1'b1, 1'b1, 1'b1, 1'b0, 1'b0);
        chk(forward_rs1, `FWD_MEM_WB, "T9 ex load skips to wb");

        // T10 当前 MEM 是 load（下一拍 WB 是 load）：WB 不可前递
        apply(5'd5, 5'd1, 5'd9, 5'd5, 1'b1, 1'b1, 1'b0, 1'b1, 1'b1, 1'b1, 1'b0);
        chk(forward_rs1, `FWD_NONE, "T10 wb load blocked");

        // T11 ex_mem_valid=0：WB 不可前递
        apply(5'd5, 5'd1, 5'd9, 5'd5, 1'b1, 1'b1, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0);
        chk(forward_rs1, `FWD_NONE, "T11 wb invalid blocked");

        // T12 WB load 但 EX/MEM 命中：EX/MEM 仍然优先
        apply(5'd5, 5'd1, 5'd5, 5'd5, 1'b1, 1'b1, 1'b0, 1'b1, 1'b1, 1'b1, 1'b0);
        chk(forward_rs1, `FWD_EX_MEM, "T12 ex_mem beats wb load");

        // T13 stall=1 时保持上一次的 01；stall=0 后按新输入更新为 10
        apply(5'd5, 5'd1, 5'd9, 5'd5, 1'b1, 1'b1, 1'b0, 1'b1, 1'b1, 1'b0, 1'b1);
        chk(forward_rs1, `FWD_EX_MEM, "T13 stall holds");
        apply(5'd5, 5'd1, 5'd9, 5'd5, 1'b1, 1'b1, 1'b0, 1'b1, 1'b1, 1'b0, 1'b0);
        chk(forward_rs1, `FWD_MEM_WB, "T13b release updates");

        // T14 运行中复位
        @(negedge clk);
        rst = 1'b1;
        @(posedge clk);
        #1;
        chk(forward_rs1,   `FWD_NONE, "T14 async? sync rst rs1");
        chk(forward_rs2,   `FWD_NONE, "T14 rst rs2");
        chk(forward_store, `FWD_NONE, "T14 rst store");

        if (errors == 16'd0)
            $display("PASS: forward_id, %0d checks, 0 errors", checks);
        else
            $display("FAIL: forward_id, %0d checks, %0d errors", checks, errors);
        $finish;
    end

endmodule

`default_nettype wire

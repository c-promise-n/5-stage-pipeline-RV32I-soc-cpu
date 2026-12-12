`timescale 1ns/1ps
`include "defines.vh"

module tb_control_unit;
    reg [6:0] op;
    reg [2:0] func3;
    reg [6:0] func7;
    reg inst_20;

    wire [1:0] result_src;
    wire mem_write;
    wire [3:0] alu_control;
    wire alu_srcA;
    wire alu_srcB;
    wire [2:0] imm_src;
    wire reg_write;
    wire lsu_read;
    wire [2:0] lsu_func3;
    wire jump;
    wire jalr;
    wire is_branch;
    wire [2:0] branch_op;
    wire illegal_inst;
    wire halt;
    wire [1:0] halt_code;

    reg [15:0] checks;
    reg [15:0] errors;

    control_unit u_dut (
        .op(op),
        .func3(func3),
        .func7(func7),
        .inst_20(inst_20),
        .result_src(result_src),
        .mem_write(mem_write),
        .alu_control(alu_control),
        .alu_srcA(alu_srcA),
        .alu_srcB(alu_srcB),
        .imm_src(imm_src),
        .reg_write(reg_write),
        .lsu_read(lsu_read),
        .lsu_func3(lsu_func3),
        .jump(jump),
        .jalr(jalr),
        .is_branch(is_branch),
        .branch_op(branch_op),
        .illegal_inst(illegal_inst),
        .halt(halt),
        .halt_code(halt_code)
    );

    task chk;
        input [6:0]  in_op;
        input [2:0]  in_func3;
        input [6:0]  in_func7;
        input [1:0]  exp_result;
        input        exp_mem;
        input [3:0]  exp_alu;
        input        exp_srcA;
        input        exp_srcB;
        input [2:0]  exp_imm;
        input        exp_reg;
        input        exp_lsu_r;
        input        exp_jump;
        input        exp_jalr;
        input        exp_branch;
        input        exp_illegal;
        input [8*32-1:0] name;
        begin
            op = in_op;
            func3 = in_func3;
            func7 = in_func7;
            inst_20 = 1'b0;
            #1;
            checks = checks + 16'd1;
            if ((result_src !== exp_result) || (mem_write !== exp_mem) ||
                (alu_control !== exp_alu) || (alu_srcA !== exp_srcA) ||
                (alu_srcB !== exp_srcB) || (imm_src !== exp_imm) ||
                (reg_write !== exp_reg) || (lsu_read !== exp_lsu_r) ||
                (lsu_func3 !== in_func3) ||
                (jump !== exp_jump) || (jalr !== exp_jalr) ||
                (is_branch !== exp_branch) || (branch_op !== in_func3) ||
                (illegal_inst !== exp_illegal) ||
                (halt !== exp_illegal) ||
                (halt_code !== (exp_illegal ? 2'b11 : 2'b00))) begin
                errors = errors + 16'd1;
                $display("FAIL @%0t [%0s] op=%07b f3=%03b f7=%07b result=%b mem=%b alu=%h srcA=%b srcB=%b imm=%b reg=%b lsu_r=%b lsu_f3=%03b jump=%b jalr=%b branch=%b bop=%03b illegal=%b halt=%b halt_code=%b",
                         $time, name, op, func3, func7,
                         result_src, mem_write, alu_control, alu_srcA, alu_srcB,
                         imm_src, reg_write, lsu_read, lsu_func3,
                         jump, jalr, is_branch, branch_op, illegal_inst,
                         halt, halt_code);
            end
        end
    endtask

    task chk_system_halt;
        input in_inst_20;
        input [1:0] exp_halt_code;
        input [8*32-1:0] name;
        begin
            op = `INST_SYSTEM;
            func3 = `FUNC3_C_SYSTEM;
            func7 = 7'b0;
            inst_20 = in_inst_20;
            #1;
            checks = checks + 16'd1;
            if ((halt !== 1'b1) || (halt_code !== exp_halt_code) ||
                (illegal_inst !== 1'b0) || (reg_write !== 1'b0) ||
                (mem_write !== 1'b0) || (lsu_read !== 1'b0) ||
                (jump !== 1'b0) || (jalr !== 1'b0) ||
                (is_branch !== 1'b0)) begin
                errors = errors + 16'd1;
                $display("FAIL @%0t [%0s] inst_20=%b illegal=%b halt=%b halt_code=%b reg=%b mem=%b lsu_r=%b jump=%b jalr=%b branch=%b",
                         $time, name, inst_20, illegal_inst, halt, halt_code,
                         reg_write, mem_write, lsu_read, jump, jalr, is_branch);
            end
        end
    endtask

    initial begin
        checks = 16'd0;
        errors = 16'd0;

        chk(`INST_LOAD,3'b010,7'b0000000,2'b01,0,`ALU_ADD,0,1,`IMMSRC_I,1,1,0,0,0,0,"LW");
        chk(`INST_OP_IMM,3'b000,7'b0000000,2'b00,0,`ALU_ADD,0,1,`IMMSRC_I,1,0,0,0,0,0,"ADDI");
        chk(`INST_OP_IMM,3'b101,7'b0000000,2'b00,0,`ALU_SRL,0,1,`IMMSRC_I,1,0,0,0,0,0,"SRLI");
        chk(`INST_OP_IMM,3'b101,7'b0100000,2'b00,0,`ALU_SRA,0,1,`IMMSRC_I,1,0,0,0,0,0,"SRAI");
        chk(`INST_AUIPC,3'b000,7'b0000000,2'b00,0,`ALU_ADD,1,1,`IMMSRC_U,1,0,0,0,0,0,"AUIPC");
        chk(`INST_STORE,3'b010,7'b0000000,2'b00,1,`ALU_ADD,0,1,`IMMSRC_S,0,0,0,0,0,0,"SW");
        chk(`INST_OP,3'b000,7'b0000000,2'b00,0,`ALU_ADD,0,0,`IMMSRC_0,1,0,0,0,0,0,"ADD");
        chk(`INST_OP,3'b000,7'b0100000,2'b00,0,`ALU_SUB,0,0,`IMMSRC_0,1,0,0,0,0,0,"SUB");
        chk(`INST_OP,3'b101,7'b0100000,2'b00,0,`ALU_SRA,0,0,`IMMSRC_0,1,0,0,0,0,0,"SRA");
        chk(`INST_LUI,3'b000,7'b0000000,2'b00,0,`ALU_PASS_B,0,1,`IMMSRC_U,1,0,0,0,0,0,"LUI");
        chk(`INST_BRANCH,3'b101,7'b0000000,2'b00,0,`ALU_PASS_B,0,0,`IMMSRC_B,0,0,0,0,1,0,"BGE");
        chk(`INST_JALR,3'b000,7'b0000000,2'b10,0,`ALU_PASS_B,0,1,`IMMSRC_I,1,0,1,1,0,0,"JALR");
        chk(`INST_JAL,3'b000,7'b0000000,2'b10,0,`ALU_PASS_B,0,0,`IMMSRC_J,1,0,1,0,0,0,"JAL");

        chk(7'b1111111,3'b000,7'b0000000,2'b00,0,`ALU_PASS_B,0,0,`IMMSRC_0,0,0,0,0,0,1,"UNKNOWN OPCODE");
        chk(`INST_MISCMEM,3'b000,7'b0000000,2'b00,0,`ALU_PASS_B,0,0,`IMMSRC_0,0,0,0,0,0,0,"FENCE");
        chk(`INST_MISCMEM,3'b001,7'b0000000,2'b00,0,`ALU_PASS_B,0,0,`IMMSRC_0,0,0,0,0,0,0,"FENCE.I");
        chk(`INST_MISCMEM,3'b010,7'b0000000,2'b00,0,`ALU_PASS_B,0,0,`IMMSRC_0,0,0,0,0,0,1,"ILLEGAL MISC-MEM FUNCT3");
        chk_system_halt(1'b0,2'b01,"ECALL");
        chk_system_halt(1'b1,2'b10,"EBREAK");
        chk(`INST_SYSTEM,3'b001,7'b0000000,2'b00,0,`ALU_PASS_B,0,0,`IMMSRC_0,0,0,0,0,0,1,"CSR / ILLEGAL SYSTEM");

        // Illegal func3 encodings must disable the corresponding side effects.
        chk(`INST_LOAD,3'b011,7'b0000000,2'b00,0,`ALU_PASS_B,0,0,`IMMSRC_0,0,0,0,0,0,1,"ILLEGAL LOAD FUNCT3");
        chk(`INST_STORE,3'b011,7'b0000000,2'b00,0,`ALU_PASS_B,0,0,`IMMSRC_0,0,0,0,0,0,1,"ILLEGAL STORE FUNCT3");
        chk(`INST_BRANCH,3'b010,7'b0000000,2'b00,0,`ALU_PASS_B,0,0,`IMMSRC_0,0,0,0,0,0,1,"ILLEGAL BRANCH FUNCT3");
        chk(`INST_JALR,3'b001,7'b0000000,2'b00,0,`ALU_PASS_B,0,0,`IMMSRC_0,0,0,0,0,0,1,"ILLEGAL JALR FUNCT3");

        if (errors == 16'd0)
            $display("PASS: control_unit, %0d checks, 0 errors", checks);
        else
            $display("FAIL: control_unit, %0d checks, %0d errors", checks, errors);
        $finish;
    end
endmodule

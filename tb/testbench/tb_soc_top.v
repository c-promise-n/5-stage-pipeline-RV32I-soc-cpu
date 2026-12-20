`timescale 1ns/1ps
`default_nettype none

module tb_soc_top;

    localparam integer MAX_CYCLES = 50000;
    localparam real UART_BIT_NS = 1.0e9 / 115200.0;

    reg clk;
    reg rst;
    wire uart_tx;
    wire exit_valid;
    wire [31:0] exit_code;

    reg benchmark_active;
    integer errors;
    integer elapsed_cycles;
    integer retired_instructions;
    integer uart_stall_cycles;
    integer load_use_stall_cycles;
    integer branch_redirects;
    integer ram_read_count;
    integer ram_write_count;
    integer invalid_uart_addr_count;
    integer invalid_uart_strb_count;
    integer timeout;

    reg last_wb_valid;
    reg [31:0] last_wb_pc_plus4;

    reg uart_rx_active;
    reg [7:0] uart_rx_shift;
    reg [7:0] uart_rx_byte;
    reg [7:0] uart_rx_first_byte;
    integer uart_rx_count;
    integer uart_decode_errors;
    integer uart_bit_index;
    integer uart_timeout;

    reg [31:0] benchmark_rom [0:255];
    integer i;

    soc_top dut (
        .clk(clk),
        .rst(rst),
        .uart_tx(uart_tx),
        .exit_valid(exit_valid),
        .exit_code(exit_code)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    function [31:0] enc_addi;
        input [4:0] rd;
        input [4:0] rs1;
        input [11:0] imm;
        begin
            enc_addi = {imm, rs1, 3'b000, rd, 7'b0010011};
        end
    endfunction

    function [31:0] enc_add;
        input [4:0] rd;
        input [4:0] rs1;
        input [4:0] rs2;
        begin
            enc_add = {7'b0000000, rs2, rs1, 3'b000, rd, 7'b0110011};
        end
    endfunction

    function [31:0] enc_lw;
        input [4:0] rd;
        input [4:0] rs1;
        input [11:0] imm;
        begin
            enc_lw = {imm, rs1, 3'b010, rd, 7'b0000011};
        end
    endfunction

    function [31:0] enc_store;
        input [4:0] rs1;
        input [4:0] rs2;
        input [11:0] imm;
        input [2:0] funct3;
        begin
            enc_store = {imm[11:5], rs2, rs1, funct3,
                         imm[4:0], 7'b0100011};
        end
    endfunction

    function [31:0] enc_branch;
        input [4:0] rs1;
        input [4:0] rs2;
        input [12:0] imm;
        input [2:0] funct3;
        begin
            enc_branch = {imm[12], imm[10:5], rs2, rs1, funct3,
                          imm[4:1], imm[11], 7'b1100011};
        end
    endfunction

    function [31:0] enc_lui;
        input [4:0] rd;
        input [19:0] imm;
        begin
            enc_lui = {imm, rd, 7'b0110111};
        end
    endfunction

    task check32;
        input [31:0] got;
        input [31:0] expected;
        input [511:0] label;
        begin
            if (got !== expected) begin
                errors = errors + 1;
                $display("FAIL @%0t [%0s] got=%08h expected=%08h",
                         $time, label, got, expected);
            end else begin
                $display("PASS @%0t [%0s] got=%08h", $time, label, got);
            end
        end
    endtask

    task check1;
        input got;
        input expected;
        input [511:0] label;
        begin
            if (got !== expected) begin
                errors = errors + 1;
                $display("FAIL @%0t [%0s] got=%b expected=%b",
                         $time, label, got, expected);
            end else begin
                $display("PASS @%0t [%0s] got=%b", $time, label, got);
            end
        end
    endtask

    always @(posedge clk) begin
        if (rst) begin
            elapsed_cycles = 0;
            retired_instructions = 0;
            uart_stall_cycles = 0;
            load_use_stall_cycles = 0;
            branch_redirects = 0;
            ram_read_count = 0;
            ram_write_count = 0;
            invalid_uart_addr_count = 0;
            invalid_uart_strb_count = 0;
            last_wb_valid = 1'b0;
            last_wb_pc_plus4 = 32'd0;
        end else if (benchmark_active) begin
            elapsed_cycles = elapsed_cycles + 1;

            if (dut.u_cpu_top.mem_stall === 1'b1)
                uart_stall_cycles = uart_stall_cycles + 1;
            if (dut.u_cpu_top.stall_if_id_hazard === 1'b1)
                load_use_stall_cycles = load_use_stall_cycles + 1;
            if (dut.u_cpu_top.ex_branch_taken === 1'b1 &&
                dut.u_cpu_top.pc_write === 1'b1)
                branch_redirects = branch_redirects + 1;
            if (dut.ram_we === 1'b1)
                ram_write_count = ram_write_count + 1;
            if (dut.invalid_uart_addr !== 1'b0)
                invalid_uart_addr_count = invalid_uart_addr_count + 1;
            if (dut.invalid_uart_strb !== 1'b0)
                invalid_uart_strb_count = invalid_uart_strb_count + 1;
            if (dut.u_cpu_top.ex_mem_valid === 1'b1 &&
                dut.u_cpu_top.ex_mem_ctrl_mem_read === 1'b1)
                ram_read_count = ram_read_count + 1;

            // WB holds its transaction during backpressure; count each PC once
            // until the in-order writeback stage advances to another instruction.
            if (dut.u_cpu_top.wb_pipe_valid === 1'b1) begin
                if (!last_wb_valid ||
                    dut.u_cpu_top.wb_pipe_pc_plus4 != last_wb_pc_plus4)
                    retired_instructions = retired_instructions + 1;
                last_wb_valid = 1'b1;
                last_wb_pc_plus4 = dut.u_cpu_top.wb_pipe_pc_plus4;
            end else begin
                last_wb_valid = 1'b0;
            end
        end
    end

    always @(negedge uart_tx) begin
        if (!rst && !uart_rx_active) begin
            uart_rx_active = 1'b1;
            #(UART_BIT_NS / 2.0);
            if (uart_tx !== 1'b0)
                uart_decode_errors = uart_decode_errors + 1;

            #(UART_BIT_NS);
            for (uart_bit_index = 0; uart_bit_index < 8;
                 uart_bit_index = uart_bit_index + 1) begin
                uart_rx_shift[uart_bit_index] = uart_tx;
                #(UART_BIT_NS);
            end

            if (uart_tx !== 1'b1)
                uart_decode_errors = uart_decode_errors + 1;
            if (uart_rx_count == 0)
                uart_rx_first_byte = uart_rx_shift;
            uart_rx_byte = uart_rx_shift;
            uart_rx_count = uart_rx_count + 1;
            uart_rx_active = 1'b0;
        end
    end

    initial begin
        clk = 1'b0;
        rst = 1'b1;
        benchmark_active = 1'b0;
        errors = 0;
        uart_rx_active = 1'b0;
        uart_rx_shift = 8'd0;
        uart_rx_byte = 8'd0;
        uart_rx_first_byte = 8'd0;
        uart_rx_count = 0;
        uart_decode_errors = 0;
        uart_bit_index = 0;

        for (i = 0; i < 256; i = i + 1)
            benchmark_rom[i] = 32'h00000013;

        benchmark_rom[0]  = enc_addi(5'd1, 5'd0, 12'd8);
        benchmark_rom[1]  = enc_addi(5'd2, 5'd0, 12'd0);
        benchmark_rom[2]  = enc_addi(5'd3, 5'd0, 12'd0);
        benchmark_rom[3]  = enc_addi(5'd2, 5'd2, 12'd1);
        benchmark_rom[4]  = enc_add(5'd3, 5'd3, 5'd2);
        benchmark_rom[5]  = enc_branch(5'd2, 5'd1, 13'h1ff8, 3'b100);
        benchmark_rom[6]  = enc_store(5'd0, 5'd3, 12'd256, 3'b010);
        benchmark_rom[7]  = enc_lw(5'd4, 5'd0, 12'd256);
        benchmark_rom[8]  = enc_addi(5'd5, 5'd0, 12'd1);
        benchmark_rom[9]  = enc_add(5'd6, 5'd4, 5'd5);
        benchmark_rom[10] = enc_store(5'd0, 5'd6, 12'd260, 3'b010);
        benchmark_rom[11] = enc_lw(5'd7, 5'd0, 12'd260);
        benchmark_rom[12] = enc_addi(5'd8, 5'd7, 12'd0);
        benchmark_rom[13] = enc_branch(5'd8, 5'd6, 13'd8, 3'b000);
        benchmark_rom[14] = enc_store(5'd0, 5'd8, 12'd264, 3'b010);
        benchmark_rom[15] = enc_lui(5'd2, 20'h80000);
        benchmark_rom[16] = enc_store(5'd2, 5'd8, 12'd0, 3'b000);
        benchmark_rom[17] = enc_addi(5'd9, 5'd0, 12'h0a5);
        benchmark_rom[18] = enc_store(5'd2, 5'd9, 12'd0, 3'b000);
        benchmark_rom[19] = enc_lui(5'd10, 20'h80002);
        benchmark_rom[20] = enc_store(5'd10, 5'd8, 12'd16, 3'b010);
        benchmark_rom[21] = 32'h00100073;

        #1;
        for (i = 0; i < 22; i = i + 1)
            dut.u_unified_ram.mem[i] = benchmark_rom[i];

        repeat (5) @(posedge clk);
        @(negedge clk);
        rst = 1'b0;
        benchmark_active = 1'b1;

        timeout = 0;
        while (dut.u_cpu_top.halt_reg !== 1'b1 &&
               timeout < MAX_CYCLES) begin
            @(posedge clk);
            timeout = timeout + 1;
        end
        repeat (6) @(posedge clk);
        benchmark_active = 1'b0;

        uart_timeout = 0;
        while (uart_rx_count < 2 && uart_timeout < MAX_CYCLES) begin
            @(posedge clk);
            uart_timeout = uart_timeout + 1;
        end
        #1;

        check1(exit_valid, 1'b1, "SoC reached exit register");
        check32(exit_code, 32'd37, "exit code reflects benchmark result");
        check32(dut.u_unified_ram.mem[64], 32'd36,
                "loop accumulation stored to RAM");
        check32(dut.u_unified_ram.mem[65], 32'd37,
                "dependent load/add result stored to RAM");
        check32(dut.u_unified_ram.mem[66], 32'd0,
                "taken branch suppressed wrong-path store");
        check32({24'd0, uart_rx_first_byte}, 32'd37,
                "first UART serial frame decoded");
        check32({24'd0, uart_rx_byte}, 32'h000000a5,
                "second UART serial frame decoded");
        check1(uart_rx_count == 2, 1'b1, "exactly two UART frames sent");
        check1(uart_decode_errors == 0, 1'b1, "UART start/stop framing valid");
        check1(invalid_uart_addr_count == 0, 1'b1,
               "no invalid UART address was issued");
        check1(invalid_uart_strb_count == 0, 1'b1,
               "no invalid UART byte strobe was issued");
        check1(timeout < MAX_CYCLES, 1'b1, "benchmark completed before timeout");
        check1(uart_timeout < MAX_CYCLES, 1'b1,
               "UART frames completed before timeout");
        check1(retired_instructions > 0, 1'b1, "instructions retired");
        check1(elapsed_cycles >= retired_instructions, 1'b1,
               "single-issue IPC does not exceed one");
        check1(elapsed_cycles > uart_stall_cycles, 1'b1,
               "core made progress outside UART backpressure");
        check1(uart_stall_cycles > 0, 1'b1, "UART backpressure was exercised");
        check1(load_use_stall_cycles > 0, 1'b1,
               "load-use interlock was exercised");
        check1(branch_redirects > 0, 1'b1, "taken branches were exercised");
        check1(ram_read_count >= 2, 1'b1, "RAM reads were exercised");
        check1(ram_write_count == 2, 1'b1, "only valid RAM stores committed");

        if (retired_instructions > 0 && elapsed_cycles > uart_stall_cycles) begin
            $display("BENCHMARK: cycles=%0d retired=%0d CPI=%0.3f IPC=%0.3f MIPS=%0.3f",
                     elapsed_cycles, retired_instructions,
                     1.0 * elapsed_cycles / retired_instructions,
                     1.0 * retired_instructions / elapsed_cycles,
                     100.0 * retired_instructions / elapsed_cycles);
            $display("BENCHMARK: core_cycles=%0d core_CPI=%0.3f core_IPC=%0.3f core_MIPS=%0.3f",
                     elapsed_cycles - uart_stall_cycles,
                     1.0 * (elapsed_cycles - uart_stall_cycles) /
                         retired_instructions,
                     1.0 * retired_instructions /
                         (elapsed_cycles - uart_stall_cycles),
                     100.0 * retired_instructions /
                         (elapsed_cycles - uart_stall_cycles));
            $display("BENCHMARK: UART_stall_cycles=%0d load_use_stall_cycles=%0d branches=%0d RAM_reads=%0d RAM_writes=%0d",
                     uart_stall_cycles, load_use_stall_cycles,
                     branch_redirects, ram_read_count, ram_write_count);
        end else begin
            errors = errors + 1;
            $display("FAIL: benchmark counters are invalid");
        end

        if (errors == 0)
            $display("PASS: tb_soc_top, 0 errors");
        else
            $display("FAIL: tb_soc_top, %0d errors", errors);
        $finish;
    end

endmodule

`default_nettype wire

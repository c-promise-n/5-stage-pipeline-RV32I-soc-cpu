`timescale 1ns/1ps
// 回显测试显式选择回显镜像，独立于演示分支的综合默认值。
module tb_board;
    localparam real BIT_NS = 1.0e9 / 115200;
    reg clk = 0, rst = 1, rx = 1;
    wire tx;
    always #5 clk = ~clk;
    soc_top #(.RAM_INIT_FILE("../../../../sw/build/main.hex")) dut (.clk(clk), .rst(rst), .uart_rx(rx), .uart_tx(tx));

    always @(posedge clk) begin
        if (!rst && !dut.rst_sync) begin
            if (dut.invalid_uart_addr || dut.invalid_uart_strb)
                $fatal(1, "Invalid UART access");
            if (dut.exit_valid || dut.u_cpu_top.halt_reg)
                $fatal(1, "Unexpected exit/halt at PC=%h", dut.inst_addr);
            if (dut.u_uart_top.rx_fifo_pop && dut.u_uart_top.rx_fifo_empty)
                $fatal(1, "Read from empty FIFO");
        end
    end

    task automatic send_byte(input [7:0] value);
        integer i;
        begin
            rx = 0;
            #(BIT_NS);
            for (i = 0; i < 8; i = i + 1) begin
                rx = value[i];
                #(BIT_NS);
            end
            rx = 1;
            #(BIT_NS);
        end
    endtask

    task automatic expect_byte(input [7:0] expected);
        integer i;
        reg [7:0] value;
        begin
            @(negedge tx);
            #(BIT_NS / 2);
            if (tx !== 0) $fatal(1, "Bad start bit");
            for (i = 0; i < 8; i = i + 1) begin
                #(BIT_NS);
                value[i] = tx;
            end
            #(BIT_NS);
            if (tx !== 1) $fatal(1, "Bad stop bit");
            if (value !== expected)
                $fatal(1, "UART got %h expected %h", value, expected);
        end
    endtask

    task automatic boot;
        string banner;
        integer i;
        begin
            rst = 1;
            repeat (8) @(negedge clk);
            rst = 0;
            banner = "RV32I RAM OK\015\012Echo ready\015\012";
            for (i = 0; i < banner.len(); i = i + 1)
                expect_byte(banner[i]);
        end
    endtask

    initial begin
        #10000000;
        $fatal(1, "Timeout at PC=%h", dut.inst_addr);
    end

    initial begin
        boot();
        fork
            begin
                send_byte("A");
                send_byte(8'h00);
                send_byte(8'hff);
                send_byte(8'ha5);
            end
            begin
                expect_byte("A");
                expect_byte(8'h00);
                expect_byte(8'hff);
                expect_byte(8'ha5);
            end
        join
        boot();
        $display("PASS: board boot, UART echo and warm reset");
        $finish;
    end
endmodule

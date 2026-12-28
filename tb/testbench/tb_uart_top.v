`timescale 1ns/1ps

module tb_uart_top;
    localparam integer CLK_PERIOD_NS = 10;
    localparam integer CLK_FREQ_HZ = 100_000_000;
    localparam integer TEST_BAUD_RATE = 1_000_000;
    localparam integer BIT_CYCLES = CLK_FREQ_HZ / TEST_BAUD_RATE;

    reg clk_100MHz;
    reg rst;
    reg rx_i;
    reg [31:0] addr;
    reg [31:0] wdata;
    reg [3:0] strb;
    reg bus_we;
    reg bus_re;

    wire [31:0] rdata;
    wire invalid_addr;
    wire invalid_strb;
    wire tx_o;

    integer errors;
    integer i;

    uart_top #(
        .BAUD_RATE(TEST_BAUD_RATE)
    ) dut (
        .clk_100MHz(clk_100MHz),
        .rst(rst),
        .rx_i(rx_i),
        .addr(addr),
        .wdata(wdata),
        .strb(strb),
        .bus_we(bus_we),
        .bus_re(bus_re),
        .rdata(rdata),
        .invalid_addr(invalid_addr),
        .invalid_strb(invalid_strb),
        .tx_o(tx_o)
    );

    always #(CLK_PERIOD_NS / 2) clk_100MHz = ~clk_100MHz;

    task check;
        input condition;
        input [8*80-1:0] name;
        begin
            if (condition !== 1'b1) begin
                errors = errors + 1;
                $display("FAIL [%0s] time=%0t", name, $time);
            end else begin
                $display("PASS [%0s] time=%0t", name, $time);
            end
        end
    endtask

    task write_tx;
        input [31:0] data;
        input [3:0] byte_strobe;
        begin
            @(negedge clk_100MHz);
            addr = 32'h8000_0000;
            wdata = data;
            strb = byte_strobe;
            bus_we = 1'b1;
            bus_re = 1'b0;
            #1;
            check(invalid_addr == 1'b0, "TX write address accepted");
            check(invalid_strb == (byte_strobe != 4'b0001),
                  "TX write strobe status");
            @(negedge clk_100MHz);
            bus_we = 1'b0;
            strb = 4'b0000;
        end
    endtask

    task wait_for_tx_start;
        integer timeout;
        begin
            timeout = 0;
            while ((tx_o !== 1'b0) && (timeout < BIT_CYCLES * 4)) begin
                @(posedge clk_100MHz);
                #1;
                timeout = timeout + 1;
            end
            check(timeout < BIT_CYCLES * 4, "TX start bit observed");
        end
    endtask

    task wait_bit_centers;
        input integer cycles;
        begin
            repeat (cycles) @(posedge clk_100MHz);
            #1;
        end
    endtask

    initial begin
        clk_100MHz = 1'b0;
        rst = 1'b1;
        rx_i = 1'b1;
        addr = 32'b0;
        wdata = 32'b0;
        strb = 4'b0;
        bus_we = 1'b0;
        bus_re = 1'b0;
        errors = 0;

        repeat (4) @(negedge clk_100MHz);
        rst = 1'b0;
        repeat (2) @(posedge clk_100MHz);
        addr = 32'h8000_0008;
        strb = 4'b0001;
        bus_re = 1'b1;
        #1;
        check(tx_o == 1'b1, "TX line idles high after reset");
        check(rdata[31:3] == 29'b0, "Idle status upper bits are zero");
        check(rdata[2:1] == 2'b01, "Idle status reports RX FIFO empty");
        check(rdata[0] == 1'b0, "Idle status reports TX not busy");
        check(invalid_addr == 1'b0, "No invalid address while bus idle");
        check(invalid_strb == 1'b0, "No invalid strobe while bus idle");
        bus_re = 1'b0;

        write_tx(32'h0000_00A6, 4'b0010);
        repeat (4) @(posedge clk_100MHz);
        #1;
        check(tx_o == 1'b1, "Invalid strobe does not start TX");
        check(rdata[0] == 1'b0, "Invalid strobe leaves TX idle");

        @(negedge clk_100MHz);
        addr = 32'h8000_000c;
        wdata = 32'h0000_005A;
        strb = 4'b0001;
        bus_we = 1'b1;
        #1;
        check(invalid_addr == 1'b1, "Unmapped UART address reported");
        @(negedge clk_100MHz);
        bus_we = 1'b0;
        strb = 4'b0000;
        repeat (4) @(posedge clk_100MHz);
        #1;
        check(tx_o == 1'b1, "Invalid address does not start TX");
        check(rdata[0] == 1'b0, "Invalid address leaves TX idle");

        write_tx(32'h0000_00A6, 4'b0001);
        wait_for_tx_start();

        wait_bit_centers(BIT_CYCLES / 2);
        check(tx_o == 1'b0, "Start bit center is low");

        for (i = 0; i < 8; i = i + 1) begin
            wait_bit_centers(BIT_CYCLES);
            check(tx_o == ((8'hA6 >> i) & 1'b1),
                  "Data bit matches LSB-first byte");
        end

        wait_bit_centers(BIT_CYCLES);
        check(tx_o == 1'b1, "Stop bit is high");

        addr = 32'h8000_0008;
        strb = 4'b0001;
        bus_re = 1'b1;
        #1;
        check(rdata[31:3] == 29'b0, "Status register upper bits are zero");
        check(rdata[2:1] == 2'b01, "Status reports RX FIFO empty");
        check(rdata[0] == 1'b1, "Status reports TX busy during frame");

        i = 0;
        while ((rdata[0] !== 1'b0) && (i < BIT_CYCLES * 4)) begin
            @(posedge clk_100MHz);
            #1;
            i = i + 1;
        end
        check(rdata[0] == 1'b0, "TX eventually returns to idle");
        check(tx_o == 1'b1, "TX line remains high after frame");

        bus_re = 1'b0;
        if (errors == 0)
            $display("PASS: uart_top_tb");
        else
            $display("FAIL: uart_top_tb, %0d errors", errors);
        $finish;
    end
endmodule
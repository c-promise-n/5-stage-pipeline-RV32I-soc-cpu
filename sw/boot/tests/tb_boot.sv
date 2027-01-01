`timescale 1ns/1ps
module tb_boot;
    reg clk = 0, rst = 1, rx = 1;
    wire tx;
    always #5 clk = ~clk;
`ifdef TEST_SEG_LED
    reg left = 0, right = 0;
    wire [9:0] led;
    wire [6:0] seg;
    wire [3:0] an;
    wire dp;
    soc_top dut (.clk(clk),.rst(rst),.uart_rx(rx),.uart_tx(tx),
                 .btn_left(left),.btn_right(right),.led(led),.seg_n(seg),.an_n(an),.dp_n(dp));

    task automatic check_digits(input [27:0] patterns, input bit high_half);
        reg [3:0] seen;
        integer digit;
        begin
            seen = 0;
            repeat (100001) begin
                @(negedge clk);
                for (digit=0;digit<4;digit=digit+1)
                    if (an === ~(4'b0001 << digit)) begin
                        seen[digit] = 1;
                        if (seg !== patterns[digit*7+:7] || dp !== !(high_half && digit==0))
                            $fatal(1,"Digit %0d wrong: seg=%b dp=%b",digit,seg,dp);
                    end
            end
            if (seen!==4'hf) $fatal(1,"Incomplete scan: %b",seen);
        end
    endtask
`else
    soc_top dut (.clk(clk),.rst(rst),.uart_rx(rx),.uart_tx(tx));
`endif
    localparam real BIT_NS = 1.0e9 / 115200;
    integer fd, op, i, k, received = 0, checked = 0;
    reg [7:0] byte_out;
    reg [7:0] capture [0:4095];
    integer started = 0, writes = 0, completed = 0;
    reg [31:0] expected_exit, last_exit = 0;
    always @(posedge clk) if (!rst && !dut.rst_sync) begin
        if (dut.exit_valid !== (writes != 0) || dut.exit_code !== last_exit)
            $fatal(1,"Bad exit latch: valid=%b code=%h",dut.exit_valid,dut.exit_code);
        if (dut.exit_we) begin
            if (writes >= started || dut.exit_wstrb !== 4'hf)
                $fatal(1,"Unexpected/partial exit write at PC=%h",dut.inst_addr);
            writes <= writes+1;
            last_exit <= dut.exit_wdata;
        end
`ifdef TEST_SEG_LED
        if (led[9] !== dut.exit_valid || led[1] || (!dut.exit_valid && seg !== 7'h3f))
            $fatal(1,"Unexpected display or LED status");
`endif
        if (dut.u_cpu_top.halt_reg || dut.invalid_uart_strb ||
            dut.invalid_uart_addr || dut.u_uart_top.rx_fifo_full)
            $fatal(1,"Halt/invalid UART/FIFO full, PC=%h",dut.inst_addr);
    end
    always @(negedge tx) if (!rst) begin
        #(BIT_NS/2);
        if (tx !== 0) $fatal(1,"start bit");
        for(i=0;i<8;i=i+1) begin #(BIT_NS); byte_out[i]=tx; end
        #(BIT_NS);
        if (tx !== 1 || received>=4096) $fatal(1,"stop bit/capture overflow");
        capture[received]=byte_out;
        received=received+1;
        $write("%c",byte_out);
        if (byte_out==10) $fflush();
    end
    initial begin
        fd=$fopen("../../sw/build/boot/vectors.txt","r");
        if (fd==0) $fatal(1,"Missing vectors");
        repeat(8) @(negedge clk);
        rst=0;
        while($fscanf(fd,"%x",op)==1) begin
            if(op==32'h201) begin
                if(started!=completed) $fatal(1,"Missing exit before next run");
                started=started+1;
            end else if(op==32'h200) begin
                if($fscanf(fd,"%x",expected_exit)!=1) $fatal(1,"Missing expected exit");
                // The first byte of the EXIT frame must follow the MMIO write.
                wait(received>checked);
                completed=completed+1;
                if(writes!=completed || !dut.exit_valid || dut.exit_code!==expected_exit)
                    $fatal(1,"Run %0d: expected %h got %h (%0d writes)",
                           completed,expected_exit,dut.exit_code,writes);
            end else if(op[8]) begin
                wait(received>checked);
                if (capture[checked]!==op[7:0])
                    $fatal(1,"TX[%0d] expected %h got %h",checked,op[7:0],capture[checked]);
                checked=checked+1;
            end else begin
                rx=0; #(BIT_NS);
                for(k=0;k<8;k=k+1) begin rx=op[k]; #(BIT_NS); end
                rx=1; #(BIT_NS);
            end
        end
        if(checked<100 || received!=checked) $fatal(1,"Incomplete transcript");
        if(completed==0 || writes!=started || writes!=completed)
            $fatal(1,"Expected one exit write per program");
`ifdef TEST_SEG_LED
        if(last_exit!==32'h12345678) $fatal(1,"Missing display case");
        check_digits({7'h12,7'h02,7'h78,7'h00},0); // 5678
        right=1; repeat(900000) @(negedge clk); right=0;
        check_digits({7'h79,7'h24,7'h30,7'h19},1); // 1234
        left=1; repeat(900000) @(negedge clk); left=0;
        check_digits({7'h12,7'h02,7'h78,7'h00},0);
        $display("PASS display: ---- -> 5678 -> 1234 + DP -> 5678");
`endif
        $display("PASS boot UART: %0d bytes checked, %0d exit writes",checked,writes);
        $finish;
    end
    initial begin
        repeat(100) #100000000;
        $fatal(1,"Timeout PC=%h, bytes=%0d",dut.inst_addr,received);
    end
endmodule

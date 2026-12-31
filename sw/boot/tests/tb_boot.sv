`timescale 1ns/1ps
module tb_boot;
    reg clk = 0, rst = 1, rx = 1;
    wire tx;
    always #5 clk = ~clk;
    soc_top dut (.clk(clk),.rst(rst),.uart_rx(rx),.uart_tx(tx));
    localparam real BIT_NS = 1.0e9 / 115200;
    integer fd, op, i, k, received = 0, checked = 0;
    reg [7:0] byte_out;
    reg [7:0] capture [0:4095];
    always @(posedge clk) if (!rst && !dut.rst_sync)
        if (dut.u_cpu_top.halt_reg || dut.exit_valid || dut.invalid_uart_strb ||
            dut.invalid_uart_addr || dut.u_uart_top.rx_fifo_full)
            $fatal(1,"Halt/exit/invalid UART/FIFO full, PC=%h",dut.inst_addr);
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
        fd=$fopen("vectors.txt","r");
        if (fd==0) $fatal(1,"Missing vectors");
        repeat(8) @(negedge clk);
        rst=0;
        while($fscanf(fd,"%x",op)==1) begin
            if(op[8]) begin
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
        $display("PASS boot UART: %0d bytes checked",checked);
        $finish;
    end
    initial begin
        repeat(100) #100000000;
        $fatal(1,"Timeout PC=%h, bytes=%0d",dut.inst_addr,received);
    end
endmodule

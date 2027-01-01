`timescale 1ns/1ps
`default_nettype none

module soc_top #(
    parameter RAM_INIT_FILE = `ifdef SYNTHESIS "../../sw/boot/boot.hex" `else "" `endif
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        uart_rx,
    output wire        uart_tx,
    input  wire        btn_left,
    input  wire        btn_right,
    output wire [9:0]  led,
    output wire [6:0]  seg_n,
    output wire [3:0]  an_n,
    output wire        dp_n
);
    localparam CLK_FREQ_HZ = 100_000_000;
    //debug signals-------
    wire invalid_uart_addr;
    wire invalid_uart_strb;
    wire [31:0] exit_code;
    wire exit_valid;
    wire cpu_halted;
    wire mem_activity;
    wire wb_reg_write_active;
    wire mem_stall_active;
    wire load_use_stall;
    wire branch_redirect;
    wire illegal_instruction;
    //---------------------

    wire [31:0] inst_addr;
    wire [31:0] inst_data;

    wire [31:0] ram_addr;
    wire [31:0] ram_wdata;
    wire [3:0]  ram_wstrb;
    wire        ram_we;
    wire [31:0] ram_rdata;

    wire [31:0] uart_addr;
    wire [31:0] uart_wdata;
    wire [3:0]  uart_wstrb;
    wire        uart_we;
    wire        uart_re;
    wire [31:0] uart_rdata;

    wire        exit_we;
    wire [3:0]  exit_wstrb;
    wire [31:0] exit_wdata;

    wire rst_sync;

    reset_sync u_reset_sync (
        .clk      (clk),
        .rst      (rst),
        .rst_sync (rst_sync)
    );

    cpu_top u_cpu_top (
        .clk        (clk),
        .rst        (rst_sync),
        .inst_addr  (inst_addr),
        .inst_data  (inst_data),
        .ram_addr   (ram_addr),
        .ram_wdata  (ram_wdata),
        .ram_wstrb  (ram_wstrb),
        .ram_we     (ram_we),
        .ram_rdata  (ram_rdata),
        .uart_addr  (uart_addr),
        .uart_wdata (uart_wdata),
        .uart_wstrb (uart_wstrb),
        .uart_we    (uart_we),
        .uart_re    (uart_re),
        .uart_rdata (uart_rdata),
        .exit_we    (exit_we),
        .exit_wstrb (exit_wstrb),
        .exit_wdata (exit_wdata),
        .cpu_halted (cpu_halted),
        .mem_activity(mem_activity),
        .wb_reg_write_active(wb_reg_write_active),
        .mem_stall_active(mem_stall_active),
        .load_use_stall(load_use_stall),
        .branch_redirect(branch_redirect),
        .illegal_instruction(illegal_instruction)
    );

    unified_ram #(
        .INIT_FILE (RAM_INIT_FILE)
    ) u_unified_ram (
        .clk       (clk),
        .if_addr   (inst_addr),
        .if_rdata  (inst_data),
        .data_addr (ram_addr),
        .data_wdata(ram_wdata),
        .data_wstrb(ram_wstrb),
        .data_we   (ram_we),
        .data_rdata(ram_rdata)
    );

    uart_top u_uart_top (
        .clk_100MHz (clk),
        .rst        (rst_sync),
        .rx_i       (uart_rx),
        .addr       (uart_addr),
        .wdata      (uart_wdata),
        .strb       (uart_wstrb),
        .bus_we     (uart_we),
        .bus_re     (uart_re),
        .rdata      (uart_rdata),
        .invalid_addr(invalid_uart_addr),
        .invalid_strb(invalid_uart_strb),
        .tx_o       (uart_tx)
    );

    exit_reg u_exit_reg (
        .clk        (clk),
        .rst        (rst_sync),
        .we         (exit_we),
        .wstrb      (exit_wstrb),
        .wdata      (exit_wdata),
        .exit_valid (exit_valid),
        .exit_code  (exit_code)
    );

    seg_led #(
        .CLK_FREQ_HZ (CLK_FREQ_HZ)
    ) u_seg_led (
        .clk                    (clk),
        .rst                    (rst_sync),
        .btn_left               (btn_left),
        .btn_right              (btn_right),
        .exit_valid             (exit_valid),
        .exit_code              (exit_code),
        .cpu_halted             (cpu_halted),
        .mem_activity           (mem_activity),
        .wb_reg_write_active    (wb_reg_write_active),
        .mem_stall_active       (mem_stall_active),
        .load_use_stall         (load_use_stall),
        .branch_redirect        (branch_redirect),
        .illegal_instruction    (illegal_instruction),
        .invalid_uart_addr      (invalid_uart_addr),
        .led                    (led),
        .seg_n                  (seg_n),
        .an_n                   (an_n),
        .dp_n                   (dp_n)
    );

endmodule

`default_nettype wire
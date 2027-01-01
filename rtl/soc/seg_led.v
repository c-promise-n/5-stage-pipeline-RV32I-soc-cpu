`timescale 1ns/1ps
`include "../core/defines.vh"
`default_nettype none

module seg_led #(
    parameter integer CLK_FREQ_HZ = 100_000_000
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        btn_left,
    input  wire        btn_right,
    input  wire        exit_valid,
    input  wire [31:0] exit_code,
    input  wire        cpu_halted,
    input  wire        mem_activity,
    input  wire        wb_reg_write_active,
    input  wire        mem_stall_active,
    input  wire        load_use_stall,
    input  wire        branch_redirect,
    input  wire        illegal_instruction,
    input  wire        invalid_uart_addr,
    output wire [9:0]  led,
    output reg  [6:0]  seg_n,
    output reg  [3:0]  an_n,
    output wire        dp_n
);
    localparam integer SAMPLE_DIV = CLK_FREQ_HZ / 1000;
    localparam integer SCAN_DIV = CLK_FREQ_HZ / 4000;
    localparam integer RUN_HALF_PERIOD = CLK_FREQ_HZ / 2;
    localparam integer SAMPLE_COUNT_WIDTH = $clog2(SAMPLE_DIV);
    localparam integer SCAN_COUNT_WIDTH = $clog2(SCAN_DIV);
    localparam integer RUN_COUNT_WIDTH = $clog2(RUN_HALF_PERIOD);

    reg [SAMPLE_COUNT_WIDTH-1:0] sample_count;
    reg [7:0] left_history;
    reg [7:0] right_history;
    reg left_pressed;
    reg right_pressed;
    reg show_high_half;

    reg [SCAN_COUNT_WIDTH-1:0] scan_count;
    reg [1:0] scan_digit;
    reg [RUN_COUNT_WIDTH-1:0] run_count;
    reg run_blink;

    wire cpu_running = !rst && !cpu_halted && !exit_valid;
    wire [15:0] selected_half = show_high_half ? exit_code[31:16] : exit_code[15:0];
    assign led[0] = cpu_running && run_blink;
    assign led[1] = cpu_halted;
    assign led[2] = mem_activity;
    assign led[3] = wb_reg_write_active;
    assign led[4] = mem_stall_active;
    assign led[5] = load_use_stall;
    assign led[6] = branch_redirect;
    assign led[7] = illegal_instruction;
    assign led[8] = invalid_uart_addr;
    assign led[9] = exit_valid;

    assign dp_n = !(show_high_half && (scan_digit == 2'd0));

    always @(posedge clk) begin
        if (rst) begin
            run_count <= {RUN_COUNT_WIDTH{1'b0}};
            run_blink <= 1'b0;
        end else if (!cpu_running) begin
            run_count <= {RUN_COUNT_WIDTH{1'b0}};
            run_blink <= 1'b0;
        end else if (run_count == RUN_HALF_PERIOD - 1) begin
            run_count <= {RUN_COUNT_WIDTH{1'b0}};
            run_blink <= ~run_blink;
        end else begin
            run_count <= run_count + 1'b1;
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            sample_count <= {SAMPLE_COUNT_WIDTH{1'b0}};
            left_history <= 8'd0;
            right_history <= 8'd0;
            left_pressed <= 1'b0;
            right_pressed <= 1'b0;
            show_high_half <= 1'b0;
        end else if (sample_count == SAMPLE_DIV - 1) begin
            sample_count <= {SAMPLE_COUNT_WIDTH{1'b0}};
            left_history <= {left_history[6:0], btn_left};
            right_history <= {right_history[6:0], btn_right};

            if ({left_history[6:0], btn_left} == 8'hff)
                left_pressed <= 1'b1;
            else if ({left_history[6:0], btn_left} == 8'h00)
                left_pressed <= 1'b0;

            if ({right_history[6:0], btn_right} == 8'hff)
                right_pressed <= 1'b1;
            else if ({right_history[6:0], btn_right} == 8'h00)
                right_pressed <= 1'b0;

            if (!left_pressed && ({left_history[6:0], btn_left} == 8'hff))
                show_high_half <= 1'b0;
            else if (!right_pressed && ({right_history[6:0], btn_right} == 8'hff))
                show_high_half <= 1'b1;
        end else begin
            sample_count <= sample_count + 1'b1;
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            scan_count <= {SCAN_COUNT_WIDTH{1'b0}};
            scan_digit <= 2'd0;
        end else if (scan_count == SCAN_DIV - 1) begin
            scan_count <= {SCAN_COUNT_WIDTH{1'b0}};
            scan_digit <= scan_digit + 1'b1;
        end else begin
            scan_count <= scan_count + 1'b1;
        end
    end

    always @* begin
        an_n = ~(4'b0001 << scan_digit);
        if (!exit_valid) begin
            seg_n = `SEG_N_BLANK;
        end else begin
            case (selected_half[scan_digit * 4 +: 4])
                4'h0: seg_n = `SEG_N_0;
                4'h1: seg_n = `SEG_N_1;
                4'h2: seg_n = `SEG_N_2;
                4'h3: seg_n = `SEG_N_3;
                4'h4: seg_n = `SEG_N_4;
                4'h5: seg_n = `SEG_N_5;
                4'h6: seg_n = `SEG_N_6;
                4'h7: seg_n = `SEG_N_7;
                4'h8: seg_n = `SEG_N_8;
                4'h9: seg_n = `SEG_N_9;
                4'ha: seg_n = `SEG_N_A;
                4'hb: seg_n = `SEG_N_B;
                4'hc: seg_n = `SEG_N_C;
                4'hd: seg_n = `SEG_N_D;
                4'he: seg_n = `SEG_N_E;
                4'hf: seg_n = `SEG_N_F;
                default: seg_n = `SEG_N_BLANK;
            endcase
        end
    end
endmodule

`default_nettype wire

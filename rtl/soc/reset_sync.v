`timescale 1ns/1ps
`default_nettype none


module reset_sync (
    input  wire clk,
    input  wire rst,
    output wire rst_sync
);

    reg rst_sync_meta;
    reg rst_sync_q;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            rst_sync_meta <= 1'b1;
            rst_sync_q    <= 1'b1;
        end
        else begin
            rst_sync_meta <= 1'b0;
            rst_sync_q    <= rst_sync_meta;
        end
    end

    assign rst_sync = rst_sync_q;

endmodule

`default_nettype wire

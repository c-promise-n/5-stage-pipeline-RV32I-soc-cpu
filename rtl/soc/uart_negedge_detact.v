// this is a module to detact negedge of rx signal
module uart_negedge_detact(
    input clk_100MHz,
    input rst,
    input rx_i,
    output negedge_pulse
    );
reg rx_post, rx_current;
always @(posedge clk_100MHz) begin
    if (rst) begin
        rx_post <= 1'b0;
        rx_current <= 1'b0;
    end
    else begin
        rx_post <= rx_current;
        rx_current <= rx_i;
    end
end

assign negedge_pulse = rx_post & ~rx_current;

endmodule

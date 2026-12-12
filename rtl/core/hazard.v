`timescale 1ns/1ps

module hazard(
input wire          id_ex_ctrl_mem_read,
input wire [4:0]    id_ex_rd,
input wire [4:0]    if_id_rs1_addr,
input wire [4:0]    if_id_rs2_addr,
input wire          redirect,
input wire          halt,


output wire          stall_if_id,
output wire         flush_if_id,
output wire         flush_id_ex,
output wire         pc_write
);

    wire lwstall = id_ex_ctrl_mem_read && (id_ex_rd != 5'd0) &&
                   ((id_ex_rd == if_id_rs1_addr) || (id_ex_rd == if_id_rs2_addr));

    assign stall_if_id = lwstall;
    assign flush_id_ex = redirect | halt | lwstall;
    assign flush_if_id = redirect | halt;
    assign pc_write    = ~(lwstall | halt);
endmodule

module hazard (
    input  wire       id_ex_ctrl_mem_read,
    input  wire [4:0] id_ex_rd,
    input  wire       ex_mem_ctrl_mem_read,
    input  wire [4:0] ex_mem_rd,
    input  wire [4:0] if_id_rs1_addr,
    input  wire [4:0] if_id_rs2_addr,
    input  wire       redirect,
    input  wire       halt,                   // halt_sticky（已做 valid/错路限定）
    output wire       stall_if_id,
    output wire       flush_if_id,
    output wire       flush_id_ex,
    output wire       pc_write
);

    wire lwstall_ex = id_ex_ctrl_mem_read && (id_ex_rd != 5'd0) &&
                      ((id_ex_rd == if_id_rs1_addr) ||
                       (id_ex_rd == if_id_rs2_addr));

    wire lwstall_mem = ex_mem_ctrl_mem_read && (ex_mem_rd != 5'd0) &&
                       ((ex_mem_rd == if_id_rs1_addr) ||
                        (ex_mem_rd == if_id_rs2_addr));

    wire lwstall = lwstall_ex | (lwstall_mem & ~redirect);

    assign stall_if_id = lwstall & ~halt;
    assign flush_id_ex = redirect | halt | lwstall;
    assign flush_if_id = redirect | halt;
    assign pc_write    = redirect | ~(lwstall | halt);

endmodule

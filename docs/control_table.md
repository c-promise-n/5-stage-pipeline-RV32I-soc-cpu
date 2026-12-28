# RISC-V RV32I 控制表

本文档依据 [`control_unit.v`](../rtl/core/control_unit.v)、[`main_decoder.v`](../rtl/core/main_decoder.v)、[`alu_decoder.v`](../rtl/core/alu_decoder.v)、[`branch_unit.v`](../rtl/core/branch_unit.v)、[`hazard.v`](../rtl/core/hazard.v)、[`mem_stage.v`](../rtl/core/mem_stage.v)、[`bus.v`](../rtl/core/bus.v)、[`uart_reg.v`](../rtl/soc/uart_reg.v) 和 [`defines.vh`](../rtl/core/defines.vh) 对照整理。控制表同时覆盖指令译码、流水线停/刷控制以及当前 UART/MMIO 外设接口。

## 1. 控制信号约定

- `result_src`：`00` ALU 结果，`01` LSU 读数据，`10` PC+4。
- `mem_write`：高电平有效，表示写数据内存，同时作为 LSU 写使能。
- `alu_srcA`：`0` 选择 RD1，`1` 选择 PC。
- `alu_srcB`：`0` 选择 RD2，`1` 选择符号扩展后的立即数。
- `imm_src`：`000` I 型，`010` S 型，`011` B 型，`100` U 型，`101` J 型；不需要立即数时默认输出 `000`。
- `reg_write`、`lsu_read`：高电平有效。
- `jump`：高电平表示 JAL 或合法 JALR 跳转。
- `jalr`：高电平表示合法 JALR；`branch_unit` 据此选择寄存器目标地址。
- `is_branch`：高电平表示当前是合法条件分支。
- `branch_op`：直接等于指令 `func3`，由 `branch_unit` 判断分支类型。
- `lsu_func3`：直接等于指令 `func3`。
- `illegal_op`：主译码器无法识别 opcode 时为高。
- 主译码器的 `illegal_func`：LOAD、STORE、BRANCH、JALR、SYSTEM 或 MISC-MEM 的功能编码不支持时为高。
- `illegal_inst`：`illegal_op`、主译码器的 `illegal_func` 或 ALU 译码器的 `illegal_func` 任一为高时置高。
- `halt`：高电平有效的停机请求；ECALL、EBREAK 及任何非法指令均置高。
- `halt_code`：`00` 表示正常执行，`01` 表示 ECALL，`10` 表示 EBREAK，`11` 表示非法指令（包括不支持的 CSR/system 编码）。
- 控制单元接收完整的 `func7`，但 ALU 译码器目前只使用 `func7[5]` 区分 SUB/SRA 与 ADD/SRL；其他 `func7` 位没有合法性校验。

## 2. 主控制表

下表列出各指令正常编码时的控制信号。非法 `func3` 和未知 opcode 的安全控制值见表后说明。

| 指令 | opcode `op[6:0]` | `result_src` | `mem_write` | `alu_srcA` | `alu_srcB` | `imm_src` | `reg_write` | `alu_op` | `lsu_read` | `is_branch` | `jump` | `jalr` | `illegal_inst` |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| LB/LH/LW/LBU/LHU | `0000011` | `01` | `0` | `0` | `1` | `000` I | `1` | `01` ADD | `1` | `0` | `0` | `0` | `0` |
| ADDI/SLTI/SLTIU/XORI/ORI/ANDI/SLLI/SRLI/SRAI | `0010011` | `00` | `0` | `0` | `1` | `000` I | `1` | `10` OP | `0` | `0` | `0` | `0` | `0` |
| AUIPC | `0010111` | `00` | `0` | `1` | `1` | `100` U | `1` | `01` ADD | `0` | `0` | `0` | `0` | `0` |
| SB/SH/SW | `0100011` | `00` | `1` | `0` | `1` | `010` S | `0` | `01` ADD | `0` | `0` | `0` | `0` | `0` |
| ADD/SUB/SLL/SLT/SLTU/XOR/SRL/SRA/OR/AND | `0110011` | `00` | `0` | `0` | `0` | `xxx` | `1` | `10` OP | `0` | `0` | `0` | `0` | `0` |
| LUI | `0110111` | `00` | `0` | `0` | `1` | `100` U | `1` | `11` PASS-B | `0` | `0` | `0` | `0` | `0` |
| BEQ/BNE/BLT/BGE/BLTU/BGEU | `1100011` | `00` | `0` | `0` | `0` | `011` B | `0` | `11` PASS-B | `0` | `1` | `0` | `0` | `0` |
| JALR | `1100111` | `10` | `0` | `0` | `1` | `000` I | `1` | `11` PASS-B | `0` | `0` | `1` | `1` | `0` |
| JAL | `1101111` | `10` | `0` | `0` | `0` | `101` J | `1` | `11` PASS-B | `0` | `0` | `1` | `0` | `0` |
| 未知 opcode | 其他编码 | `00` | `0` | `0` | `0` | `000` 默认值 | `0` | `00` ERROR | `0` | `0` | `0` | `0` | `1` |

合法的 LOAD `func3` 为 `000/001/010/100/101`，STORE 为 `000/001/010`，BRANCH 为 `000/001/100/101/110/111`，JALR 仅允许 `000`。非法 `func3` 会关闭对应的读、写、分支或跳转控制信号，输出安全控制值，并将主译码器的 `illegal_func` 置高。对于这些非法功能码，`alu_op` 输出 `00`，ALU 译码器也会将其 `illegal_func` 置高。

未知 opcode 会将 `illegal_op` 置高，并将控制信号设为默认安全值。

## 3. 停机与系统指令

| 指令 / 编码 | `halt` | `halt_code` | `illegal_inst` | 其他控制 |
|---|---:|---:|---:|---|
| ECALL（SYSTEM，`func3=000`，`inst[20]=0`） | `1` | `01` | `0` | 写寄存器、写内存和 LSU 读均关闭 |
| EBREAK（SYSTEM，`func3=000`，`inst[20]=1`） | `1` | `10` | `0` | 写寄存器、写内存和 LSU 读均关闭 |
| CSR / 不支持的 SYSTEM（`func3!=000`） | `1` | `11` | `1` | 副作用控制关闭 |
| 其他非法指令（含非法 `func3`、未知 opcode） | `1` | `11` | `1` | 副作用控制关闭 |
| FENCE（MISC-MEM，`func3=000`） | `0` | `00` | `0` | 全零安全控制，相当于 NOP |
| FENCE.I（MISC-MEM，`func3=001`） | `0` | `00` | `0` | 全零安全控制，相当于 NOP |
| 其他 MISC-MEM `func3` | `1` | `11` | `1` | 副作用控制关闭 |

`control_unit` 的 `halt` 是停机使能，`halt_code` 是独立的 2 位原因编码。非法功能码或非法 ALU 编码会在控制单元汇总后覆盖原因码为 `11`，从而保证所有 `illegal_inst` 都会触发停机。

当前 SYSTEM 译码只检查 `func3` 和 `inst[20]` 来区分 ECALL/EBREAK，没有校验 SYSTEM 指令其余立即数字段；因此其他 `func3=000` 编码也可能被归类为 ECALL 或 EBREAK。MISC-MEM 译码同样只按 `func3` 接受 FENCE/FENCE.I，未检查它们的其他保留字段。

## 4. ALU 控制表

`alu_op` 为译码器内部编码，见 [`defines.vh`](../rtl/core/defines.vh)：`00` ERROR、`01` ADD、`10` OP、`11` PASS-B。`func3` 和 `func7[5]` 用于 `10` 类的运算。

| `alu_op` | 指令类型 / 条件 | `func3` | `func7[5]` | `alu_control` | ALU 功能 |
|---|---|---:|---:|---:|---|
| `00` | ERROR：未知 opcode 或主译码器检测到非法 `func3` | 任意 | 任意 | `1010` `ALU_PASS_B`（当前默认） | 结果 = B；应配合 `illegal_inst` 阻止执行 |
| `01` | ADD 类：LOAD、STORE、AUIPC | 任意 | 任意 | `0000` `ALU_ADD` | A + B |
| `11` | LUI、JAL、JALR、分支的 PASS-B 类 | 任意 | 任意 | `1010` `ALU_PASS_B` | 结果 = B；分支及跳转本身由 `branch_unit` 决定 |
| `10` | ADD / ADDI | `000` | 任意 | `0000` `ALU_ADD` | A + B |
| `10` | SUB：`op[5]=1` 且 `func7[5]=1` | `000` | `1` | `0001` `ALU_SUB` | A - B |
| `10` | SLL / SLLI | `001` | 任意 | `0010` `ALU_SLL` | A << B[4:0] |
| `10` | SLT / SLTI | `010` | 任意 | `0011` `ALU_SLT` | 有符号 A < B |
| `10` | SLTU / SLTIU | `011` | 任意 | `0100` `ALU_SLTU` | 无符号 A < B |
| `10` | XOR / XORI | `100` | 任意 | `0101` `ALU_XOR` | A XOR B |
| `10` | SRL / SRLI | `101` | `0` | `0110` `ALU_SRL` | 逻辑右移 |
| `10` | SRA / SRAI | `101` | `1` | `0111` `ALU_SRA` | 算术右移 |
| `10` | OR / ORI | `110` | 任意 | `1000` `ALU_OR` | A OR B |
| `10` | AND / ANDI | `111` | 任意 | `1001` `ALU_AND` | A AND B |

当前 ALU 译码器的 `func3` 为完整 3 位宽，`alu_op=10` 时所有 8 种取值均有对应运算，因此没有未覆盖的 `func3` 编码可触发该模块的非法功能码分支。当前非法功能码输出主要用于 `alu_op=00` 等默认情况；这并不代表已完成 `func7` 合法性检查。

`defines.vh` 中保留了 `ALU_MULDIV 4'b1111` 编码，但当前 [`alu_decoder.v`](../rtl/core/alu_decoder.v) 未由主译码器映射到乘除法运算，也没有实现对应的乘除法数据通路，因此 RV32M 不属于当前已实现指令集。

## 5. 分支与跳转控制

条件分支由 [`branch_unit.v`](../rtl/core/branch_unit.v) 独立执行：

| 指令 | `branch_op=func3` | 成立条件 |
|---|---:|---|
| BEQ | `000` | RS1 == RS2 |
| BNE | `001` | RS1 != RS2 |
| BLT | `100` | 有符号 RS1 < RS2 |
| BGE | `101` | 有符号 RS1 >= RS2 |
| BLTU | `110` | 无符号 RS1 < RS2 |
| BGEU | `111` | 无符号 RS1 >= RS2 |

跳转逻辑：

- JAL：`jump=1`，目标地址为 `PC + J 型立即数`。
- 合法 JALR：`jump=1`、`jalr=1`，目标地址为 `(RS1 + I 型立即数) & ~1`。
- 条件分支：仅在 `is_branch=1` 时，由 `branch_op` 和 RS1/RS2 的比较结果决定是否跳转。
- JAL/JALR 写回的返回地址为 `PC+4`，由 `result_src=10` 的写回通路选择。

## 6. LSU 控制表

`lsu_func3` 等于指令的 `func3`；写使能由 `mem_write` 提供：

| 指令 | `lsu_read` | `mem_write` | `func3` / LSU 类型 |
|---|---:|---:|---|
| LB | `1` | `0` | `000`：有符号字节加载 |
| LH | `1` | `0` | `001`：有符号半字加载 |
| LW | `1` | `0` | `010`：字加载 |
| LBU | `1` | `0` | `100`：无符号字节加载 |
| LHU | `1` | `0` | `101`：无符号半字加载 |
| SB | `0` | `1` | `000`：写字节 |
| SH | `0` | `1` | `001`：写半字 |
| SW | `0` | `1` | `010`：写字 |

## 7. 流水线停顿与分支刷新

最新 CPU 顶层为流水线实现。除了控制转移外，加载-使用和 UART 反压也会影响流水线：

| 场景 | `stall_if_id` | `flush_if_id` | `flush_id_ex` | `pc_write` | 说明 |
|---|---:|---:|---:|---:|---|
| 正常执行 | `0` | `0` | `0` | `1` | 各流水段正常推进 |
| 加载-使用冲突 | `1` | `1` | `1` | `0` | 冻结取指/IF-ID，并冲刷流水前段；由加载读后续指令使用的相关性触发 |
| 分支/跳转重定向 | `0` | `1` | `1` | `1` | 刷新取指和译码后流水段，并重定向 PC |
| HALT 或非法指令 | `0` | `1` | `1` | `0` | 停止取指并刷新流水段 |
| UART TX busy 反压 | `1` | `0` | `0` | `0` | 冻结 PC、IF-ID、ID-EX、EX-MEM 和 MEM/WB，直到 TX 空闲 |

UART TX busy 反压条件为：当前 MEM 请求为 UART TXDATA 写、字节选通为 `4'b0001`、且 UART 状态位 `rdata[0]=1`。此时保存外部请求直至 TX 空闲；空闲后不再反压，写请求由下一拍接受。

## 8. SoC MMIO 控制表

地址译码和访存端口由 [`bus.v`](../rtl/core/bus.v) 与 [`mem_stage.v`](../rtl/core/mem_stage.v) 处理；UART 外设由 [`uart_reg.v`](../rtl/soc/uart_reg.v) 和 [`uart_top.v`](../rtl/soc/uart_top.v) 实现。

| 地址 | 访问 | 数据 / 字节选通 | 控制行为 |
|---|---|---|---|
| `0x8000_0000` | 写 | `wstrb=0001`，低 8 位为 TX 字节 | TX 空闲时保存到 TX 寄存器并产生一个 `tx_valid_pulse`；TX busy 时由 MEM 级反压 |
| `0x8000_0000` | 写 | 非 `0001` | `invalid_strb=1`，不发送 UART 数据 |
| `0x8000_0004` | 读 | `strb=0001` | 从 RX FIFO 取出低 8 位数据并弹出；`rdata[31:8]=0` |
| `0x8000_0004` | 读 | 非 `0001` | `invalid_strb=1`，不执行 RX 弹出 |
| `0x8000_0008` | 读 | `strb=0001` | 读取状态寄存器：`rdata[0]=tx_busy`、`rdata[1]=fifo_empty`、`rdata[2]=fifo_full` |
| `0x8000_0008` | 读 | 非 `0001` | `invalid_strb=1` |
| 其他地址 | 读/写 | 任意有效总线请求 | `invalid_addr=1`；UART 不产生读写副作用 |
| `0x8000_2010` | 写 | 由 LSU 字节选通决定 | 转发至退出寄存器；非法地址或非法选通由对应 SoC 模块处理 |
| `0x0000_0000`–`0x0000_7FFF` | 读/写 | 对齐地址以外映射到字地址 | 由统一 32 KB RAM 和 LSU 字节选通处理 |

UART 状态寄存器的位定义与旧版不同：除 `tx_busy` 外，还包含 RX FIFO 的 `fifo_empty` 和 `fifo_full`。未定义位读回 `0`。读写控制信号在复位时不输出有效请求；非法地址和非法选通只影响各模块的副作用，不会自动改变 CPU 的暂停或停机状态。

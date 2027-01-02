# 荣誉课实验五　五级流水 RV32I SoC 与串口交互式 IDE

| 项目 | 内容 |
| --- | --- |
| 小组成员、学号 | 陈诺，宋品逢 25303040014，边思源 25303040006 |
| 实验日期 | 【待填】 |
| 开发板 | Digilent Basys 3，Artix-7 XC7A35T-CPG236-1 |
| 开发工具 | Vivado 2019.1、RV32I 交叉编译工具链 |
| IDE 与 Bootloader | `feat/uart-boot-ide`，提交 `ea9c725` |
| 数码管与板级 RTL | GitHub `main`，提交 `1680b02`，合入该版的显示模块、顶层连线和引脚约束 |
| 现场演示方案 | RV32I Studio 连接实板，编译、下载并运行交互式 C 程序 |

[IDE 源码版本](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/tree/ea9c725) · [数码管硬件版本](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/tree/1680b02)

## 1. 实验目的与小组分工

参考《Verilog 数字系统设计教程》第 17 章的简化 RISC CPU 设计，使用 Verilog 实现一个可在 FPGA 上运行程序的 32 位 RISC CPU。实验采用五级流水线，将取指、译码、执行、访存和写回分开，并针对数据相关、分支重定向及串口写入等待设计前递、停顿和冲刷逻辑。板上 CPU 与统一 RAM、UART 和退出寄存器组成 SoC。上位机通过串口下载程序并显示交互终端，使现场验收可以直接观察程序输入、计算结果和退出状态。

| 成员 | 实际负责的模块与工作 | 对应文件、测试或交付物 |
| --- | --- | --- |
| 陈诺 | 【待填】 | 【待填】 |
| 宋品逢 25303040014 | 译码器、控制器；cpu顶层；soc整体设计；约束文件编写；工程自动化tcl脚本编写| `control_unit.v` `soc_top.v` `uart_top.v` `seg_led.v` `cpu_top.v`  |
| 边思源 25303040006 | 访存级 LSU/总线、统一 RAM、MEM/WB 与 WB 写回、退出寄存器、UART 地址译码及 mem_stall 等待控制 | `rtl/core/mem_stage.v` `mem_wb.v` `wb_stage.v` `bus.v` `unified_ram.v` `lsu_addr.v` `load_ext.v` `wb_mux.v` `exit_reg.v`；`tb/testbench/tb_bus.v` `tb_lsu.v` `tb_mem_stage.v` `tb_mem_wb.v` `tb_wb_mux.v` `tb_exit_reg.v` |

## 2. 指令与控制方式

### 2.1 指令范围

| 类别 | 指令 | 数据通路行为 |
| --- | --- | --- |
| R 型整数运算 | `ADD SUB SLL SLT SLTU XOR SRL SRA OR AND` | 从寄存器读取两个操作数，ALU 结果写回 `rd` |
| I 型立即数运算 | `ADDI SLTI SLTIU XORI ORI ANDI SLLI SRLI SRAI` | 使用立即数，移位取低 5 位作为移位量 |
| 加载 | `LB LH LW LBU LHU` | 计算有效地址，读回后按访问宽度及符号扩展方式写回 |
| 存储 | `SB SH SW` | 计算有效地址，生成写数据和四位字节使能 |
| B 型分支 | `BEQ BNE BLT BGE BLTU BGEU` | EX 级判断条件，成立时重定向到 `PC + imm` |
| 跳转与链接 | `JAL JALR` | 写回 `PC + 4`，目标分别为 `PC + imm` 和 `(rs1 + imm) & ~1` |
| U 型高位立即数 | `LUI AUIPC` | 写入高位立即数，或写入其与当前 PC 的和 |
| 特殊编码 | `FENCE FENCE.I`、`ECALL EBREAK` | 前两者译码后无写回、访存或跳转动作。后两者在本实验中触发 halt |

项目面向裸机 RV32I 整数程序。系统指令采用实验自定义的停机处理，未实现完整特权异常与 CSR 机制。编译应用时使用 `-march=rv32i -mabi=ilp32`，硬件未实现 M 扩展。涉及乘除法的 C 表达式由编译器优化或调用软件例程，具体生成结果可从 IDE 的反汇编确认。

[控制与 ALU 译码源码](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/tree/ea9c725/rtl/core)

### 2.2 五级流水线

![五级流水线总览](assets/RV32I-pipeline-simple.png)

*图 1　五级流水线、前递与统一 RAM 的双端口连接。*

| 阶段 | 主要模块 | 工作内容 |
| --- | --- | --- |
| IF 取指 | `pc_fetch`、`if_id` | 复位从地址 0 取指。正常顺序执行时 PC 加 4，跳转时使用 EX 给出的目标。IF/ID 将指令与对应 PC 对齐，并支持保持与冲刷 |
| ID 译码 | `control_unit`、`main_decoder`、`alu_decoder`、`regfile`、`imm_ext`、`id_ex` | 提取寄存器编号和指令字段，读寄存器、生成组合控制信号及不同格式立即数，并由 ID/EX 保存 |
| EX 执行 | `forward_id`、`forward_mux`、`alu`、`branch_unit`、`ex_mem` | 对寄存器操作数和存储数据选择前递来源，计算结果、有效地址和跳转目标 |
| MEM 访存 | `mem_stage`、`lsu_addr`、`bus`、`mem_wb` | 对齐地址及写数据、生成字节使能，将请求分发至 RAM、UART 或退出寄存器 |
| WB 写回 | `load_ext`、`wb_mux`、`wb_stage` | 选择 RAM 或 UART 的原始读数，按地址偏移与宽度扩展，从 ALU 结果、加载结果、`PC + 4` 中选取写回数据 |

![五级流水线详细数据通路](assets/RV32I-CPU-flow.png)

*图 2　详细数据通路。橙色为控制，绿色标记前递及部分读回路径。两张详细架构图保留原图版本标注 `9f85344`。*

### 2.3 流水冒险与等待

- **RAW 数据相关。** 在 ID 级根据源寄存器和较早指令的目的寄存器生成选择信号，EX 级使用对应的旁路数据。同一源同时命中时优先选较新的 EX/MEM 结果。存储操作的数据也经过前递。寄存器堆对同周期写回与读取同一非零寄存器提供旁路，`x0` 始终读零。
- **Load-use。** 加载指令在 EX 的 ALU 结果为地址，RAM 数据同步读回。若 ID 所用寄存器与 EX 或 MEM 中的加载目的寄存器冲突，保持 PC 和 IF/ID，在 ID/EX 插入气泡。待读回可由写回路径送到寄存器堆读口后，依赖指令继续。
- **控制冒险。** EX 级解析条件分支及跳转。发生重定向时，更新 PC 并冲刷 IF/ID、ID/EX，防止错误路径上的指令写寄存器或发出存储。顶层也用重定向信号屏蔽错误路径的 halt。
- **结构访问与外设等待。** 双端口 RAM 允许 IF 的取指和 MEM 的数据访问分别使用端口 A、B。只有 MEM 的有效 TX 单字节写（`uart_wstrb == 4'b0001`）遇到 UART `tx_busy` 时才拉高 `mem_stall`，RAM 读本身不产生等待。`mem_stall` 期间 PC、IF/ID、ID/EX、EX/MEM 和 MEM/WB 保持；MEM/WB 在首次 stall 的时钟沿锁存当前 RAM 读数据，之后用保持值输出 `wb_ram_rdata`，避免同步 RAM 输出更新造成写回数据串拍。UART 就绪后在 MEM 级完成这次写入。

### 2.4 设计取舍

| 设计选择 | 依据与收益 | 代价 |
| --- | --- | --- |
| 五级流水线与分阶段前递 | 顺序指令可以重叠执行，已得到结果的运算指令可直接将值送给后续指令 | 需要协调前递优先级、流水有效位和同步 RAM 读延迟。Load-use 依赖仍会插入气泡 |
| EX 级判定分支 | 分支与 ALU 共用经过前递选择的操作数，比较与目标地址均可在 EX 完成 | 分支采纳时需要清掉前两级的错误路径指令 |
| 双端口统一 RAM | 取指与数据访问各用一路端口，Bootloader 能用普通 store 写入应用机器码，此后 CPU 从同一片存储取指 | 固件、应用与栈共用 32 KiB，链接时必须约束各区间 |
| 串口加载与板载显示 | 一次配置 FPGA 后可换用多个 C 程序。串口终端能检查输入与输出，数码管能独立观察同一程序的退出值 | 需要交叉编译运行时与下载协议，UART 忙时会拉长相关访存指令的完成时间 |

## 3. SoC 接口与关键代码

![SoC 存储器、串口和退出寄存器数据流](assets/RV32I-SoC-flow.png)

*图 3　SoC 接口。CPU 通过普通访存指令访问存储映射外设。*

### 3.1 存储与外设映射

| 地址 | 用途 |
| --- | --- |
| `0x00000000–0x00000FFF` | 常驻 Bootloader、返回入口及加载器栈，系统复位从地址 0 启动 |
| `0x00001000–0x00006FFF` | 应用代码、常量、初始化数据、BSS 及堆，共 24 KiB，链接时为堆预留至少 2 KiB |
| `0x00007000–0x00007FFF` | 应用栈，从 `0x8000` 向低地址增长 |
| `0x80000000` | UART TXDATA，应用写低字节发送 |
| `0x80000004` | UART RXDATA，应用读取接收 FIFO 数据 |
| `0x80000008` | UART STATUS，由软件轮询状态 |
| `0x80002010` | EXIT MMIO，Bootloader 写入 32 位应用返回值 |

RAM 容量为 32 KiB，组织为 8192 × 32 bit，同步读并支持按字节写入。UART 以 115200 baud、8N1 与 PC 通信，接收由 16 × 8 bit FIFO 缓冲。IDE 分支通过串口在终端显示退出值。集成版还使用 `main` 中的 `seg_led`，将同一退出寄存器的 `exit_code` 和 `exit_valid` 接到数码管和状态 LED。图 3 中的退出寄存器调试信号即显示模块的数据来源。

### 3.2 数码管与状态 LED

数码管显示程序退出码，显示内容由软件侧定义，程序未结束时显示`----`。按下左键按钮（W19）显示低8位，按下右键按钮（T17）显示高8位，显示高8位时小数点点亮。

LED显示内容如下
| LED | 含义 | 说明 |
|---|---|---|
| `led[0]` | CPU 运行指示 | CPU 未复位、未停机且程序未退出时闪烁；默认时钟 100 MHz 下约每秒完整闪烁一次。 |
| `led[1]` | CPU 已停机 | `cpu_halted` 置位时亮。 |
| `led[2]` | RAM/UART 访存活动 | 有数据读写或 UART 读写请求时亮。 |
| `led[3]` | WB 寄存器写使能 | WB 阶段正在写寄存器时亮。 |
| `led[4]` | 内存/外设停顿 | `mem_stall` 置位时亮，例如 UART TX 忙导致的等待。 |
| `led[5]` | load-use 冒险停顿 | 检测到 load-use 数据冒险导致的流水线停顿时亮。 |
| `led[6]` | 分支/跳转重定向 | EX 阶段分支或跳转被采纳时亮。 |
| `led[7]` | 非法指令 | ID 阶段有效指令被判为非法时亮。 |
| `led[8]` | UART 地址错误 | UART 报告无效地址时亮。 |
| `led[9]` | 退出码有效 | 退出寄存器收到有效写入后亮；此时数码管显示退出码。 |


[数码管显示说明文档](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/blob/1680b02/docs/seg_led_display.md)

[显示 RTL源码](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/blob/1680b02/rtl/soc/seg_led.v)

### 3.3 CPU、访存与写回核心代码节选

**取指与分支。** `pc_fetch.v` 以 `pc_write` 控制 PC 更新，`branch_unit.v` 计算跳转方向与目标。

```verilog
assign pc_plus4_o = pc_o + 32'd4;
// 时钟沿内，复位优先，其后按 pc_write 和 pc_ctrl 选择更新。
if (rst)
    pc_o <= 32'b0;
else if (pc_write)
    pc_o <= pc_ctrl ? pc_target : pc_plus4_o;

// branch_unit.v
assign taken = jump | (cond & is_branch);
assign target = jalr ? (rs1_plus_imm & ~32'h1) : pc_plus_imm;
```

**译码、寄存器堆与运算。** `control_unit.v` 将 `main_decoder` 的主控信号与 `alu_decoder` 的 ALU 功能译码组合起来。寄存器堆在同周期读写同一地址时直接返回写入数据，ALU 用 5 位移位量区分逻辑右移与算术右移。

```verilog
// regfile.v 和 alu.v，节选
wire do_write = write_en & (WriteReg != 5'd0);
// ALU 的 case 分支
`ALU_SRL: result = src_a >> src_b[4:0];
`ALU_SRA: result = $signed(src_a) >>> src_b[4:0];
```

**前递与冒险控制。** `forward_id.v` 优先选择更近的生产者，`hazard.v` 则对无法旁路的加载依赖插入气泡。

```verilog
wire [1:0] next_rs1 = ex_hit_rs1 ? `FWD_EX_MEM :
                      wb_hit_rs1 ? `FWD_MEM_WB : `FWD_NONE;
// hazard.v
wire lwstall = lwstall_ex | lwstall_mem;
assign stall_if_id = lwstall & ~halt;
assign flush_id_ex = redirect | halt | lwstall;
assign flush_if_id = redirect | halt;
assign pc_write    = redirect | ~(lwstall | halt);
```

**访存、外设与写回。** `lsu_addr.v` 根据地址低位生成字节使能；`bus.v` 用 `defines.vh` 中的 `MMIO_ADDR_UART_*` 宏分发 UART 地址并保留完整 `uart_addr`；`mem_stage.v` 生成 UART TX 忙等待反馈；`mem_wb.v` 在 stall 时保持 RAM 读数据；`wb_stage.v` 以有效位限制架构状态更新。

```verilog
// bus.v
wire sel_uart = (addr == `MMIO_ADDR_UART_TXDATA) ||
                (addr == `MMIO_ADDR_UART_RXDATA) ||
                (addr == `MMIO_ADDR_UART_STATUS);
assign ram_addr = {addr[31:2], 2'b00};
assign ram_we   = we && sel_ram;
assign uart_addr = addr;
assign uart_re  = re && sel_uart;
assign exit_we  = we && sel_exit;
// mem_stage.v
wire uart_tx_busy = uart_we &&
                    (uart_addr == `MMIO_ADDR_UART_TXDATA) &&
                    uart_rdata[0];
assign mem_stall = uart_tx_busy && (uart_wstrb == 4'b0001);
// mem_wb.v
assign wb_ram_rdata = ram_rdata_held ? ram_rdata_hold : ram_rdata;
// wb_stage.v
wire load_from_ram = (wb_sel == 2'b01) && (wb_alu_result[31:15] == 17'd0);
wire [31:0] raw_load_data = wb_from_uart ? wb_uart_rdata :
                            load_from_ram ? wb_ram_rdata : 32'b0;
assign write_en = wb_valid && wb_reg_write;
assign write_reg = wb_rd;
```

| 补充源码定位 | 关注的核心逻辑 |
| --- | --- |
| `if_id.v`、`id_ex.v`、`ex_mem.v`、`mem_wb.v` | 级间数据和控制寄存，停顿、冲刷、有效位及 RAM 回读保持 |
| `unified_ram.v` | 双端口同步读、写字节通道、`$readmemh` 初始化 |
| `uart_top.v`、`uart_reg.v`、`uart_rx.v`、`uart_tx.v`、`uart_fifo.v` | UART 收发、忙状态、FIFO 入队出队及寄存器访问 |
| `exit_reg.v`、`soc_top.v` | 退出值锁存，CPU、RAM 与外设的顶层连接 |
| `sw/boot/loader/monitor.c`、`sw/boot/runtime/start.S`、`sw/boot/web/link.js` | 串口加载协议、应用启动与返回、浏览器端串口会话 |

[完整 RTL](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/tree/ea9c725/rtl) · [IDE 与加载器源码](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/tree/ea9c725/sw/boot)

## 4. 测试程序、程序输入与现场演示

### 4.1 从 C 源码到板上执行

1. **配置 FPGA。** 在 Vivado Hardware Manager 中将本次生成的 `rv32i-studio-seg.bit` 通过 JTAG 下载至 Basys 3。该 bitstream 已将 `sw/boot/boot.hex` 写入 BRAM 初值，复位后从地址 0 启动加载器。重新构建时，以 `main@1680b02` 的 RTL、XDC 和 `scripts/build.tcl` 为基础，使用 `ea9c725` 的 Bootloader 镜像，并按该提交设置综合时的 `RAM_INIT_FILE = "../../sw/boot/boot.hex"`。从集成源码根目录执行 `vivado -mode batch -source scripts/build.tcl`，脚本会在 `work/bitstream` 中完成实现并生成 `soc_top.bit`。
2. **编译应用。** 打开 `sw/boot/windows/RV32I-Studio.exe`，在桌面 Edge 或 Chrome 中进入本地界面。IDE 将单文件 C 与启动代码和运行库链接到 `0x1000`，生成 ELF，再用 `objcopy -O binary` 提取 BIN。界面的反汇编来自 `objdump -d`。演示暂用默认 Mini 运行库。
3. **传输并执行。** 点击「连接开发板」，选择 COM 口，确认绿色「实板在线」及 `RVBOOT1` 握手。Bootloader 接收带长度、CRC32 与本轮编号的下载请求，将 BIN 写入 RAM，并检查写入内容。主机收到 `READY` 后发出 `G`，Bootloader 应答 `RUN` 并跳转到 `0x1000`。
4. **交互与返回。** 启动汇编设置 `sp`、`gp` 并清零 BSS，调用 `main`。运行时通过 UART MMIO 实现 `scanf` 输入和 `printf` 输出。应用正常返回时经地址 4 回到 Bootloader，后者写退出寄存器、回传退出帧，再等待下一次下载。再次运行应用只需在 IDE 重新编译并下载。

常驻镜像的构建方式为 `python sw/boot/build.py loader`。脚本将加载器 ELF 转为 BIN，按每 4 字节一个小端 32 位字生成 `boot.hex`。固定程序演示也可将相应镜像作为 RAM 初值，例如仓库的 `sw/demo/sort.hex`。本次 IDE 流程通过 UART 直接传应用 BIN。

[仓库上板与 IDE 操作说明](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/blob/ea9c725/sw/boot/README.md)

### 4.2 演示程序暂按仓库示例

| 顺序 | 程序 | 操作与预期输出 | 能观察到的功能 |
| --- | --- | --- | --- |
| 主演示 | `sw/boot/examples/add.c` | 等待 `Enter two integers:`，发送 `17 25`，终端应显示 `17 + 25 = 42`、返回 0 | 编译、下载、UART 双向交互、整数运算、正常返回 |
| 扩展示例 | `sw/boot/examples/sort.c` | 发送 `9 3 -2 8 1 4`，逐轮输出数组，末行应为 `Pass 5 \| -2 1 3 4 8 9`，返回 0 | 有符号比较、循环分支、数组访存与逐轮输出 |
| 重复运行 | `sw/boot/examples/hello.c` | 连续下载运行两次，每次预期均含 `data=7 bss=0`、返回 7 | 重新装载初始数据、BSS 清零、程序退出后再次下载 |
| 数码管验证 | `sw/boot/examples/display.c` | 复位观察 `----`，运行后终端返回十进制 `305419896`，LED9 点亮，数码管显示 `5678`。按右键预期显示 `1234` 并点亮小数点，按左键切回 `5678` | 退出值从应用经 Bootloader 写入退出寄存器，板载显示读取同一值 |

交互加法示例的核心逻辑如下。输入转换失败时，程序返回 1，终端可显示该退出值。

```c
int a, b;
printf("Enter two integers: ");
if (scanf("%d %d", &a, &b) != 2) {
    puts("Invalid input");
    return 1;
}
printf("%d + %d = %d\n", a, b, a + b);
return 0;
```

> **图位 4　IDE 实板交互截图，待补。** 同屏保留左侧 `add.c`、右上角绿色「实板在线」、终端的输入 `17 25`、输出 `42` 与退出值 `0`。

> **图位 5　开发板照片，待补。** 拍摄 Basys 3 和 USB 连线，旁边保留 IDE 实板会话。运行 `display.c` 后分别拍下数码管低位 `5678`、高位 `1234` 及小数点。若最终演示排序，可在此节再附一张排序终端截图，包含输入及五轮输出。

### 4.3 上板验收记录

现场先用 BTNC 复位并连接串口，再按下表记录。一轮结束后直接下载下一例，可以同时检验应用返回和 Bootloader 恢复接收的流程。

| 验收项 | 通过条件 | 实板记录 |
| --- | --- | --- |
| 时钟、复位与串口握手 | 复位后四位均显示短横线，串口收到 `RVBOOT1`，IDE 显示「实板在线」 | 【待实测】 |
| 自定义输入与计算 | 运行 `add.c`，输入 `17 25`，输出 42，退出值 0 | 【待实测】 |
| 数码管与按键 | 运行 `display.c`，终端返回 `305419896`，LED9 点亮。默认显示 `5678`，右键切 `1234` 且小数点亮，左键切回 | 【待实测】 |
| 连续下载与初始化 | 两次运行 `hello.c`，均输出 `data=7 bss=0` 并返回 7，期间无需按复位键 | 【待实测】 |

课程要求为现场展示，本次以 IDE 会话截图和板载显示照片记录验收。

## 5. 仿真验证

### 5.1 验证层次与判据

| 层次 | 仓库用例 | 检查内容 |
| --- | --- | --- |
| 组合与控制 | `tb_alu`、`tb_alu_decoder`、`tb_main_decoder`、`tb_control_unit`、`tb_branch_unit` | 运算、译码控制、跳转目标、有符号与无符号分支条件 |
| 流水线与寄存器 | `tb_regfile`、`tb_forward_id`、`tb_forward_mux`、`tb_hazard`、四个级间寄存器用例 | `x0`、写回旁路、前递选择、load-use、停顿与冲刷 |
| 访存与外设 | `tb_lsu`、`tb_bus`、`tb_mem_stage`、`tb_wb_mux`、`tb_uart_top`、`tb_exit_reg` | 字节使能、访存对齐、外设译码、写回来源、UART 及退出值 |
| CPU 集成 | `tb_cpu_top` | 寄存器与内存结果、数据相关、分支处理、UART TX 忙时保存流水状态 |
| SoC 集成 | `tb_soc_top` | RAM 结果 36、37，错误路径存储未提交，UART 依次发出 `0x25`、`0xA5`，退出寄存器为 37 |
| IDE 下载链路 | `sw/boot/tests/tb_boot.sv`、`link.cjs` | RTL 串口下载与执行、每次正常返回恰好一次 EXIT 写。软件链路测试检查 CRC 拒收、分段接收及反复运行 |

回归入口为 `make test`，调用 `scripts/run_regression.py`，逐个编译并执行 `tb_*.v`。通过判据同时要求编译、运行返回码为 0，且输出出现 `PASS`、没有 `FAIL`。Bootloader 的 RTL 回放可用 `bash sw/boot/tests/run.sh mini nano`，需要 Verilator、C++ 工具链、Make 和相应 RISC-V GCC。IDE 的本地模拟用于功能预检，流水线冒险和周期统计以 RTL 用例为准。表中列的是已有测试内容，指令级覆盖应再对照具体断言与完整回归记录。

### 5.2 重要benchmark

| 验证目标 | 激励与检查 |
| --- | --- |
| Load-use 和分支冲刷 | `tb_cpu_top` 将 13 写入 `0x104`，后续 `ADDI` 紧接着读取 `LW` 的目标寄存器，形成先写后读（RAW）依赖。随后 `BEQ` 采纳，跳过向 `0x108` 的存储。最后检查 `0x104 = 13`、`0x108 = 0` 与退出值 13 |
| UART 等待与数据一致性 | `tb_cpu_top` 在 TX 存储到达 MEM 前后使外部 UART 忙，再释放忙状态，检查 UART 接受的字节为 13。SoC 用例进一步在 TX 引脚采样起止位及两帧字节，并检查确实触发过 UART 停顿 |
| 下载失败后的状态恢复 | `vectors.py` 注入超长镜像、错误 CRC 和中断传输，分别期待 `ERR SIZE`、`ERR CRC`、`ERR TIME`。随后尝试 `G` 时检查 `ERR STATE`，保证未完成传输的机器码无法启动 |
| 重复执行与退出值 | 回放两轮 `hello.c`、交互加法、排序和 `display.c`，`tb_boot` 按字节比较终端输出，并检查每次正常结束恰好一次全字写入退出寄存器。联合显示用例启用 `TEST_SEG_LED` 后还检查位选、段码和左右键切换 |

### 5.3 复跑记录与波形

本轮尝试用 Vivado XSim 复跑，当前环境在 elaboration 编译仿真器生成的 C 文件时中止，尚未产出可用于填写回归通过率或 CPI 的新结果。定稿补录完整回归的工具版本、用例数及日志。

> **图位 6　流水线关键波形，待补。** 建议截取相邻 load 与消费者，显示 `id_ex_ctrl_mem_read`、`ex_mem_ctrl_mem_read`、`stall_if_id`、`flush_id_ex`、`pc_write` 及消费者最终写回。再截取一次 EX 重定向，标注 `ex_branch_taken`、PC、两级 flush 及错误路径的写使能。

> **图位 7　SoC 或 Bootloader 回归记录，待补。** 保留 `PASS` 和 `BENCHMARK` 输出，或保留 UART RX/TX 与 `exit_we`、`exit_code` 的波形，标出发送、结束和下一轮运行的时间点。

[RTL 测试用例](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/tree/ea9c725/tb/testbench) · [Bootloader 测试](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/tree/ea9c725/sw/boot/tests)

## 6. FPGA 实现、时序与性能

### 6.1 引脚与实现配置

工程顶层为 `soc_top`，板卡约束位于 `constraints/soc_top_cons.xdc`，为时钟、复位、UART、按键和显示共分配 28 个引脚，I/O 标准为 LVCMOS33。W5 接板载 100 MHz 时钟，U18 接中心复位键，UART TX/RX 分别为 A18/B18。全部引脚映射见附录 B，生成及烧录步骤见第 4.1 节。

### 6.2 布线、时序、资源与功耗

使用 Vivado 2019.1 对集成 Bootloader 与数码管的 `soc_top` 重新综合、布局布线并生成 bitstream。综合日志显示成功读取 `../../sw/boot/boot.hex`，并综合 `seg_led`。I/O 报告确认 UART、左右按键、四位位选、七段、小数点和 LED 均绑定到板级引脚。2294 条可布线网络全部完成，布线错误为 0。以下数据来自同一批次的实现报告。

| 项目 | 本地实现记录 |
| --- | ---: |
| `sys_clk` 约束 | 10.000 ns（100 MHz） |
| 建立最坏裕量 WNS / 总负裕量 TNS | +0.303 ns / 0.000 ns |
| 保持最坏裕量 WHS / 总负裕量 THS | +0.074 ns / 0.000 ns |
| 建立、保持失败端点数 | 0 / 0 |
| Slice LUTs | 1428 / 20800（6.87%） |
| Slice Registers | 774 / 41600（1.86%） |
| Block RAM Tiles | 8 / 50（16.00%） |
| DSP | 0 / 90 |

报告中最差建立路径从 `U_MEM_WB/wb_sel_reg[0]` 到 `u_seg_led/run_count_reg[10]` 的复位端，数据路径延迟为 9.105 ns，其中逻辑 2.607 ns、布线 6.498 ns。此实现满足 100 MHz 时序约束。生成 bitstream 时 DRC 报告 0 项错误、5 项告警，其中 4 项涉及 BRAM 使能路径的异步复位。实板上的复位、串口交互与显示仍需按第 4 节验收。

[时序](implementation/timing_summary.rpt) · [资源](implementation/utilization.rpt) · [引脚](implementation/io.rpt) · [布线](implementation/route_status.rpt) · [DRC](implementation/drc.rpt)

同一设计重跑后生成的 FPGA 配置数据与交付的 bitstream 一致。在典型工艺模型、25 °C 环境温度下，Vivado 估算总片上功耗 **0.114 W**，其中静态 **0.072 W**、动态 **0.042 W**。本轮使用工具默认的信号活动率，未导入应用运行时的开关活动数据，报告整体置信度为 Low。实板功耗尚未测量。[Vivado 功耗报告](implementation/power.rpt)

### 6.3 设计指标与验证结果

| 指标 | 设计目标 | 当前证据与结果 |
| --- | --- | --- |
| 主时钟 | 100 MHz，建立、保持均收敛 | 布线报告 WNS +0.303 ns、WHS +0.074 ns，建立及保持失败端点均为 0 |
| 片上存储 | 32 KiB 统一 RAM，双端口同步读取，数据端按字节写 | RTL 配置 8192 × 32 bit，Vivado 使用 8 个 BRAM Tile，综合日志确认装入 `boot.hex` |
| UART 与本轮退出值 | 115200 baud、8N1，IDE 看到程序输入、输出和退出状态 | UART RX/TX 已在 I/O 报告中绑定，终端交互待实板验收 |
| 板载显示 | 四位十六进制显示、按键切换高低 16 位，LED9 指示结果有效 | 集成版已综合并绑定按键、位选、段码和 LED。高低位切换及小数点待实板验收 |
| 基准吞吐量 | 记录总周期、CPI 及 UART 等待，便于复查瓶颈 | 仓库已有 `tb_soc_top` 计数逻辑，待补本构建对应的 RTL 运行结果 |

`tb_soc_top` 对测试程序输出总周期、有效指令数、UART 等待、load-use 停顿、分支与 RAM 访问次数。CPI 采用「周期数 ÷ 有效指令数」，IPC 为其倒数，按 100 MHz 折算的 MIPS 为 `100 × IPC`。用例同时给出扣除 UART 等待周期后的统计，便于说明串口对该用例吞吐量的影响。该用例是内部基准程序，IDE 的下载和用户输入耗时需另行记录。

【基准实测值待补入。】

> **图位 8　Vivado 时序与资源截图，待补。** 使用与表中或最终 bitstream 对应的 Timing Summary 和 Utilization，保留器件、时钟周期、裕量与资源统计。

## 7. 实验心得

### 7.1 先确认板子运行的到底是哪一份设计

这次有一处具体的版本差异。本地正在用的 IDE 分支有 Bootloader 和退出寄存器，但它的板级端口里没有段码、位选和按键。GitHub 的 `main` 已有显示模块和引脚约束，里面又没有随 IDE 分支提供的 `boot.hex`。因此只拿其中一版的 bitstream，都无法同时看到 IDE 下载和板载退出码显示。集成时保留 `main` 的顶层和 XDC，加入 IDE 分支的 Bootloader 镜像与 RAM 初值参数。最终用综合日志中的 `boot.hex` 读取记录、I/O 报告里的数码管引脚和布线后的时序报告，逐项核对交付的是哪一份设计。这次体会最具体的一点，是工程能生成 bitstream 与生成了预期的 bitstream，需要分别确认。

### 7.2 流水线验证要检查指令留下的结果

观察 PC 是否继续向前，无法判断分支冲刷或 load-use 是否正确。CPU 用例在分支后的错误路径上放了一条存储指令，并要求退出时对应 RAM 地址仍为零。用例也检查前方计算留下的正常写入与退出值。正常结果不对，优先看操作数旁路及读回时序。被跳过的地址出现数据，优先看 `valid`、冲刷和写使能。停顿要保留仍待完成的数据，冲刷则要阻止错误路径的指令修改状态。这两个可观察的结果给波形排查提供了明确的起点。

### 7.3 显示模块也会进入整机最差路径

加入数码管后，本次布线的最差建立路径从 MEM/WB 的写回选择寄存器出发，终点落在 `seg_led` 的运行计数器复位引脚，9.105 ns 中有 6.498 ns 来自布线。显示数据的扫描频率虽然低，但运行指示和退出状态仍由主时钟域内的逻辑产生，因此显示相关控制也会出现在整机时序里。用时序报告定位源和目的，再区分逻辑与布线延迟，能判断应关注哪条控制路径。

### 7.4 不足与改进方向

- 本轮已经能从构建日志和报告确认镜像、引脚和时序，完整 RTL 回归及实板验收记录仍待补。验证时优先补齐 load-use 的停顿与写回波形，以及一次从 `RVBOOT1` 到再次下载的板端记录。
- 当前基准用例包含串口忙等待。后续可用同一套计数口径分别测无串口运算程序和交互程序，观察流水线自身的吞吐量以及 UART 对整段用时的影响。
- Vivado 报告包含 BRAM 使能的异步复位告警。上板时可在串口空闲、下载中断及程序退出后三种状态下分别复位，观察是否恢复到预期的握手和显示状态。

### 7.5 总结

本实验将 CPU 数据通路、同步存储器和串口外设集成为可运行裸机 C 应用的 SoC。取指与访存通过双端口 RAM 并行推进，数据依赖由前递与 load-use 停顿处理，EX 级重定向负责清除错误路径。常驻 Bootloader 将 FPGA 配置与应用下载分开，使同一次上板配置可以支持多轮交互程序。

## 8. 附录

### 附录 A　工程文件索引

| 路径 | 内容 |
| --- | --- |
| `rtl/top/cpu_top.v`、`rtl/core/` | CPU 顶层、流水线、控制、访存及统一 RAM |
| `rtl/soc/` | SoC 顶层、复位同步、UART 以及集成版的 `seg_led.v` |
| `constraints/soc_top_cons.xdc` | Basys 3 板级引脚与 10 ns 时钟约束 |
| `sw/boot/boot.hex`、`sw/boot/loader/` | BRAM 初始化镜像、Bootloader 源码与链接配置 |
| `sw/boot/runtime/`、`sw/boot/examples/` | 应用启动和运行时、验收示例 |
| `sw/boot/windows/`、`sw/boot/web/` | Windows 版 RV32I Studio 及本地 Web 界面 |
| `tb/testbench/`、`sw/boot/tests/` | RTL 定向用例及串口回放 |
| `scripts/create_project.tcl`、`scripts/build.tcl`、`scripts/program_board.tcl` | 创建图形工程、批处理构建及 JTAG 下载 |

### 附录 B　引脚分配

向量引脚按位号从低到高排列，段选、位选及小数点为低有效。

| 顶层信号 | 方向 | 封装引脚 |
| --- | --- | --- |
| `clk`、`rst` | 输入 | W5、U18 |
| `uart_rx` | 输入 | B18 |
| `uart_tx` | 输出 | A18 |
| `btn_left`、`btn_right` | 输入 | W19、T17 |
| `led[9:0]` | 输出 | L1、P1、N3、P3、U3、W3、V3、V13、V14、U14 |
| `seg_n[6:0]` | 输出 | W7、W6、U8、V8、U5、V5、U7 |
| `an_n[3:0]` | 输出 | U2、U4、V4、W4 |
| `dp_n` | 输出 | V7 |

[集成版约束源码](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/blob/1680b02/constraints/soc_top_cons.xdc) · [Vivado 引脚报告](implementation/io.rpt)

### 附录 C　术语简表

| 术语 | 本实验中的含义 |
| --- | --- |
| RAW / load-use | 后续指令需要较早指令的结果。当前一条生产者为 load 且读回未到时，需要停顿 |
| 前递 / 冲刷 | 将后级可用结果旁路给消费者；将错误路径上的流水指令标记无效 |
| MMIO | 通过固定地址用普通 load/store 访问 UART 等外设 |
| BRAM / bitstream | FPGA 片上块存储器；用于配置 FPGA 逻辑、连线及存储初值的文件 |
| WNS / WHS | 最差建立 / 保持时序裕量，本报告以 ns 表示 |
| CPI / IPC | 每条指令平均占用的周期数 / 每周期平均完成的指令数 |

### 附录 D　参考资料

1. 课程《荣誉课实验要求》，实验五。
2. 《Verilog 数字系统设计教程》第 17 章「简化的 RISC CPU 设计」。
3. [RV32I Studio 上板和测试说明](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/blob/ea9c725/sw/boot/README.md)。

## 9. AI 工具使用声明

| 环节 | 使用情况、模型与大致占比 |
| --- | --- |
| 代码设计 | 【由小组按实际情况填写是否使用、具体模型、参与范围和大致占比】 |
| 仿真验证 | 本轮报告整理使用 OpenAI Codex（GPT-6）读取现有测试和实现记录，并尝试复跑仿真。项目原有测试的设计、运行及 AI 使用比例【由小组按实际情况补全】 |
| 综合与实现 | 本轮集成构建、Vivado 批处理执行及报告核对由 OpenAI Codex（GPT-6）协助完成。项目其他综合与上板工作的 AI 参与比例【由小组按实际情况补全】 |
| 报告编写 | 使用 OpenAI Codex（GPT-6）根据课程要求、源码、实现记录和小组提供的架构图起草报告，本次补写章节的初稿文字约 100% 由 AI 起草。终稿中的 AI 参与比例【由小组审校后填写】 |

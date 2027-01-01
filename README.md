# RV32I 五级流水线 CPU 与 Basys 3 SoC

用 Verilog 实现的 32 位 RISC-V 教学处理器，配有 32 KiB 统一 RAM、UART、LED 和四位数码管。板上常驻 Bootloader，电脑上的 **RV32I Studio** 负责编辑、交叉编译和下载 C 程序。只要 FPGA 保持配置，换程序就不需要重新综合。

**[下载 Windows x64 上位机](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/raw/refs/heads/feat/Fixed_Mandelbrot_Set_Explorer/sw/boot/windows/RV32I-Studio.exe)** · [完整操作指南](sw/boot/README.md) · [打包源码 ZIP](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/raw/refs/heads/feat/Fixed_Mandelbrot_Set_Explorer/sw/boot/windows/RV32I-Studio-Windows-source.zip) · [自行构建 EXE](sw/boot/windows/README.md)

![RV32I Studio 在本地模拟模式下运行曼德勃罗全集，右侧显示逐行回传并校验的图像](docs/assets/studio-mandelbrot.png)

图中是**本地模拟**。连接开发板后，右上角会变为绿色「实板在线」。此时 Basys 3 执行同一份 RV32I 机器码，逐行计算像素并通过 USB 串口发回，浏览器负责校验、着色和显示。

## 先跑一个程序

1. Windows 10/11 x64 上双击 `RV32I-Studio.exe`，保留启动窗口。EXE 内置 GCC、Mini、Newlib Nano 和模拟器。若没有自动打开界面，在桌面版 Edge 或 Chrome 中打开窗口显示的本机地址。
2. 初次试用可以保持黄色「本地模拟」。选择「载入示例 → 交互加法」，点击「编译并运行」，看到输入提示后发送 `17 25`，预期输出 `17 + 25 = 42`。
3. 选择「曼德勃罗可视化」，保留「图像渲染」和「全景」，再次运行。等待「图像校验通过」，在图上滚动鼠标缩放，或点击感兴趣的位置将其移到中心。可以直接切换「北部花苞」「海马谷」「西部小岛」。
4. 选择「CPU 压力测试」再运行。CPU 连算两帧并比较结果，只回传统计值。全景预期共 **1,796,002 次迭代**，单帧校验值 `c3a7ffc6`。

| 现场想展示什么 | 建议示例 | 可观察的结果 |
|---|---|---|
| 编译与串口交互 | 交互加法、九九乘法表 | 修改源码，重新运行，对照反汇编和输出 |
| 循环、分支与访存 | 冒泡排序 | 输入 `9 3 -2 8 1 4`，逐轮看到数组变化 |
| 应用重新加载 | Hello 与返回值 | 连续运行两次均打印 `data=7 bss=0`，返回 7 |
| 板上外设 | 数码管退出码 | 返回 `0x12345678`，用左右键查看低、高 16 位 |
| 定点运算和数据传输 | 曼德勃罗可视化 | 观察 256 × 160 图像逐行生成，比较不同景点的迭代次数 |

## 配置开发板

目标板为 **Digilent Basys 3**，器件 `xc7a35tcpg236-1`，输入时钟 100 MHz。若已有包含本版 [boot.hex](sw/boot/boot.hex) 的 bitstream，直接重新加载该文件，跳到连接串口即可。

在可调用 Vivado 的 PowerShell 中进入仓库根目录。连接板卡并上电，先综合，再检查时序报告和 RAM 初始化日志。

```powershell
vivado -mode batch -source scripts/build.tcl
if ($LASTEXITCODE -ne 0) { throw "Vivado build failed" }
```

确认生成 `work/bitstream/soc_top.bit` 后，用 Hardware Manager 的 Program Device 下载，或运行下列命令。

```powershell
vivado -mode batch -source scripts/program_board.tcl
```

[综合脚本](scripts/build.tcl) 在 `work/bitstream` 运行，[soc_top.v](rtl/soc/soc_top.v) 的 `RAM_INIT_FILE` 已设为 `../../sw/boot/boot.hex`。若用图形工程，目录深度不同，请按[上板指南第 3 节](sw/boot/README.md)调整。仅经 JTAG 配置时，断电后需重新下载 bitstream。

**连接串口**时先关闭占用 COM 口的串口助手，按下再松开中央键 BTNC。在 Studio 中点「连接开发板」，选中对应 COM 口，确认绿色状态和 `RVBOOT1` 握手成功，再点「编译并运行」。通信参数为 115200、8N1、无流控。程序正常返回后可继续下载。死循环时按 BTNC，断开并重新连接。

## 硬件结构

![五级流水线简图](docs/lab5-report/assets/RV32I-pipeline-simple.png)

[CPU 顶层](rtl/top/cpu_top.v) 串接 IF 取指、ID 译码、EX 执行、MEM 访存和 WB 写回。以下三条路径适合结合波形阅读。

- **数据相关**由[前递逻辑](rtl/core/forward.v)和[冒险控制](rtl/core/hazard.v)共同处理。遇到尚未就绪的加载结果时冻结前端，在 ID/EX 插入气泡。
- **分支与跳转**在 EX 级确定下一条 PC。发生重定向时冲刷较年轻的错误路径指令。
- **访存与串口**共享地址空间。[统一 RAM](rtl/core/unified_ram.v) 的 A 口同步取指，B 口支持按字节写入。UART 忙时可通过访存停顿向流水线施加反压。

[查看 CPU 完整数据通路大图](docs/lab5-report/assets/RV32I-CPU-flow.png) · [译码和控制信号表](docs/control_table.md) · [LED 与数码管说明](docs/seg_led_display.md)

<details>
<summary>展开 SoC 互连图</summary>

![CPU、双口 RAM、总线、串口和退出寄存器的连接](docs/lab5-report/assets/RV32I-SoC-flow.png)

三张架构图沿用实验报告原图。当前顶层还把退出码和调试信号接到 [seg_led.v](rtl/soc/seg_led.v)，板级端口与引脚以 [soc_top.v](rtl/soc/soc_top.v) 和 [XDC](constraints/soc_top_cons.xdc) 为准。

</details>

### 地址空间与程序生命周期

| 地址 | 访问方式 | 默认 Bootloader 布局或寄存器用途 |
|---|---|---|
| `0x0000–0x0FFF` | RAM | 4 KiB 加载器、返回向量及加载器栈 |
| `0x1000–0x6FFF` | RAM | 24 KiB 应用区，含代码、数据、BSS 和堆，静态占用上限 22 KiB |
| `0x7000–0x7FFF` | RAM | 4 KiB 应用栈，向低地址增长 |
| `0x80000000` | SB | UART TX，写一个字节 |
| `0x80000004` | LBU | UART RX，读出并弹出一个字节 |
| `0x80000008` | LBU | UART 状态，位 0 发送忙、位 1 接收空、位 2 接收满 |
| `0x80002010` | SW | EXIT，锁存 32 位退出码 |

复位后 CPU 从地址 0 执行[加载器](sw/boot/loader/monitor.c)。Studio 按每块最多 512 字节发送二进制程序。加载器从 RAM 读回并校验 CRC32，收到运行命令后跳至 `0x1000`。[启动代码](sw/boot/runtime/start.S) 建立栈、清零 BSS，再调用 `main`。正常返回时加载器写入 EXIT，报告返回值并继续等待下一次下载。

复位后数码管显示 `----`。首次退出后 LED9 点亮，数码管显示低 16 位。按右键查看高 16 位，按左键切回。下一次运行期间保留上次结果，直到新退出码写入。

## 仿真与性能

在仓库根目录运行。常规回归使用 Python 3、Make、Icarus Verilog，静态检查使用 Verilator。

```sh
make test
make lint
vvp sim/build/tb_soc_top.vvp
```

本次回归通过 **23/23** 项测试。最后一条命令重跑 [SoC 测试程序](tb/testbench/tb_soc_top.v)，可查看完整的 `BENCHMARK` 输出。这个短程序包含循环、读写 RAM 和连续两次 UART 发送。

| 同一段程序的计数口径 | 周期 | 退休指令 | CPI |
|---|---:|---:|---:|
| 包含外设等待 | 9,186 | 41 | 224.049 |
| 扣除 9,115 个 UART 停顿周期 | 71 | 41 | 1.732 |

CPI 等于统计区间的周期数除以退休指令数。表中的差距主要来自串口等待，数值只对应这段测试程序。比较不同设计时，应固定工作负载、编译选项和统计区间，同时记录时钟频率及总执行时间。Studio 的模拟器用于检查程序功能，界面耗时不能换算成流水线 CPI。

下面的端到端测试还需要支持 `rv32i/ilp32` 的裸机 GCC、Node.js 及 C++ 构建环境。运行库和工具链配置见[软件指南](sw/boot/README.md)。

```sh
bash sw/boot/tests/run.sh mini
node sw/boot/tests/link.cjs
node sw/boot/tests/mandelbrot.cjs
```

## 仓库导航

| 目录 | 内容 |
|---|---|
| [rtl/core](rtl/core) · [rtl/top](rtl/top) · [rtl/soc](rtl/soc) | 数据通路、CPU 顶层、SoC 及外设 |
| [constraints](constraints) · [scripts](scripts) | 板级约束、Vivado 构建下载脚本和回归入口 |
| [tb](tb) · [sw/boot/tests](sw/boot/tests) | 模块级、SoC、串口加载器和应用测试 |
| [sw/boot](sw/boot) | Bootloader、运行库、示例、网页及 Windows 上位机 |
| [sw/apps](sw/apps) · [sw/demo](sw/demo) | [裸机回显](sw/README.md)和[独立排序演示](sw/demo/README.md)，使用各自的 RAM 初始化镜像 |
| [docs](docs) | 控制表、显示接口说明和架构图 |

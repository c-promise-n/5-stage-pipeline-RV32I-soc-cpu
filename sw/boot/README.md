# RV32I Studio · Basys 3 交互式 C 编程指南

[下载 Windows x64 单文件版（约 48 MiB）](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/raw/refs/heads/feat/Fixed_Mandelbrot_Set_Explorer/sw/boot/windows/RV32I-Studio.exe) · [下载打包源码 ZIP](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/raw/refs/heads/feat/Fixed_Mandelbrot_Set_Explorer/sw/boot/windows/RV32I-Studio-Windows-source.zip) · [查看打包源码和构建说明](windows/README.md)

在电脑上编写单文件 C 程序，点击 **编译并运行**。本机 GCC 生成 RV32I 机器码，上位机通过 USB 串口下载到开发板。板上 CPU 执行程序，`scanf` 从终端读取输入，`printf` 把结果发回终端。程序正常退出后，立即可以下载下一份程序。

**已有本版 Bootloader 的板子可以直接换用新版 EXE。** 首次上板或从固定程序升级时，请用 `sw/boot/boot.hex` 生成并下载 bitstream。同一次 FPGA 配置期间，修改 C 程序只需点一次「编译并运行」。用 JTAG 临时配置的板子断电后，重新下载已保存的 bitstream 即可。建议验收前把新旧两份 `.bit` 都另存到 Vivado 输出目录以外。

## 1. 选择要下载的文件

| 当前情况 | 操作 |
|---|---|
| 已有含本版 Bootloader 的 `boot.bit`，或只想在电脑上模拟 | 只需下载上方 EXE，直接看第 2 节。若板子断电后丢失配置，按第 3 节重新加载 `boot.bit`。 |
| 板上还是回显或固定排序程序 | 准备 EXE 和 [boot.hex](boot.hex)，按第 3 节更新原 Vivado 工程。保留旧的 `.bit` 以便切回。 |
| 首次建立 Vivado 工程 | 下载下面的完整工程，已含数码管 RTL、板级约束与构建脚本。 |
| 希望修改或重新打包上位机 | 下载上方源码 ZIP，解压后在包含 `sw` 的目录按 [Windows 构建说明](windows/README.md) 操作。源码包仅含软件部分。 |

### 获取完整工程

[打开 feat/Fixed_Mandelbrot_Set_Explorer 分支](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/tree/feat/Fixed_Mandelbrot_Set_Explorer)，点 **Code → Download ZIP**，解压到简短英文路径，例如 `D:\rv32`。下文假设该目录下直接包含 `rtl`、`scripts` 和 `sw`，请按实际路径调整。也可以在 PowerShell 中克隆到一个新目录。

```powershell
git clone --branch feat/Fixed_Mandelbrot_Set_Explorer --single-branch https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu.git D:\rv32
cd D:\rv32
```

**已有跑通的旧工程时**，最稳妥的做法是保留旧目录，直接在新目录完成后续步骤。若想沿用旧 Vivado 工程，也可以将新版 `sw/boot/boot.hex` 复制到旧工程同一相对位置，并按第 3 节核对参数。要显示退出码，工程还需包含数码管 RTL、顶层接线与 XDC。电脑端可从任意目录运行 EXE，所需运行库已内置。保留原工程里的 `sw/build/main.hex` 和 `sw/demo/sort.hex`。前者属于本地构建产物，Git 默认忽略。

## 2. Windows 验收电脑双击启动

适用于 Windows 10/11 x64，电脑上需有桌面版 Edge 或 Chrome。EXE 内置 RISC-V GCC 15.2.0、Mini、Newlib Nano、编辑器和模拟器，可离线运行。无需安装 Python、Go、GCC 或串口助手。

1. 双击下载的 **`RV32I-Studio.exe`**。完整工程中的位置为 `sw\boot\windows\RV32I-Studio.exe`。首次启动会把约 122 MiB 的工具解压到 `%LOCALAPPDATA%\RV32I-Studio`，建议预留 250 MiB。
2. **保留启动窗口**。如果界面没有自动打开，用 Edge 或 Chrome 打开窗口显示的本机地址。默认是 `http://127.0.0.1:8765/`，若端口被占用，EXE 会自动选择其他端口。
3. **离线检查**。右上角黄色「本地模拟」表示程序运行在浏览器内。选择「载入示例 → 交互加法」，点击「编译并运行」，看到输入提示后在左下方终端发送 `17 25`。应输出 `17 + 25 = 42` 并返回 0。
4. **实板演示**。若开发板已加载新 bitstream，直接按第 3 节的「连接串口」操作。确认右上角变为绿色「实板在线」后，再点击「编译并运行」。结束时先断开串口，关闭界面，再关闭启动窗口。

### 可选的验收前自检

此 EXE 未做 Windows 代码签名。建议提前在验收机上测试。在 EXE 所在文件夹打开 PowerShell，按下列命令核对文件并测试编译器。预期 SHA-256 见 [Windows 使用说明](windows/README.md)。自检将六个示例分别用两套运行库编译，应看到 12 个 `PASS`。自检无需接板，串口通信需另行验证。

```powershell
Get-FileHash .\RV32I-Studio.exe -Algorithm SHA256
.\RV32I-Studio.exe --self-test
```

## 3. Vivado 上板与数码管验证

### 先确认工程版本

本分支已集成 Bootloader、上位机、数码管 RTL、顶层接线、XDC 和 Vivado 脚本。新克隆的工程直接使用方式 A 即可，无需合并其他分支。

若手动更新已有的数码管工程，请保留该工程的顶层端口、显示接线和约束。复制新版 `sw/boot/boot.hex`，仅将 `rtl/soc/soc_top.v` 的 `RAM_INIT_FILE` 调整为下面所选方式的相对路径。不要用无显示端口的旧顶层覆盖它。

### 方式 A · 脚本综合（推荐用于集成工程）

`scripts/build.tcl` 在 `work/bitstream` 内运行 `synth_design`，所以综合时默认回退两级。普通 RTL 仿真仍默认使用空镜像。

```verilog
parameter RAM_INIT_FILE = `ifdef SYNTHESIS "../../sw/boot/boot.hex" `else "" `endif
```

在能调用 Vivado 的 PowerShell 中，从仓库根目录运行下列命令。此脚本创建内存工程，无需先执行 `create_project.tcl`。

```powershell
vivado -mode batch -source scripts/build.tcl
if ($LASTEXITCODE -ne 0) { throw "Vivado build failed" }
```

确认综合日志无 RAM 初始化或打开 HEX 失败的信息，检查 100 MHz 时序。新文件为 `work/bitstream/soc_top.bit`。连接 Basys 3 并上电后，执行下行或在 Hardware Manager 中用 Program Device 选择该文件。

```powershell
vivado -mode batch -source scripts/program_board.tcl
```

### 方式 B · Vivado 图形工程

1. 打开已有的 `.xpr`。新工程可在仓库根目录的 Vivado Tcl Console 中运行 `source scripts/create_project.tcl`，该脚本会删除并重建 `work/riscv_soc`，请先备份旧工程。
2. **图形工程使用四级路径**。对于 `work/riscv_soc/riscv_soc.runs/synth_1`，将上述参数中的字符串改为 `../../../../sw/boot/boot.hex`。切回方式 A 时还原成两级。自建工程请从实际综合工作目录计算相对路径。
3. 如已综合过，先对 `synth_1` 执行 Reset Run，再运行综合、实现和 Generate Bitstream。检查 RAM 初始化日志与 100 MHz 时序。连接板卡并上电，在 Hardware Manager 中选择 `work/riscv_soc/riscv_soc.runs/impl_1/soc_top.bit` 下载。

### 连接串口

关闭占用同一 COM 口的串口助手和旧网页。按下再松开中央复位键 **BTNC（U18）**。点击 Studio 的「连接开发板」并选择对应串口。确认右上角为绿色 **实板在线 · 115200**，终端显示 `RVBOOT1` 握手成功。断开后会回到本地模拟。可将通过验证的 bitstream 另存为 `boot.bit`。

### 检查退出码

在实板在线时，选择「载入示例 → 数码管退出码」加载 [display.c](examples/display.c)，或直接输入以下程序，点击「编译并运行」。

```c
int main(void) {
    return 0x12345678;
}
```

- 复位后数码管显示 `----`。第一次正常返回后，终端显示十进制返回值 `305419896`，LED9 点亮，默认显示低 16 位 `5678`。
- 按右键显示高 16 位 `1234`，小数点亮。按左键切回 `5678`。保持低位模式，再运行「Hello 与返回值」应更新为 `0007`，再运行返回 0 的程序应更新为 `0000`。
- 显示内容取自 `main` 的返回值或 Newlib 的 `exit(status)`，与 `printf` 打印的数字相互独立。希望显示计算结果时，可让函数返回该结果。数码管按十六进制显示，例如十进制 42 对应 `002A`。
- 现有硬件的 `exit_valid` 只在复位时清零。第一次退出后 LED9 常亮、LED0 停止闪烁，下一次运行期间仍保留上次的退出码，直到新的返回值覆盖它。CPU 会继续处理串口下载，无需在两次运行间复位。死循环、强制复位和失败的下载不会产生正常返回码。

## 4. 验收现场建议

先让大家看到右上角绿色状态，再请老师提供输入。

1. **现场改代码**。载入「交互加法」，按 Ctrl+Enter，等出现 `Enter two integers:` 后输入 `17 25`，按 Enter。蓝色是电脑本地显示的输入，白色是程序的输出。确认返回值为 0。把原来打印加法的整行替换为下面这一行，重新编译运行，输入相同的两个数，应得到 `17 * 25 = 425`。可以点「反汇编」查看实际生成的指令。

   ```c
   printf("%d * %d = %d\n", a, b, a * b);
   ```

2. **观察数组变化**。选「冒泡排序」，点「编译并运行」，输入 `9 3 -2 8 1 4`。程序在板上的 RAM 中交换元素，每一轮打印一次，最后一行应为 `Pass 5 | -2 1 3 4 8 9`。把比较符号 `>` 改成 `<` 再运行可演示降序。
3. **证明可重复加载**。连续运行两次「Hello 与返回值」。两次都应看到 `data=7 bss=0` 和返回值 7。每次下载都重写初始数据，启动代码清零 BSS，正常退出后返回常驻加载器。
4. **自写程序**。编辑左侧 `main.c` 或打开本机的单个 UTF-8 C 文件。Ctrl+S 下载源码，草稿只在当前浏览器本地保存。「仅编译」检查报错并生成反汇编和 BIN，不传到板上。导出的 BIN 链接到 `0x1000`，不能直接当成 RAM 初始化文件。

### 曼德勃罗可视化与压力测试

**已经用 Studio 跑通交互加法的板子，只需换新版 EXE。** 这次改动保留了 CPU、Bootloader 和串口协议。验收前可以先在黄色「本地模拟」中熟悉操作。现场请确认右上角为绿色「实板在线」。

1. 选择「载入示例 → 曼德勃罗可视化」，运行库选「Mini · 整数 I/O」，运行模式选「图像渲染」，预设景点选「全景」。点「编译并运行」，等图像从上至下画完。程序就绪后 Studio 自动发送模式，收到视口提示后再发送参数，无需手输。
2. 看到「图像校验通过」和返回值 0 后，将光标移到明暗交界处。**向上滚动放大，向下滚动缩小，单击将该处移至中心**。也可以按 `+` 或 `−` 围绕中心放大或缩小两倍。「复位视口」恢复全景参数，不会复位开发板。
3. 直接选择「北部花苞」「海马谷」或「西部小岛」。首帧通过后，切换景点或缩放都会复用已编译的 BIN 再次下载，交给当前 CPU 重新计算。连续操作停下约 0.3 秒后才发送，计算期间视口控件暂时锁定。切换目标、修改源码或更换运行库后，需重新点「编译并运行」。
4. 选择「CPU 压力测试」，选好景点再点「编译并运行」。CPU 按相同参数连续计算两帧，比较总迭代次数与 FNV-1a 校验值，只回传结果。全景应显示「两轮结果一致」、`1,796,002` 次迭代、`c3a7ffc6` 和返回值 0。切回「图像渲染」后再运行即可恢复图像。

| 预设景点 | 五个输入整数 | 单帧总迭代次数 |
|---|---|---:|
| 全景 | `-2048 0 12288 64 16384` | 898,001 |
| 北部花苞 | `-512 3160 2048 40 16384` | 904,659 |
| 海马谷 | `-3000 1280 1700 48 16384` | 1,201,344 |
| 西部小岛 | `-5420 0 3072 48 16384` | 1,047,142 |

**手动指定视口**时，先选「预设景点 → 终端手输」，再点「编译并运行」。等终端出现 `Viewport Q12` 后按下列顺序输入一行，按 Enter。无需输入模式号。可先试 `-2048 0 12288 16 16384`，单帧应有 334,167 次迭代，校验值为 `015c93fc`。

```text
center_x center_y view_width max_iter bailout_sq
```

- 中心实部和虚部范围均为 `-8192..8192`，视口宽度为 `1024..16384`，逃逸半径平方为 `4096..16384`。这四个量采用 Q12，实际值等于输入整数除以 4096。相对全景的缩放范围为 0.75× 至 12×。
- 第四项 `max_iter` 是普通整数，取值 `8..128`。全景中心为 `(-0.5, 0)`，宽度 3，最多迭代 64 次，逃逸半径平方为 4。输入越界时程序返回 2，重新运行即可。

**如何解释画面与耗时**

- C 程序逐行计算 256 × 160 个像素，板上只需 256 字节行缓冲。Studio 收到每行就上色，最后核对行数、迭代总数和八位 FNV-1a 校验值。全景单帧应为 `c3a7ffc6`。若界面提示校验失败，即使 CPU 正常返回 0，也应检查数据传输后重试。
- 「确认参数后耗时」从 Studio 收到 CPU 的 `@CFG` 确认开始，到收到图像或压力测试结果为止，排除了编译、下载和手动输入时间。图像模式仅像素行就有 82,400 字节，在 115200、8N1 下传输至少约 7.15 秒，另有计算开销。压力模式省去像素传输，仍包含少量通信和主机处理时间。两种耗时都不能用于直接计算 CPI。
- 本版 Windows EXE 编译该示例时，Mini 静态占用 4,160 字节，Newlib Nano 占用 16,848 字节。若本地模拟达到指令上限，可复位模拟器后降低迭代上限再试。

## 5. 能运行多大的程序

| 地址（含首尾） | 大小 | 用途 |
|---|---:|---|
| `0x0000–0x0FFF` | 4 KiB | 常驻加载器、返回向量和加载器栈 |
| `0x1000–0x6FFF` | 24 KiB | 应用代码、常量、初始化数据、BSS 和堆 |
| `0x7000–0x7FFF` | 4 KiB | 应用栈，从 `0x8000` 向低地址增长 |

- 链接器给堆至少预留 2 KiB，因此静态占用上限为 22 KiB，包含对齐。界面显示静态占用和传输字节数，无法测量动态栈深。避免大局部数组和过深递归。
- 默认 **Mini** 适合验收，支持 `getchar`、`putchar`、`puts`、整数版 `printf` 和 `scanf`。输出可用 `%d %i %u %x %X %s %c %%`，输入可用 `%d %u %x %c` 及限定长度的字符串，例如 `char s[32]; scanf("%31s", s);`。十六进制输入直接写数字，不带 0x。每行发送最多 127 字节，自动附加 LF。先等提示再发下一行。
- **Newlib Nano** 已集成到 EXE，源码启动时需要带 nano.specs 的工具链，支持更多标准库函数，占用更大。两种配置都未启用浮点格式化。请显式写 `return 0;`。此环境运行裸机单文件程序，没有操作系统、文件系统和进程隔离。
- 仅运行可信源码。编译器可访问本机头文件，程序能写整块板上 RAM。CRC32 用于检查传输错误。误写加载器区域后需重新 Program Device。
- 本地模拟执行相同的启动代码和应用机器码，针对示例实现 RV32I 整数指令和串口轮询。它不模拟流水线、波特率和 FIFO 时序，不能用来测 CPI。普通程序单批上限为 1200 万条指令；曼德勃罗示例为 20 亿条。单批输出上限为 128 KiB。

## 6. 快速排错

| 现象 | 处理 |
|---|---|
| EXE 报内置编译器缺失或缓存损坏 | 关闭所有 Studio 窗口，重命名 `%LOCALAPPDATA%\RV32I-Studio` 缓存目录，再启动 EXE 重新解压并执行自检。 |
| Python 版找不到 GCC、nano.specs | 按第 8 节检查页面底部工具链版本、PATH 和 CROSS。先选 Mini，重启启动脚本。 |
| 无法打开网页 | 确认启动窗口仍在运行，复制窗口显示的完整网址。EXE 可能改用其他端口，浏览器草稿也按端口分别保存。 |
| 串口打不开或等不到 RVBOOT1 | 检查 COM 口、占用和 bitstream。关闭 Studio 串口后，也可用串口助手设为 115200、8N1、无流控，按 BTNC 或发送 ASCII 问号，应收到 RVBOOT1。测试结束先关闭助手。 |
| ERR CRC、ERR TIME 或传输超时 | 下载被中断或数据损坏。按 BTNC，重新连接后完整下载，下载期间不要切换页面或发送其他串口数据。 |
| 程序在等输入 | 发送所需个数的参数，避免在 scanf 格式末尾加空格或换行。 |
| 程序死循环或卡住 | 实板按 BTNC，再「断开串口 → 连接开发板」。断开连接本身不会停止 CPU。本地模拟可点「复位模拟器」。 |
| Application too large | 改用 Mini，缩小数组和字符串，检查 BSS。不要把超大的数组挪到 4 KiB 栈上。 |
| 想退回旧演示 | 可下载备份的旧 bitstream。重新综合时，方式 A 用 `../../sw/demo/sort.hex` 或已有的 `../../sw/build/main.hex`，方式 B 对应路径前再加两级 `../../`。 |

## 7. 答辩时怎么解释 Bootloader

复位从地址 0 启动。上位机先发 `?`，加载器回 `RVBOOT1`。上位机发 `L` 加三个小端 32 位数，依次为长度、CRC32 和本轮编号。板端检查长度，回 `SEND` 后接收每块最多 512 字节的 BIN，非末块回 `NEXT`。最后从 RAM 读回计算 CRC32，匹配才发 `READY`。收到 `G` 后回复 `RUN`，跳到 `0x1000`。应用初始化栈、全局指针和 BSS 后调用 main。返回时经地址 4 回到加载器。加载器对 `0x80002010` 执行一次 32 位写入，锁存本轮的退出码，然后通过 UART 报告本轮编号和相同的返回值，再次等待下载。协议应答均以 LF 结束。代码见 `loader/monitor.c`、`runtime/start.S` 和 `web/link.js`。

使用完整工程复现测试时在仓库根目录执行以下命令。测试依赖 Python 3、Icarus Verilog、Verilator、C++、Make 和交叉编译器。使用 xPack 可同时测试两套运行库，只有普通裸机 GCC 时去掉 nano。Node 测试可选。

```sh
make test
make lint
bash sw/boot/tests/run.sh mini nano
node sw/boot/tests/link.cjs
node sw/boot/tests/mandelbrot.cjs
```

串口测试在 `work/bitstream` 下按综合默认路径加载随仓库提交的 `boot.hex`，核对每次正常返回只写一次退出码。有显示模块时，还会检查实际段码、LED 和高低位切换。修改加载器源码后可运行 `python3 sw/boot/build.py loader` 重建镜像，之后需要重新生成 bitstream。仅修改上位机中的应用源码无需此步骤。

## 8. 可选的 Python 源码启动方式

修改网页或调试 Python 编译服务时，可以使用下面的流程。Windows 单文件版已内置工具链，日常演示可以跳过本节。

1. 先安装 Python 3.10 或更新的 Python 3，确认 PowerShell 中 `py -3 --version` 或 `python --version` 可用。
2. 如果电脑已有支持 `rv32i/ilp32` 的裸机 GCC 和配套 binutils，且已加入 PATH，可直接跳至下一步。否则在 Windows x64 上双击 **`sw\boot\install-gcc.cmd`**。它从 [xPack 官方发布页](https://github.com/xpack-dev-tools/riscv-none-elf-gcc-xpack/releases/tag/v15.2.0-1) 下载约 444 MiB 的 ZIP，核对 SHA-256 后解压到 `sw\boot\tools`，不修改系统 PATH。建议预留 3 GB 空间。网络受限时可在别处下载 [Windows x64 原始 ZIP](https://github.com/xpack-dev-tools/riscv-none-elf-gcc-xpack/releases/download/v15.2.0-1/xpack-riscv-none-elf-gcc-15.2.0-1-win32-x64.zip)，原名放进 `tools`，再双击安装脚本。
3. 双击 **`sw\boot\start.cmd`**，保留命令窗口。若默认浏览器不支持串口，请用桌面版 Edge 或 Chrome 访问 [http://127.0.0.1:8765/](http://127.0.0.1:8765/)。不要直接打开 HTML。无需安装串口助手、Make、Node 或 Python 第三方包。

对应的 PowerShell 操作如下，安装指令只需在缺少工具链时执行一次。

```powershell
cd D:\rv32\sw\boot
.\install-gcc.cmd
.\start.cmd
```

若手动安装，目录层级应类似 `sw\boot\tools\xpack-15.2.0-1\bin\riscv-none-elf-gcc.exe`。也可在同一 PowerShell 窗口中先设置 `$env:CROSS = 'D:\gcc\bin\riscv-none-elf-'` 再启动。macOS/Linux 将对应的交叉编译器加入 PATH 后在仓库根目录运行 `python3 sw/boot/server.py`。本地服务仅监听 127.0.0.1，停止时在窗口按 Ctrl+C。

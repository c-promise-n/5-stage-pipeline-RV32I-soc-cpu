# RV32I Studio · Basys 3 交互式 C 编程指南

[下载 Windows x64 单文件版（约 48 MiB）](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/raw/refs/heads/feat/uart-boot-ide/sw/boot/windows/RV32I-Studio.exe) · [下载打包源码 ZIP](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/raw/refs/heads/feat/uart-boot-ide/sw/boot/windows/RV32I-Studio-Windows-source.zip) · [查看打包源码和构建说明](windows/README.md)

在电脑上编写单文件 C 程序，点击 **编译并运行**。本机 GCC 生成 RV32I 机器码，上位机通过 USB 串口下载到开发板。板上 CPU 执行程序，`scanf` 从终端读取输入，`printf` 把结果发回终端。程序正常退出后，立即可以下载下一份程序。

**首次上板和从旧版升级到数码管版时，都要用新的 `sw/boot/boot.hex` 重新生成并下载 bitstream。** 现有 Windows EXE 可以继续用。 同一次 FPGA 配置期间，修改 C 程序只需点一次「编译并运行」。用 JTAG 临时配置的板子断电后，重新下载已保存的 bitstream 即可。建议验收前把新旧两份 `.bit` 都另存到 Vivado 输出目录以外。

## 1. 选择要下载的文件

| 当前情况 | 操作 |
|---|---|
| 已有含本版 Bootloader 的 `boot.bit`，或只想在电脑上模拟 | 只需下载上方 EXE，直接看第 2 节。若板子断电后丢失配置，按第 3 节重新加载 `boot.bit`。 |
| 板上还是回显或固定排序程序 | 准备 EXE 和 [boot.hex](boot.hex)，按第 3 节更新原 Vivado 工程。保留旧的 `.bit` 以便切回。 |
| 首次建立 Vivado 工程 | 下载下面的软件分支。需要数码管时，请按第 3 节同时使用队友的显示硬件和约束。 |
| 希望修改或重新打包上位机 | 下载上方源码 ZIP，解压后在包含 `sw` 的目录按 [Windows 构建说明](windows/README.md) 操作。源码包仅含软件部分。 |

### 获取完整工程

[打开 feat/uart-boot-ide 分支](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/tree/feat/uart-boot-ide)，点 **Code → Download ZIP**，解压到简短英文路径，例如 `D:\rv32`。下文假设该目录下直接包含 `rtl`、`scripts` 和 `sw`，请按实际路径调整。也可以在 PowerShell 中克隆到一个新目录。

```powershell
git clone --branch feat/uart-boot-ide --single-branch https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu.git D:\rv32
cd D:\rv32
```

**已有跑通的旧工程时**，最稳妥的做法是保留旧目录，直接在新目录完成后续步骤。若想沿用旧 Vivado 工程，也可以将新版 `sw/boot/boot.hex` 复制到旧工程同一相对位置，并按第 3 节核对参数。要显示退出码，工程还需包含数码管 RTL、顶层接线与 XDC。电脑端可从任意目录运行 EXE，所需运行库已内置。保留原工程里的 `sw/build/main.hex` 和 `sw/demo/sort.hex`。前者属于本地构建产物，Git 默认忽略。

## 2. Windows 验收电脑双击启动

适用于 Windows 10/11 x64，电脑上需有桌面版 Edge 或 Chrome。EXE 内置 RISC-V GCC 15.2.0、Mini、Newlib Nano、编辑器和模拟器，可离线运行。无需安装 Python、Go、GCC 或串口助手。

1. 双击下载的 **`RV32I-Studio.exe`**。完整工程中的位置为 `sw\boot\windows\RV32I-Studio.exe`。首次启动会把约 122 MiB 的工具解压到 `%LOCALAPPDATA%\RV32I-Studio`，建议预留 250 MiB。
2. **保留启动窗口**。如果界面没有自动打开，用 Edge 或 Chrome 打开窗口显示的本机地址。默认是 `http://127.0.0.1:8765/`，若端口被占用，EXE 会自动选择其他端口。
3. **离线检查**。右上角黄色「本地模拟」表示程序运行在浏览器内。选择「载入示例 → 交互加法」，点击「编译并运行」，看到输入提示后在右下方发送 `17 25`。应输出 `17 + 25 = 42` 并返回 0。
4. **实板演示**。若开发板已加载新 bitstream，直接按第 3 节的「连接串口」操作。确认右上角变为绿色「实板在线」后，再点击「编译并运行」。结束时先断开串口，关闭界面，再关闭启动窗口。

### 可选的验收前自检

此 EXE 未做 Windows 代码签名。建议提前在验收机上测试。在 EXE 所在文件夹打开 PowerShell，按下列命令核对文件并测试编译器。预期 SHA-256 见 [Windows 使用说明](windows/README.md)。自检将五个示例分别用两套运行库编译，应看到 10 个 `PASS`。自检无需接板，串口通信需另行验证。

```powershell
Get-FileHash .\RV32I-Studio.exe -Algorithm SHA256
.\RV32I-Studio.exe --self-test
```

## 3. Vivado 上板与数码管验证

### 先确认工程版本

软件分支提供 Bootloader、上位机及 `soc_top.v` 的初始化参数。数码管模块、顶层接线、约束和批处理脚本来自队友的 [feat/led_seg_dispaly 分支](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/tree/feat/led_seg_dispaly)（验证版本 `70758bb`）。**单独使用软件分支时，按方式 B 调整路径即可通过串口验收。数码管显示还需要合入显示硬件。** 已包含 `rtl/soc/seg_led.v`、数码管顶层接线、对应 XDC 和 `scripts/build.tcl` 的集成工程可直接使用方式 A。

若从第 1 节的全新软件分支克隆开始，可在本地新建集成分支。以下步骤不会推送或改动队友的远端分支。

```powershell
git switch -c local/studio-display
git fetch origin feat/led_seg_dispaly
git merge --no-edit FETCH_HEAD
```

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

在实板在线时，点击「打开文件」载入 [display.c](examples/display.c)，或直接输入以下程序，点击「编译并运行」。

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

在「载入示例」选择 **曼德勃罗可视化**，运行库选 **Mini · 整数 I/O**。渲染图提高到 **256 × 160（40,960 像素）**。为不占用宝贵的片上 RAM，C 程序逐行计算、校验并发送像素，只保留一行缓冲；整帧像素在浏览器端重组，板端行缓冲仅 256 字节。图像数据约 82 KiB，115200 baud 下传输需要数秒。当前构建的静态 RAM 用量为 Mini **4,160 字节**、Newlib Nano **16,864 字节**，都低于应用区 22 KiB 上限。

```text
center_x center_y view_width max_iter bailout_sq
```

前四个视口参数和逃逸半径平方均为 **Q12 定点整数**：实际数值 = 输入值 ÷ 4096。例如默认视口 `-2048 0 12288 64 16384` 表示中心 `(-0.5, 0)`、宽度 `3`、最大迭代 `64`、逃逸半径平方 `4`。可试用缩放参数 `-2253 205 2048 96 12288`，显示中心附近更精细的边界；本地模拟想快速检查，可先把最大迭代设为 `32`。合法范围：中心实部/虚部 `-8192..8192`、视口宽度 `1024..16384`、最大迭代 `8..128`、逃逸半径平方 `4096..16384`。Studio 会在收到程序就绪标记后再发送模式，避免程序跳转期间过早发送。退出码 2 表示模式或参数格式/范围无效；终端会显示具体原因。请只输入五个 Q12 整数，不要重复输入模式值。

Studio 等待程序发出就绪标记后再发送运行模式；收到参数提示后，在左侧终端提交视口参数。程序会在计算前回显接受的参数，并在图像下方显示当前视口。

- **图像渲染**：CPU 使用 Q12 定点整数计算 256 × 160 个像素，逐行回传迭代数据；Studio 校验像素总数和 FNV-1a 校验和，再绘制彩色图像。
- **CPU 压力测试**：CPU 按输入的同一组参数连续计算两帧，不回传图像，只在完成后报告结果；Studio 显示迭代总数和运行耗时。耗时是从程序启动到收到结果的端到端时间，包含输入、启动及少量 UART 通信，不是 CPU 周期数或 CPI。

成功时终端显示 `PASS`，Studio 显示退出码 0；有数码管时应显示 `0000`。图像计算或压力测试校验失败会显示 `FAIL` 并返回非零退出码。渲染模式下 UART 传输仍会影响显示的总耗时；压力测试不发送图像，更适合比较 CPU 计算负载。更高迭代参数会增加运行时间；本地模拟的曼德勃罗指令预算为 20 亿条、输出上限为 128 KiB，超出时会提示复位模拟器，建议降低迭代次数，或在实板上运行。

此示例仅增加 Studio 内网页面和 C 示例，不修改 Bootloader、CPU RTL 或 bitstream。使用打包的 Windows EXE 时，网页和示例内嵌在 EXE 中；要在其他电脑上使用更新后的可视化界面，需按 [Windows 构建说明](windows/README.md)重新打包。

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

复现测试时在仓库根目录执行以下命令。RTL 测试依赖 Verilator、C++、Make 和交叉编译器。使用 xPack 可同时测试两套运行库，只有普通裸机 GCC 时去掉 nano。Node 测试可选。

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

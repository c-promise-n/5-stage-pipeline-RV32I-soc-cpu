# RV32I Studio · Basys 3 交互式 C 编程指南

在电脑上编写单文件 C 程序，点击 **编译并运行**。本机 GCC 生成 RV32I 机器码，上位机通过 USB 串口下载到开发板。板上 CPU 执行程序，`scanf` 从终端读取输入，`printf` 把结果发回终端。程序正常退出后，立即可以下载下一份程序。

**第一次需要生成含 Bootloader 的 bitstream。** 同一次 FPGA 配置期间，修改 C 程序只需点一次「编译并运行」。用 JTAG 临时配置的板子断电后，重新下载已保存的 bitstream 即可。建议验收前把新旧两份 `.bit` 都另存到 Vivado 输出目录以外。

## 1. 拿到代码

[打开 feat/uart-boot-ide 分支](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/tree/feat/uart-boot-ide)，点 **Code → Download ZIP**，解压到简短英文路径，例如 `D:\rv32`。下文假设该目录下直接包含 `rtl`、`scripts` 和 `sw`，请按实际路径调整。也可以在 PowerShell 中克隆到一个新目录。

```powershell
git clone --branch feat/uart-boot-ide --single-branch https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu.git D:\rv32
cd D:\rv32
```

**已有跑通的旧工程时**，最稳妥的做法是保留旧目录，直接在新目录完成后续步骤。若想沿用旧 Vivado 工程，也可以只复制新分支的 `sw/boot/boot.hex` 到旧工程同一相对位置，并在旧工程修改第 3 节的一行参数。电脑端仍从新目录启动，编译依赖新分支的 `sw/uart.c`、`sw/uart.h`、`sw/board.h` 和 `sw/syscalls.c`。保留原工程里的 `sw/build/main.hex` 和 `sw/demo/sort.hex`。前者属于本地构建产物，Git 默认忽略。

## 2. Windows 上准备上位机

1. 先安装 Python 3.10 或更新的 Python 3，确认 PowerShell 中 `py -3 --version` 或 `python --version` 可用。
2. 如果电脑已有支持 `rv32i/ilp32` 的裸机 GCC 和配套 binutils，且已加入 PATH，可直接跳至下一步。否则在 Windows x64 上双击 **`sw\boot\install-gcc.cmd`**。它从 [xPack 官方发布页](https://github.com/xpack-dev-tools/riscv-none-elf-gcc-xpack/releases/tag/v15.2.0-1) 下载约 444 MiB 的 ZIP，核对 SHA-256 后解压到 `sw\boot\tools`，不修改系统 PATH。建议预留 3 GB 空间。网络受限时可在别处下载 [Windows x64 原始 ZIP](https://github.com/xpack-dev-tools/riscv-none-elf-gcc-xpack/releases/download/v15.2.0-1/xpack-riscv-none-elf-gcc-15.2.0-1-win32-x64.zip)，原名放进 `tools`，再双击安装脚本。
3. 双击 **`sw\boot\start.cmd`**，保留命令窗口。若默认浏览器不支持串口，请用桌面版 Edge 或 Chrome 访问 [http://127.0.0.1:8765/](http://127.0.0.1:8765/)。不要直接打开 HTML。无需安装串口助手、Make、Node 或 Python 第三方包。
4. 右上角黄色 **本地模拟** 表示当前在浏览器中执行机器码。选「载入示例 → 交互加法」，点「编译并运行」，在右下输入框发送 `17 25`。看到 `17 + 25 = 42` 和返回值 0，即可确认本机编译和交互正常。若只做本地练习可跳过下一节。

对应的 PowerShell 操作如下，安装指令只需在缺少工具链时执行一次。

```powershell
cd D:\rv32\sw\boot
.\install-gcc.cmd
.\start.cmd
```

若手动安装，目录层级应类似 `sw\boot\tools\xpack-15.2.0-1\bin\riscv-none-elf-gcc.exe`。也可在同一 PowerShell 窗口中先设置 `$env:CROSS = 'D:\gcc\bin\riscv-none-elf-'` 再启动。macOS/Linux 将对应的交叉编译器加入 PATH 后在仓库根目录运行 `python3 sw/boot/server.py`。本地服务仅监听 127.0.0.1，停止时在窗口按 Ctrl+C。

## 3. Vivado 首次上板

1. **沿用已有工程**时直接打开对应的 `.xpr`。**全新目录**中，可在 Vivado Tcl Console 运行下面两行。脚本会删除并重建当前仓库的 `work/riscv_soc`，请勿在未备份的旧工程里重复执行。

   ```tcl
   cd D:/rv32
   source scripts/create_project.tcl
   ```

2. 确认顶层为 `soc_top`。打开 Vivado Sources 中实际参与综合的 `rtl/soc/soc_top.v`，核对下行。新分支已经设置好，仅旧工程需要手动改这一行。

   ```verilog
   parameter RAM_INIT_FILE = `ifdef SYNTHESIS "../../../../sw/boot/boot.hex" `else "" `endif
   ```

   路径以 `work/riscv_soc/riscv_soc.runs/synth_1` 为起点。自建工程层级不同时，按实际 `synth_1` 目录调整相对路径。可在 Tcl Console 用 `file exists D:/rv32/sw/boot/boot.hex` 确认文件存在。分支内已提供 8192 行的镜像，无需手动编译 Bootloader。

3. 若此前综合过，先在 **Design Runs → synth_1 → Reset Run** 清除旧结果。运行 **Run Synthesis → Run Implementation → Generate Bitstream**。检查综合日志中没有 `boot.hex` 打开失败、RAM 初始化失败等消息，检查 100 MHz 时序是否满足。另存 `work/riscv_soc/riscv_soc.runs/impl_1/soc_top.bit` 为 `boot.bit`。
4. 接上 Basys 3 的 USB 数据线并上电，打开 **Hardware Manager → Open Target → Auto Connect → Program Device**，选择新生成的 bitstream。
5. 关闭串口助手、旧演示网页和占用同一 COM 口的其他软件。按下再松开中央复位键 **BTNC（U18）**。在 Studio 点 **连接开发板**，选择对应串口。可在设备管理器的「端口 (COM 和 LPT)」里通过拔插确认设备。
6. 等右上角变为绿色 **实板在线 · 115200**，终端显示 `RVBOOT1` 握手成功。此后点击「编译并运行」才会往板上下载。连接失败会报错并停止，不会在后台自动切换为模拟执行。主动「断开串口」会回到黄色本地模拟。

## 4. 验收现场建议

先让大家看到右上角绿色状态，再请老师提供输入。

1. **现场改代码**。载入「交互加法」，按 Ctrl+Enter，等出现 `Enter two integers:` 后输入 `17 25`，按 Enter。蓝色是电脑本地显示的输入，白色是程序的输出。确认返回值为 0。把原来打印加法的整行替换为下面这一行，重新编译运行，输入相同的两个数，应得到 `17 * 25 = 425`。可以点「反汇编」查看实际生成的指令。

   ```c
   printf("%d * %d = %d\n", a, b, a * b);
   ```

2. **观察数组变化**。选「冒泡排序」，点「编译并运行」，输入 `9 3 -2 8 1 4`。程序在板上的 RAM 中交换元素，每一轮打印一次，最后一行应为 `Pass 5 | -2 1 3 4 8 9`。把比较符号 `>` 改成 `<` 再运行可演示降序。
3. **证明可重复加载**。连续运行两次「Hello 与返回值」。两次都应看到 `data=7 bss=0` 和返回值 7。每次下载都重写初始数据，启动代码清零 BSS，正常退出后返回常驻加载器。
4. **自写程序**。编辑左侧 `main.c` 或打开本机的单个 UTF-8 C 文件。Ctrl+S 下载源码，草稿只在当前浏览器本地保存。「仅编译」检查报错并生成反汇编和 BIN，不传到板上。导出的 BIN 链接到 `0x1000`，不能直接当成 RAM 初始化文件。

## 5. 能运行多大的程序

| 地址（含首尾） | 大小 | 用途 |
|---|---:|---|
| `0x0000–0x0FFF` | 4 KiB | 常驻加载器、返回向量和加载器栈 |
| `0x1000–0x6FFF` | 24 KiB | 应用代码、常量、初始化数据、BSS 和堆 |
| `0x7000–0x7FFF` | 4 KiB | 应用栈，从 `0x8000` 向低地址增长 |

- 链接器给堆至少预留 2 KiB，因此静态占用上限为 22 KiB，包含对齐。界面显示静态占用和传输字节数，无法测量动态栈深。避免大局部数组和过深递归。
- 默认 **Mini** 适合验收，支持 `getchar`、`putchar`、`puts`、整数版 `printf` 和 `scanf`。输出可用 `%d %i %u %x %X %s %c %%`，输入可用 `%d %u %x %c` 及限定长度的字符串，例如 `char s[32]; scanf("%31s", s);`。十六进制输入直接写数字，不带 0x。每行发送最多 127 字节，自动附加 LF。先等提示再发下一行。
- **Newlib Nano** 需要带 nano.specs 的工具链，支持更多标准库函数，占用更大。两种配置都未启用浮点格式化。请显式写 `return 0;`。此环境运行裸机单文件程序，没有操作系统、文件系统和进程隔离。
- 仅运行可信源码。编译器可访问本机头文件，程序能写整块板上 RAM。CRC32 用于检查传输错误。误写加载器区域后需重新 Program Device。
- 本地模拟执行相同的启动代码和应用机器码，针对示例实现 RV32I 整数指令和串口轮询。它不模拟流水线、波特率和 FIFO 时序，不能用来测 CPI。单批执行上限为 1200 万条指令、64 KiB 输出。

## 6. 快速排错

| 现象 | 处理 |
|---|---|
| 找不到 GCC、nano.specs | 检查页面底部工具链版本、PATH 和 CROSS。先选 Mini，重启启动脚本。 |
| 无法打开网页 | 确认启动窗口仍在运行，用完整的 127.0.0.1 地址。端口被旧服务占用时先在旧窗口按 Ctrl+C。 |
| 串口打不开或等不到 RVBOOT1 | 检查 COM 口、占用和 bitstream。关闭 Studio 串口后，也可用串口助手设为 115200、8N1、无流控，按 BTNC 或发送 ASCII 问号，应收到 RVBOOT1。测试结束先关闭助手。 |
| ERR CRC、ERR TIME 或传输超时 | 下载被中断或数据损坏。按 BTNC，重新连接后完整下载，下载期间不要切换页面或发送其他串口数据。 |
| 程序在等输入 | 发送所需个数的参数，避免在 scanf 格式末尾加空格或换行。 |
| 程序死循环或卡住 | 实板按 BTNC，再「断开串口 → 连接开发板」。断开连接本身不会停止 CPU。本地模拟可点「复位模拟器」。 |
| Application too large | 改用 Mini，缩小数组和字符串，检查 BSS。不要把超大的数组挪到 4 KiB 栈上。 |
| 想退回旧演示 | 直接下载备份的旧 bitstream，或把同一参数改回 `../../../../sw/demo/sort.hex` 或已有的 `../../../../sw/build/main.hex` 并重新综合。 |

## 7. 答辩时怎么解释 Bootloader

复位从地址 0 启动。上位机先发 `?`，加载器回 `RVBOOT1`。上位机发 `L` 加三个小端 32 位数，依次为长度、CRC32 和本轮编号。板端检查长度，回 `SEND` 后接收每块最多 512 字节的 BIN，非末块回 `NEXT`。最后从 RAM 读回计算 CRC32，匹配才发 `READY`。收到 `G` 后回复 `RUN`，跳到 `0x1000`。应用初始化栈、全局指针和 BSS 后调用 main。返回时经地址 4 回到加载器，报告本轮编号和返回值，再次等待下载。协议应答均以 LF 结束。代码见 `loader/monitor.c`、`runtime/start.S` 和 `web/link.js`。

复现测试时在仓库根目录执行以下命令。RTL 测试依赖 Verilator、C++、Make 和交叉编译器。使用 xPack 可同时测试两套运行库，只有普通裸机 GCC 时去掉 nano。Node 测试可选。

```sh
make test
make lint
bash sw/boot/tests/run.sh mini nano
node sw/boot/tests/link.cjs
```

测试直接使用随仓库提交的 boot.hex。修改加载器源码后可运行 `python3 sw/boot/build.py loader` 重建镜像，之后需要重新生成 bitstream。仅修改上位机中的应用源码无需此步骤。

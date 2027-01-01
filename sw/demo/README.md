# Basys 3 · RV32I 排序演示操作指南

> 本页步骤针对 `demo/uart-sort`。当前 `feat/uart-boot-ide` 分支默认使用 [Bootloader](../boot/README.md)。使用本页的独立排序网页时，请根据综合目录选择排序镜像并重新生成 bitstream。图形工程使用 `../../../../sw/demo/sort.hex`，队友的 `scripts/build.tcl` 从 `work/bitstream` 使用 `../../sw/demo/sort.hex`。

在 `demo/uart-sort` 分支中，板上的 CPU 负责比较、交换、写回 RAM 和校验结果。电脑运行 [sort.html](sort.html)，通过 USB 串口发指令并显示 CPU 返回的数组。**本分支直接加载 `sw/demo/sort.hex`，原来的 `sw/build/main.hex` 保持不变。** 两份镜像可以同时保存在工程中，每份 bitstream 启动一个程序。

- **只看演示效果**　下载分支到本地，用桌面版 Edge 或 Chrome 打开 `sw/demo/sort.html`，选择「乱序」并点「运行」。此时右上角标明「RTL 仿真回放」，数据来自 Verilator 对 SoC 串口引脚的仿真。
- **实板验收**　完成下面的步骤，确认右上角显示「实板在线」后再开始。仓库提供[预编译镜像](sort.hex)，Windows 上无需安装 Make 或 RISC-V 编译器。

## 1. 手动更新已有回显工程

1. 从 [demo/uart-sort 分支](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/tree/demo/uart-sort) 选择 **Code → Download ZIP**，解压到单独的文件夹。也可以使用本次提供的手动更新包。
2. 将解压出的 `sw/demo` 文件夹复制到原工程的 `sw` 目录下，确保有 `sw/demo/sort.hex` 和 `sw/demo/sort.html`。保留原工程的 `sw/build/main.hex`。
3. 在原工程的 Vivado **Sources** 中打开 `rtl/soc/soc_top.v`，只将 `RAM_INIT_FILE` 参数里的 `../../../../sw/build/main.hex` 改为 `../../../../sw/demo/sort.hex`，保留原有条件编译语句并保存。若已经使用本分支最新版，以上文件已就位，可直接进行第 2 节。

也可以在仓库根目录通过 Git 更新。运行前请先保存本地改动。

```powershell
git fetch origin
git switch demo/uart-sort
git pull --ff-only origin demo/uart-sort
```

## 2. 检查镜像和原 bitstream

| 用途 | 文件 | 操作 |
| --- | --- | --- |
| 排序验收 | `sw/demo/sort.hex` | 由本分支的顶层直接加载，文件名不变 |
| 原回显程序 | `sw/build/main.hex` | 原样保留，演示时无需访问 |
| 已验证的回显 bitstream | `work/riscv_soc/riscv_soc.runs/impl_1/soc_top.bit` | 如要快速切回，重置综合运行前另存为工程输出目录之外的 `echo.bit` |

若此前已经用排序镜像覆盖了原 HEX，请先从原备份恢复回显镜像。新路径不依赖这份备份。

## 3. 重新生成并下载 bitstream

1. 已经跑通回显时，直接打开同一仓库中的 `work/riscv_soc/riscv_soc.xpr`。只有首次建工程才需要从仓库根目录在 Vivado Tcl Console 执行 `source scripts/create_project.tcl`。该脚本会删除并重建 `work/riscv_soc`。
2. 确认顶层是 `soc_top`。仓库默认综合目录为 `work/riscv_soc/riscv_soc.runs/synth_1`，综合时的 `RAM_INIT_FILE` 为 `../../../../sw/demo/sort.hex`。若 Vivado 工程另行覆盖了这个参数，请同步更新或移除覆盖。
3. 如果已有综合结果，在 **Design Runs** 右键 `synth_1`，选择 **Reset Run**。再点 **Generate Bitstream**，允许重新运行综合和实现。检查日志中没有 `readmemh` 文件加载错误，确认 100 MHz 时序满足要求。
4. 连接 Basys 3 的 PROG USB 数据线，打开电源。在 Vivado 选择 **Open Hardware Manager → Open Target → Auto Connect → Program Device**，下载新生成的 `work/riscv_soc/riscv_soc.runs/impl_1/soc_top.bit`。
5. 按下再松开中央 **BTNC** 键，等一秒。仅替换电脑上的 HEX 或按复位键无法更新已下载的布线和 BRAM 初值。

## 4. 连接浏览器

先关闭占用该 COM 口的串口助手。若之前在 PowerShell 中打开了串口，先按 Ctrl+C 停止接收循环，再在原窗口执行 `$port.Close()`。

```powershell
[System.IO.Ports.SerialPort]::GetPortNames()
Start-Process msedge.exe -ArgumentList ('"' + (Resolve-Path .\sw\demo\sort.html).Path + '"')
```

也可直接用桌面版 Chrome 或 Edge 打开文件。点击 **连接 Basys 3**，选中该板对应的 COM 口，等待右上角出现 **实板在线**。页面会自动使用 115200、8N1。实板在线时，底部显示 `UART RX` 和原始应答。

如果本地文件不能访问串口，在仓库根目录运行以下命令并保持窗口开启，再从浏览器访问 [本地演示页](http://127.0.0.1:8080/sort.html)。

```powershell
python -m http.server 8080 --bind 127.0.0.1 --directory sw/demo
```

## 5. 一分钟验收演示

1. 选择「乱序」，点两次「单步」。第一次交换 82 和 24，第二次交换 82 和 67。黄色标记本次比较的位置，底部显示板端应答。
2. 将每步间隔改为 100 ms，点「运行」。绿色表示已经就位。最后 CPU 会检查数组升序和每个数的出现次数，成功时返回 `PASS`。
3. 分别选择「正序」「逆序」，每次选择后点「运行」。正序只需扫一轮就能提前结束，逆序每次相邻比较都要交换。
4. 请观众输入 12 个 1 到 99 的整数，用空格或逗号分隔。点「载入数据」，再点「运行」。这里可以故意包含重复数字，验证排序后元素没有丢失。

| 预设 | 比较次数 | 交换次数 |
| --- | ---: | ---: |
| 乱序 | 66 | 41 |
| 正序 | 11 | 0 |
| 逆序 | 66 | 66 |
| 含重复值 | 56 | 17 |

一次「单步」对应一次相邻元素比较，需要执行多条机器指令。计数反映算法操作次数。网页间隔与 UART 传输影响演示速度，不能用于计算流水线 CPI。

## 6. 排查和恢复

| 现象 | 处理方法 |
| --- | --- |
| 显示「RTL 仿真回放」 | 当前是离线记录，先连接板子。若连接后按了 BTNC，请重新连接。 |
| 串口无法打开 | 关闭其他终端和同一页面的其他标签页，确认选择正确 COM 口。 |
| 仍然看到 Echo ready | 检查 Vivado 使用的顶层文件和参数路径是否指向 `sw/demo/sort.hex`，再重置综合运行并下载新 bitstream。 |
| 需要恢复原回显 | 直接在 Hardware Manager 下载保留的 `echo.bit`。如需重新综合回显版，将参数路径改回 `../../../../sw/build/main.hex`，再生成并下载 bitstream。 |

若要单独检查 UART，请先让浏览器断开连接。打开串口助手，设置 115200、8N1、无流控，按行发送 ASCII 命令，每行末尾加 LF 或 CRLF。

| 命令 | 应答 |
| --- | --- |
| `?` | `RV32I SORT 1` |
| `L 82 24 67 38 91 16 53 75 30 62 45 12` | 载入 12 个数，各项之间用单个空格，返回初始状态 |
| `N` | 进行一次比较，返回一个状态 |
| `R` | 连续执行到结束，逐步输出全部剩余状态 |

每行依次为状态、累计比较次数、累计交换次数、左下标（从 0 开始）、本次是否交换、未就位元素数和 12 个当前数值。`STEP` 表示未完成，`PASS` 或 `FAIL` 表示校验结果，`ERR` 表示输入无效。初始状态的下标和交换标记为占位值。

## 可选：从源码重新构建

修改 [sw/apps/sort.c](../apps/sort.c) 后，可在有 GNU Make、Python 3 和 RV32I 交叉工具链的环境中从仓库根目录执行以下命令，在 `sw/build/sort/` 中独立构建、检查容量并更新 `sw/demo/sort.hex`。该命令不改动原来的 `sw/build/main.hex`。随后从第 3 节开始重新生成 bitstream。

```sh
make -C sw sort
```

网页内嵌的离线记录对应本分支的预编译镜像。修改固件不会自动刷新离线记录。

# Basys 3 上的 RV32I 裸机程序

[下载 Windows x64 单文件版（约 48 MiB）](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/raw/refs/heads/feat/Fixed_Mandelbrot_Set_Explorer/sw/boot/windows/RV32I-Studio.exe) · [下载打包源码 ZIP](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/raw/refs/heads/feat/Fixed_Mandelbrot_Set_Explorer/sw/boot/windows/RV32I-Studio-Windows-source.zip)

**本分支默认加载 [UART Bootloader](boot/boot.hex)。** 批处理综合从 `work/bitstream` 使用 `../../sw/boot/boot.hex`，Vivado 图形工程从 `synth_1` 使用 `../../../../sw/boot/boot.hex`。 验收电脑上双击 `sw\boot\windows\RV32I-Studio.exe` 即可启动。首次配置开发板请看 [RV32I Studio 上板和交互式 C 编程指南](boot/README.md)。需要重新打包时请看 [Windows 构建说明](boot/windows/README.md)。独立的[排序演示](demo/README.md)和下文的回显程序都需要切换初始化镜像并重新生成 bitstream。

Studio 内置交互加法、冒泡排序、数码管退出码、曼德勃罗可视化、九九乘法表和 Hello 与返回值。用鼠标探索分形或运行两轮 CPU 压力测试，请看[操作指南第 4 节](boot/README.md)。

默认软件构建目标 [apps/board.c](apps/board.c) 在每次复位后检查 `.data` 初值、`.bss` 清零和两个 RAM 字的读写，然后一直回显串口收到的字节。原有的 [newlib 示例](apps/hello.c) 可单独构建。以下命令均在仓库根目录执行。

## 1. 生成 RAM 镜像

需要 GNU Make、Python 3、支持 `rv32i/ilp32` 的裸机 GCC 和 binutils。默认程序无需 newlib。

```sh
make -C sw check
```

`sw/Makefile` 自动查找常用交叉编译器。也可显式指定前缀，例如 `make -C sw check CROSS=riscv64-elf-` 或 `make -C sw check CROSS=riscv-none-elf-`。从根目录用 `make sw` 时，根 Makefile 默认传入 `riscv64-unknown-elf-`。

成功后使用 **`sw/build/main.hex`**。每行是一个小端组装的 32 位字，第 0 行对应复位 PC 0，末尾补零至 8192 字。构建还会生成 ELF、链接映射、未补满的 BIN 和 COE。当前 `unified_ram` 用 `$readmemh`，无需导入 COE。

## 2. 切换到回显程序并上板

1. 新建工程时，在仓库根目录启动 Vivado 并在 Tcl Console 运行 `source scripts/create_project.tcl`。该脚本会删除并重建 `work/riscv_soc`，已有工程可以直接打开。
2. 要使用回显程序，将 `rtl/soc/soc_top.v` 中 `RAM_INIT_FILE` 的综合路径改为 `../../../../sw/build/main.hex`，该路径以图形工程的 `work/riscv_soc/riscv_soc.runs/synth_1` 为起点。若使用队友的 `scripts/build.tcl`，则改为 `../../sw/build/main.hex`。自建工程若目录层级不同，按实际综合工作目录覆盖此参数。
3. 运行综合、实现和 Generate Bitstream。检查综合日志中没有 RAM 文件打开失败的消息，并检查 100 MHz 时序。**每次更换固件都要重新运行综合和实现，再生成并下载 bitstream**。若 Vivado 没有检测到外部 HEX 变化，先对综合运行执行 Reset Run。
4. 通过 Hardware Manager 下载到 Basys 3。打开 USB 串口，设为 **115200、8N1、无流控、关闭本地回显**，按下再松开中央复位键（U18）。

正常输出如下。

```text
RV32I RAM OK
Echo ready
```

输入 `abc` 应收到 `abc`。再次按复位键应重复输出启动信息。若看到 `RAM FAIL`，检查镜像和启动段布局。回显按字节原样发送，终端不会自动补换行。RX FIFO 深度为 16，TX 帧之间存在空隙，连续满速发送大块数据可能丢字节。

## 3. 本地验证

```sh
make -C sw sim     # 需要 Icarus Verilog，重新构建默认回显程序
make test          # 仓库原有 RTL 回归
```

[串口测试](tests/tb_board.sv) 以 100 MHz 运行完整 SoC。它从与综合目录同深的工作目录启动，通过 `RAM_INIT_FILE` 显式加载回显镜像，不依赖综合默认值。测试检查启动信息、8N1 帧、连续字节回显（含 0x00、0xff）、UART 选通、空 FIFO 误读和第二次复位。普通 RTL 仿真默认保留空白 RAM，供已有测试自行写程序。Vivado 的宏行为见 [AMD UG901](https://docs.amd.com/r/2025.1-English/ug901-vivado-synthesis/Macro-Example-Two)。

## 4. 其他应用

```sh
make -C sw check CROSS=riscv-none-elf- APP=apps/hello.c
make -C sw check APP=apps/board.c       # 恢复默认镜像
```

`hello.c` 需要带 newlib-nano 的工具链，例如 CI 使用的 xPack 15.2.0-1。它测试软乘除、排序、递归、malloc 和 printf，正常结束时输出校验和 `0xf9eb7bb7`，等待发送完成后写入 EXIT。该应用结束后不回显。用这版 xPack 开启 `FLOAT=1` 会使浮点 printf 超出 32 KiB，请保留默认值 0。

自定义程序用 `APP=apps/文件名.c` 指定。不需要 libc 的程序加 `NEWLIB=0`。查看反汇编和段大小可将 `check` 换成 `dis` 或 `size`，并保留相同的应用和工具链参数。普通应用共用 `build/main.hex`。排序演示使用独立目录 `build/sort/`，执行 `make -C sw sort` 可更新 `demo/sort.hex`。

## 5. 启动和外设约定

复位只重启 CPU 和外设，BRAM 内的写入仍然保留。[link.ld](link.ld) 在运行时 `.data` 后存放一份初值。[crt0.S](crt0.S) 建立 16 字节对齐的栈、设置 gp、复制初值并清空 `.bss`，再调用 `main`。栈顶为 `0x8000`，预留 4 KiB 栈。`check` 按堆起始地址检查 24 KiB 静态预算，包含初值副本和对齐空间。

| 地址 | 操作 | 作用 |
| --- | --- | --- |
| `0x00000000–0x00007fff` | 读写 | 32 KiB 统一 RAM |
| `0x80000000` | SB | TXDATA，发送前等待 STATUS bit 0 清零 |
| `0x80000004` | LBU | RXDATA，读一次弹出一个字节 |
| `0x80000008` | LBU | STATUS，bit 0 发送忙，bit 1 接收空，bit 2 接收满 |
| `0x80002010` | SW | EXIT，锁存 32 位退出码，供仿真和数码管观察 |

三个 UART 寄存器都要求 `strb=0001`。[uart_try_getc](uart.c) 在 FIFO 空时返回 -1，`uart_getc` 阻塞等待。newlib 的 `_read` 等到首字节后只读取当前可用数据，`_write` 原样输出。

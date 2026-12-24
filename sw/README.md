# sw —— 流水线版本的裸机软件（newlib + 桩函数）

这套东西让流水线 CPU 能跑 C 程序：启动代码、链接脚本、newlib 的系统调用桩、
串口驱动，以及一个上板冒烟程序。**不含任何 RTL**，与当前 RTL 的接口边界见第 5 节。

---

## 1. 与 RTL 的契约

| 项 | 值 | 由谁保证 |
|---|---|---|
| 复位 PC | `0x0000_0000` | RTL（`pc_fetch` 的复位值）与 `link.ld` 的 `.text` 起始地址 |
| RAM | `0x0000_0000`，32 KB，统一地址空间 | `board.h` / `link.ld` / `bus.v` 三处一致 |
| MMIO | `0x8000_0000`；当前 `bus.v` 只译码 UART（`0x8000_0000/4`）和 EXIT（`0x8000_2010`） | `bus.v` |
| UART TX | `0x8000_0000` | **必须用 8 位 store（SB，wstrb=0001）**写低 8 位；32 位 SW 会被硬件拒绝；读 bit0 = tx_busy；`uart_top` 默认 115200 |
| UART RX | `0x8000_0004` | **当前 RTL 未实现 RX**（读回仍是 tx_busy），软件暂不使用 |
| 退出/停机 | `0x8000_2010` | 写任意值（含 0）都会置 `exit_valid`，并把写入值锁存到 `exit_code`，testbench 监视 |

地址常量集中在 [`board.h`](board.h)，改地址只改这一个文件（再同步 `bus.v` 和
`link.ld` 的容量）。

**统一地址空间**是这套软件的前提：newlib 的 printf 一项就有 12~18KB 代码，
如果指令和数据分开（哈佛），`.rodata` 会落在数据存储器里，4KB 的 DMEM 装不下。
所以流水线版本需要一块 32KB 的统一 RAM（= 8192 个 32 位字），取指和访存各用一个口。

---

## 2. 构建

工具链必须带 newlib：

```bash
# 注意：Ubuntu 的 gcc-riscv64-unknown-elf 不带 newlib（实测 -lc 直接失败），别用。
# 用 xpack 的 riscv-none-elf-gcc（自带 newlib），下载后把 bin 加进 PATH：
#   https://github.com/xpack-dev-tools/riscv-none-elf-gcc-xpack/releases
riscv-none-elf-gcc -march=rv32i -mabi=ilp32 -print-file-name=libc.a   # 必须返回绝对路径
riscv-none-elf-gcc -print-multi-lib | grep rv32i

make CROSS=riscv-none-elf-
```

```bash
make            # build/main.elf / main.bin / main.hex / main.coe
make check      # 容量预算检查（默认上限 24 KB）
make size       # 各段大小
make dis        # 反汇编（源码混排）
make FLOAT=1    # 打开 %f（链接 -u _printf_float，会多 6~10KB）
```

产物：

| 文件 | 用途 |
|---|---|
| `build/main.hex` | `$readmemh` 格式，一行一个 32 位字，第 0 个字 = 地址 0 |
| `build/main.coe` | Vivado Block Memory Generator 的初始化文件 |
| `build/main.elf` | 反汇编 / 调试 / 在 ISS 上跑 |
| `build/main.map` | 段与符号地址 |

RTL 侧接法（推断 BRAM 或 BMG 都行）：

```systemverilog
reg [31:0] mem [0:8191];              // 32 KB
initial $readmemh("sw/build/main.hex", mem);
```

`bin2hex.py` 会打印需要的深度；镜像通常 1000~6000 个字，8192 字足够。

---

## 3. 文件职责

| 文件 | 干什么 | 出错时的典型现象 |
|---|---|---|
| `link.ld` | 决定 `.text/.data/.bss/堆/栈` 的地址 | 一上电就跑飞、全局变量乱 |
| `crt0.S` | 建栈 → 设 gp → 清 `.bss` → 调 `main` → 写退出码 | `main` 进去就死、`.bss` 非 0 |
| `syscalls.c` | newlib 的 8 个系统调用桩（`_write`/`_sbrk`/…） | printf 无输出、malloc 失败 |
| `uart.c/.h` | 轮询式串口（只 TX；等 busy 后用 **8 位 SB** 写 TXD） | 只打出每行第一个字符 / 完全无输出 |
| `apps/hello.c` | 冒烟程序：`.data/.bss`、软乘除、递归、malloc、printf | —— |
| `board.h` | 地址映射（唯一事实来源） | 三处地址不一致 |

---

## 4. 为什么用 newlib + 桩

- printf 的边界语义（宽度、精度、flags、负数、舍入）有成百上千个组合，
  不值得自己维护；
- `%f`、`malloc`、`snprintf` 这些自己写成本更高；
- 省下的时间放在 CPU 和流水线上。

代价是代码体积：**newlib-nano 的 printf 约 12~18KB**，加软乘除、malloc 约 20KB。
32KB RAM 里给它 24KB 预算，剩 8KB 给栈（4KB）和堆。

`make check` 会在超过 24KB 时报错——放在 CI 里，超了当场失败，
而不是等上板才发现栈和堆叠在一起。

---

## 5. 当前 RTL 与软件的接口现状

已由当前 RTL 支持（`soc_top` / `bus.v` / `uart_reg.v` / `exit_reg.v`）：

1. **32KB 统一 RAM**：`rtl/core/unified_ram.v`，A 口取指、B 口访存；
   `link.ld` 的 32KB 和 `board.h` 的地址与之一致，`sw/build/main.hex` 用作 `INIT_FILE`。
2. **`0x8000_2010` 退出寄存器**：`exit_reg.v` 在任意有效字节写时置 `exit_valid`，
   `exit_code` 锁存写入值；软件 `crt0.S` / `_exit` 都用 32 位 `SW` 写。
3. **UART TX**：`0x8000_0000` 的写必须让 `uart_wstrb == 4'b0001`：
   `sw/uart.c` 已改用 `volatile uint8_t` 的 8 位 store（`SB`），不能用 32 位 `SW`；
   读 `0x8000_0000` 的 bit0 为 `tx_busy`。`uart_top` 默认 115200，
   PC 串口工具要设为 115200 8N1（`board.h` 的 `UART_BAUD`）。

当前 RTL 尚未实现、软件不能自行补上的部分：

- **UART RX**：`rtl/soc` 只有 `uart_tx`，`uart_reg` 对 `0x8000_0004` 仍返回 `tx_busy`；
  因此 `uart_try_getc()` 目前恒返回 `-1`。若要做 shell/RX，需要 RTL 增加
  `uart_rx`，并在 `uart_reg` 中把 `0x8000_0004` 的读数据做成
  `{16'b0, rx_data[7:0], 8'b0, rx_valid}`（bit0=有数据、bit15:8=字节，和旧软件注释一致）。
- **timer**：`board.h` 中的 `0x8000_1000` 区间目前 `bus.v` 未译码；性能统计/timer 轮询
  需要 RTL 增加 timer 和 MMIO 译码。
- **GPIO**：`0x8000_2000/4/8`（SW/SEG7/LED）目前 `bus.v` 未译码，只有 `0x8000_2010` 的 exit；
  需要硬件补齐后才能使用。

---

## 6. 故障排查

| 现象 | 先查这里 |
|---|---|
| 一上电 PC 就跑到别处 | `pc_fetch` 的复位值是否为 0；`_start` 是否在镜像第 0 字 |
| `main` 一进去就挂 | `sp` 是否 = `0x0000_8000`；RAM 是否真有 32KB |
| 全局变量初值全 0 | `.data` 是否随镜像加载（LMA≠VMA 时会这样） |
| 未初始化全局变量非 0 | `crt0` 的清零循环或 `__bss_start/__bss_end` |
| printf 完全没输出 | `_isatty` 返回 1？`_write` 返回 n？UART 地址对不对？ |
| 只打出每行第一个字符 / 完全无输出 | UART 写是否用了 `SB`（wstrb=0001）；`uart_top` 波特率（115200）与串口工具是否一致；busy 位/反压 |
| `malloc` 返回 NULL | `_sbrk` 的 `__heap_end - __heap_start` 够不够 |
| 链接报 `undefined reference to memcpy` | 用了 `-nostdlib`？本工程只该用 `-nostartfiles` |
| 链接报 `cannot find -lc` | 工具链没有 newlib 或没有 rv32i multilib |
| printf 打 `%f` 是空白 | 需要 `make FLOAT=1`（`-u _printf_float`） |

---

## 7. 想加 `__attribute__((constructor))` 或 C++ 静态构造

需要 `__libc_init_array`，而它依赖 `_init` 和 `__init_array_start/end`。
本工程用 `-nostartfiles` + 自定义链接脚本，这些符号默认不存在，所以 `crt0.S`
里**没有**调用它。要启用的话三处一起改：

1. `link.ld` 里加：

   ```ld
   .init_array : { __init_array_start = .; KEEP(*(.init_array*)) __init_array_end = .; } > RAM
   ```

2. `syscalls.c` 里加空实现：`void _init(void) {}`、`void _fini(void) {}`
3. `crt0.S` 在 `call main` 之前加 `call __libc_init_array`

没有这些需求就别加——多一个符号就多一处链接失败的可能。

---

## 8. 如果 RTL 是哈佛结构

统一地址空间是最省事的前提。如果流水线版本仍是"指令存储器 + 4KB 数据存储器"，
软件要改两处，而且要接受 `.rodata` 挤占数据空间：

```ld
MEMORY {
  IMEM (rx)  : ORIGIN = 0x00000000, LENGTH = 32K
  DMEM (rwx) : ORIGIN = 0x00000000, LENGTH = 4K     /* 地址重叠，按段分别导出 */
}
```

并把 `.text` 放 `IMEM`、`.rodata/.data/.bss` 放 `DMEM`，最后用
`objcopy -j .text` / `-j .rodata -j .data` 分别导出两个 hex。
代价是 newlib 的 `.rodata`（格式串、ctype 表）可能 1~3KB，4KB 的 DMEM 会很紧张。
**推荐还是改成统一 32KB。**

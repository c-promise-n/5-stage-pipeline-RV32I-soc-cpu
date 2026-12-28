# RV32I 排序演示

## 快速开始

直接用桌面 Edge 或 Chrome 打开 sort.html。默认「RTL 仿真回放」使用在 Verilator 上运行本固件、从 soc_top.uart_tx 引脚按 115200 8N1 解码的记录。四组输入可离线播放。只有握手成功后才显示「实板在线」。

## 在 Basys 3 上运行

1. 使用已经跑通回显的 feat/sw-board-boot 工程。先将演示包解压到独立文件夹，例如 D:\RV32I-Demo。请保留原回显 bitstream 和 HEX 文件。
2. 在仓库根目录启动 PowerShell，将预编译固件复制到现有初始化文件位置。下面的命令只需执行一次。

```powershell
$demo = 'D:\RV32I-Demo'
New-Item -ItemType Directory -Force .\sw\build | Out-Null
if (Test-Path .\sw\build\main.hex) {
    Copy-Item .\sw\build\main.hex .\sw\build\echo-backup.hex -ErrorAction Stop
}
Copy-Item "$demo\main.hex" .\sw\build\main.hex
(Get-Content .\sw\build\main.hex).Count # 8192
```

3. 在 Vivado 中对 synth_1 执行 Reset Run，再 Generate Bitstream。核对综合日志中没有 readmemh 失败，确认 100 MHz 时序，然后通过 Hardware Manager 下载新生成的 soc_top.bit。请保留原工程的 RAM_INIT_FILE 设置。每次更换 HEX 都需要重新生成 bitstream。
4. 关闭原串口助手。如果用过 PowerShell 串口脚本，先 Ctrl+C，再执行 `$port.Close()`。按一下开发板中央 BTNC，稍等一秒。
5. 打开 sort.html，点击「连接 Basys 3」，选择本板的 COM 口。等右上角显示「实板在线」，再点「单步」或「运行」。Web Serial 使用 115200 8N1，每次应答完才请求下一步。若本地文件无法访问串口，在解压目录运行 `python -m http.server 8080 --bind 127.0.0.1`，在 Edge / Chrome 打开 http://127.0.0.1:8080/sort.html 。
6. 实板连接时，输入 12 个 1 到 99 的整数，用空格或逗号分隔，点「载入数据」。运行时可暂停，重置可以恢复初始数组。若按了板上的复位键，请重新连接。

若仍打印 Echo ready，说明板子运行的是回显固件。检查 HEX 位置、重新综合并下载最新 bitstream。恢复演示前的状态可以直接下载保留的旧 bitstream，后续综合前也要恢复旧 HEX。

## 约一分钟的演示

- 选择乱序，按两次「单步」。观察黄色位置。第一次把 82 和 24 交换，第二次把 82 和 67 交换。底部显示 CPU 发回的原始 UART 数据。
- 设为 100 ms，点「运行」。每轮末尾，已就位的最大值变成绿色。CPU 会在完成时检查升序及每个元素的出现次数，通过后发回 PASS。
- 切到正序，再试逆序。12 个数正序只比较 11 次，交换 0 次。逆序比较 66 次，交换 66 次。让观众随意给出 12 个数字，验证输入和结果。
- 说明 CPU 负责从 RAM 读数、比较、条件跳转、交换写回和最终校验。网页负责发指令和画图。一次「单步」是一次相邻元素比较，包含多条机器指令。计数为算法操作次数，播放时间受串口和界面间隔影响，不能用于推算 CPI 或流水线性能。

## 源码及串口协议

演示包中的 sw/apps/sort.c 可复制到原工程同名位置。在有交叉编译器和 GNU Make 的环境下，仓库根目录运行以下命令可重新生成镜像。

```sh
make -C sw check APP=apps/sort.c NEWLIB=0
```

默认执行 make -C sw 或 make -C sw sim 会重新生成原回显固件。演示包中的 sort.html 为独立单文件，离线记录对应随包提供的 HEX，修改固件不会自动更新离线记录。

若不使用网页，可在串口助手中按行发送 ASCII 命令，末尾加 LF 或 CRLF。一次只打开一个串口客户端。

| 命令 | 行为 |
| --- | --- |
| ? | 返回 RV32I SORT 1 |
| L 82 24 67 38 91 16 53 75 30 62 45 12 | 载入 12 个数，返回初始状态，各项之间用单个空格 |
| N | 进行一次比较，返回一个状态 |
| R | 连续执行到结束，逐步输出全部剩余状态 |

应答依次为状态、累计比较次数、累计交换次数、左下标（从 0 开始）、本次是否交换、未就位元素数和 12 个当前数值。STEP 表示未完成，PASS 或 FAIL 表示校验结果，ERR 表示输入无效。初始状态的下标和交换标记为占位值。

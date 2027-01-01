# RV32I Studio 单文件版 · Windows x64

[下载 Windows x64 单文件版（约 48 MiB）](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/raw/refs/heads/feat/Fixed_Mandelbrot_Set_Explorer/sw/boot/windows/RV32I-Studio.exe) · [下载打包源码 ZIP](https://github.com/c-promise-n/5-stage-pipeline-RV32I-soc-cpu/raw/refs/heads/feat/Fixed_Mandelbrot_Set_Explorer/sw/boot/windows/RV32I-Studio-Windows-source.zip) · [完整上板指南](../README.md)

将 `RV32I-Studio.exe` 复制到 Windows 10/11 x64 电脑，双击启动。EXE 内置本地编译服务、编辑器、模拟器、RV32I 交叉编译工具和两套 C 运行库。验收时无需安装 Python、Go、GCC、串口助手或联网。请保留一款支持 Web Serial 的桌面浏览器（Edge 或 Chrome）。

## 现场操作

1. 首次启动会将约 122 MiB 的编译工具放在 `%LOCALAPPDATA%\RV32I-Studio`。请留出至少 250 MiB 可用空间，并保持启动窗口打开。若应用窗口没有自动出现，用 Edge 或 Chrome 打开启动窗口显示的本机地址，默认为 `http://127.0.0.1:8765/`。端口被占用时会选择其他端口，草稿按地址分别保存。
2. 想先离线检查，保持黄色「本地模拟」。选「载入示例 → 交互加法」，点击「编译并运行」，看到输入提示后发送 `17 25`，应得到 `17 + 25 = 42`。
3. 上板前请确认 Basys 3 已经配置了包含 `sw/boot/boot.hex` 的 bitstream，并且系统能看到板子的 COM 口。若此前烧录的是旧版 Bootloader、固定排序或回显程序，请按[上板指南第 3 节](../README.md)用新版 `boot.hex` 重新生成 bitstream。本分支已包含数码管硬件和约束。已有本版 Bootloader 的板子只需更新 EXE 即可使用新景点。仅通过 JTAG 配置的板卡断电后须重新加载 bitstream。可提前保存 `boot.bit` 带到现场。
4. 关闭其他占用串口的程序，按下并松开 BTNC。点击「连接开发板」，选相应 COM 口。右上角变为绿色「实板在线」后，点击「编译并运行」，此时程序会通过 UART 下载到 CPU。运行「数码管退出码」示例 验证数码管。复位后首次运行默认显示 `5678`，按右键显示 `1234`，按左键切回。
5. 选择「曼德勃罗可视化 → 图像渲染 → 全景」，点「编译并运行」。图像校验通过后，用滚轮缩放、点击居中，或直接选择「北部花苞」「海马谷」「西部小岛」。切到「CPU 压力测试」后需再次点击运行。手动输入和参考结果见[操作指南第 4 节](../README.md)。
6. 程序正常返回后可继续运行下一个。若程序卡住，按 BTNC，断开并重新连接串口。结束时先断开串口，关闭应用界面，再关闭启动窗口。若要移除本地编译缓存，可在程序关闭后删除上述 RV32I-Studio 缓存目录。

## 验收前检查

当前构建的 EXE 共 50,039,808 字节。SHA-256 为 `d190aed83d1d2d9c67efed477162a552294809e312f7f599764aa645ad648c0b`。

只编译可信的 C 源码。程序未做 Windows 代码签名，建议提前在验收机上按当地软件管理要求测试。可在 PowerShell 中运行以下可选命令。第二行离线编译六个示例的 Mini 和 Newlib Nano 版本，应得到十二个 PASS。

```powershell
Get-FileHash .\RV32I-Studio.exe -Algorithm SHA256
.\RV32I-Studio.exe --self-test
```

如需自行打开浏览器，可添加 `--no-browser`。程序只监听本机回环地址。端口握手、串口参数、应用内存和运行库限制均与原版 Studio 相同。

## 从源码生成 EXE（仅开发人员）

源码 ZIP 解压后，在直接包含 `sw` 的目录运行命令。也可使用完整分支的仓库根目录。请保留整个 `sw` 目录，打包脚本会读取同级的网页、示例、固件和运行库。构建机需 Python 3.10+、Go 1.24+ 及 [xPack Windows x64 原始 ZIP](https://github.com/xpack-dev-tools/riscv-none-elf-gcc-xpack/releases/download/v15.2.0-1/xpack-riscv-none-elf-gcc-15.2.0-1-win32-x64.zip)。将 xPack ZIP 放在当前目录，保留原名，无须解压。macOS 或 Linux 可将下方的 `py -3` 换成 `python3`。

```powershell
py -3 sw/boot/windows/package.py xpack-riscv-none-elf-gcc-15.2.0-1-win32-x64.zip RV32I-Studio.exe
.\RV32I-Studio.exe --self-test
```

新生成的 EXE 默认位于指定的输出路径；本仓库更新内置软件时，以 `sw/boot/windows/RV32I-Studio.exe` 为交付文件。修改网页、示例或应用运行库后，需重新打包才能更新单文件版。只在编辑器里修改 C 程序时可以直接编译运行。

脚本检查工具链 SHA-256，复用原版的编译选项、启动代码、链接脚本、示例和网页。Windows 服务使用 Go 标准库，编译过程中目标二进制只交给模拟器或开发板。首次运行时会同时解出 `licenses` 及 `gcc/distro-info/licenses` 下的工具链许可与来源信息。

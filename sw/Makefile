# sw/Makefile —— 流水线版本的裸机软件（newlib + 桩函数）
#
#   make          构建 build/main.elf / main.bin / main.hex / main.coe
#   make check    检查镜像是否在容量预算内
#   make dis      反汇编（源码混排）
#   make size     段大小
#   make clean
#
# 工具链：必须带 newlib
#   WSL:   sudo apt install gcc-riscv64-unknown-elf
#   xpack: riscv-none-elf-gcc（自带 newlib）
#   brew 的 riscv64-elf-gcc 只有编译器、没有 libc，不能用（见 README）

CROSS   ?= riscv64-unknown-elf-
CC      := $(CROSS)gcc
OBJCOPY := $(CROSS)objcopy
OBJDUMP := $(CROSS)objdump
SIZE    := $(CROSS)size

PYTHON  ?= python3
ROOT    := $(abspath ..)
BUILD   := build

APP     ?= apps/hello.c
FLOAT   ?= 0                # 1 = 打开 %f（链接 -u _printf_float，+软浮点）

ARCH    := -march=rv32i -mabi=ilp32
CFLAGS  := $(ARCH) -Os -g -Wall -Wextra \
           -ffreestanding -fno-builtin -fno-common -fno-stack-protector \
           -ffunction-sections -fdata-sections -msmall-data-limit=0 \
           -I. -MMD -MP
LDFLAGS := $(ARCH) -nostartfiles -T link.ld \
           -Wl,--gc-sections -Wl,--no-warn-rwx-segments \
           -Wl,-Map=$(BUILD)/main.map -Wl,--print-memory-usage

# 注意：不要显式写 -lc。-nostartfiles 仍会链接默认库，
# --specs=nano.specs 会把 -lc 映射成 libc_nano.a；再写 -lc 会去拉完整版 libc。
LDLIBS  := --specs=nano.specs --specs=nosys.specs -lgcc

ifeq ($(FLOAT),1)
LDLIBS  += -u _printf_float
CFLAGS  += -DDEMO_FLOAT=1
endif

OBJS := $(BUILD)/crt0.o $(BUILD)/syscalls.o $(BUILD)/uart.o $(BUILD)/app.o

.PHONY: all preflight check dis size clean

all: preflight $(BUILD)/main.hex $(BUILD)/main.coe

# 先检查工具链是否真的带 newlib，避免报 "cannot read spec file 'nano.specs'" 这种天书
preflight:
	@$(CC) -march=rv32i -mabi=ilp32 -print-file-name=libc.a 2>/dev/null | grep -q '^/' || { \
		echo "错误：$(CC) 找不到 newlib 的 libc.a"; \
		echo "  brew 的 riscv64-elf-gcc 只有编译器、没有 libc。"; \
		echo "  请改用 WSL 的 gcc-riscv64-unknown-elf，或 xpack 的 riscv-none-elf-gcc。"; \
		echo "  详见 sw/README.md 第 2 节。"; \
		exit 1; }

$(BUILD)/%.o: %.c | $(BUILD)
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD)/%.o: %.S | $(BUILD)
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD)/app.o: $(APP) | $(BUILD)
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD)/main.elf: $(OBJS) link.ld | preflight
	$(CC) $(LDFLAGS) -o $@ $(OBJS) $(LDLIBS)
	@$(SIZE) $@

$(BUILD)/main.bin: $(BUILD)/main.elf
	$(OBJCOPY) -O binary $< $@

$(BUILD)/main.hex: $(BUILD)/main.bin $(ROOT)/scripts/bin2hex.py
	$(PYTHON) $(ROOT)/scripts/bin2hex.py $< $@

$(BUILD)/main.coe: $(BUILD)/main.bin $(ROOT)/scripts/bin2hex.py
	$(PYTHON) $(ROOT)/scripts/bin2hex.py $< $@ --coe

check: $(BUILD)/main.elf
	$(PYTHON) $(ROOT)/scripts/sw_size_check.py $(BUILD)/main.elf --max 24576

dis: $(BUILD)/main.elf
	$(OBJDUMP) -d -S $<

size: $(BUILD)/main.elf
	$(SIZE) -A $<

$(BUILD):
	mkdir -p $(BUILD)

clean:
	rm -rf $(BUILD)

-include $(OBJS:.o=.d)

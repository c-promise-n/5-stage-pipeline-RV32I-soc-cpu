# 默认构建上板自检及串口回显。make APP=apps/hello.c 使用 newlib-nano。
CROSS ?= $(firstword $(foreach p,riscv64-unknown-elf- riscv-none-elf- riscv64-elf- riscv32-unknown-elf-,\
           $(if $(shell command -v $(p)gcc),$(p))) riscv64-unknown-elf-)
CC      := $(CROSS)gcc
OBJCOPY := $(CROSS)objcopy
OBJDUMP := $(CROSS)objdump
SIZE    := $(CROSS)size
NM      := $(CROSS)nm
PYTHON  ?= python3
FLOAT   ?= 0
APP     ?= $(if $(filter 1,$(FLOAT)),apps/hello.c,apps/board.c)
NEWLIB  ?= $(if $(filter apps/board.c apps/sort.c,$(APP)),0,1)
# 排序演示单独构建，保留原来的 build/main.hex。
BUILD   := $(if $(filter apps/sort.c,$(APP)),build/sort,build)

ARCH    := -march=rv32i -mabi=ilp32
CFLAGS  := $(ARCH) -Os -g -Wall -Wextra -ffreestanding -fno-builtin \
           -fno-common -fno-stack-protector -ffunction-sections -fdata-sections \
           -msmall-data-limit=0 -I.
LDFLAGS := -T link.ld -Wl,--gc-sections -Wl,--no-warn-rwx-segments \
           -Wl,-Map=$(BUILD)/main.map
SOURCES := crt0.S uart.c $(APP)
LDLIBS  := -lgcc

ifeq ($(NEWLIB),1)
SOURCES += syscalls.c
CFLAGS  += -DUSE_NEWLIB
LDFLAGS += -nostartfiles --specs=nano.specs --specs=nosys.specs
ifeq ($(FLOAT),1)
LDLIBS  += -u _printf_float
CFLAGS  += -DDEMO_FLOAT=1
endif
else
LDFLAGS += -nostdlib
endif

.DELETE_ON_ERROR:
.PHONY: all sort check dis size clean preflight FORCE
all: $(BUILD)/main.hex $(BUILD)/main.coe

sort:
	$(MAKE) check APP=apps/sort.c NEWLIB=0 FLOAT=0
	cp build/sort/main.hex demo/sort.hex

preflight:
	@command -v $(CC) >/dev/null || { echo "找不到 $(CC)，请指定 CROSS=工具链前缀"; exit 1; }
ifeq ($(NEWLIB),1)
	@test -f "$$($(CC) $(ARCH) -print-file-name=libc_nano.a)" || \
	    { echo "$(CC) 缺少 rv32i/ilp32 newlib-nano，请使用 xPack 或 make APP=apps/board.c"; exit 1; }
endif

# 源文件很少，每次直接编译链接，切换应用和工具链时不会复用旧对象。
$(BUILD)/main.elf: FORCE | $(BUILD) preflight
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $(SOURCES) $(LDLIBS)
	$(SIZE) $@

$(BUILD)/main.bin: $(BUILD)/main.elf FORCE
	$(OBJCOPY) -O binary $< $@

# unified_ram 读满 8192 个字，避免镜像末尾为 X。
$(BUILD)/main.hex: $(BUILD)/main.elf ../scripts/bin2hex.py FORCE
	$(OBJCOPY) -O binary --pad-to=0x8000 $< $(BUILD)/ram.bin
	$(PYTHON) ../scripts/bin2hex.py $(BUILD)/ram.bin $@

$(BUILD)/main.coe: $(BUILD)/main.bin ../scripts/bin2hex.py FORCE
	$(PYTHON) ../scripts/bin2hex.py $< $@ --coe

check: all
	@test "$$(wc -l < $(BUILD)/main.hex)" -eq 8192
	@used=$$($(NM) -t d $(BUILD)/main.elf | awk '$$3=="__heap_start" {print $$1+0}'); \
	    echo "RAM（含 .data 副本及对齐）$$used / 24576 字节"; test "$$used" -le 24576

dis: $(BUILD)/main.elf
	$(OBJDUMP) -d -S $<

size: $(BUILD)/main.elf
	$(SIZE) -A $<

$(BUILD):
	mkdir -p $(BUILD)

clean:
	rm -rf $(BUILD)

# 与 work/riscv_soc/riscv_soc.runs/synth_1 的目录深度一致。
.PHONY: sim
sim:
	$(MAKE) check APP=apps/board.c NEWLIB=0 FLOAT=0
	mkdir -p $(BUILD)/sim/run
	iverilog -g2012 -DSYNTHESIS -I../rtl/core -s tb_board -o $(BUILD)/board.vvp \
	    ../rtl/core/*.v ../rtl/soc/*.v ../rtl/top/*.v tests/tb_board.sv
	cd $(BUILD)/sim/run && vvp ../../board.vvp

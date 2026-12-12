VERILATOR ?= verilator
PYTHON    ?= python3
CROSS     ?= riscv64-unknown-elf-

RTL := $(wildcard rtl/core/*.v) \
       $(wildcard rtl/soc/*.v) \
       $(wildcard rtl/top/*.v)

.PHONY: lint test sw sw-check sw-clean clean

lint:
	$(VERILATOR) --lint-only -Wall -Wno-fatal -Irtl/core $(RTL)

test:
	$(PYTHON) scripts/run_regression.py

# ---- 软件层（newlib，需要带 libc 的交叉工具链，见 sw/README.md）----
sw:
	$(MAKE) -C sw CROSS=$(CROSS)

sw-check:
	$(MAKE) -C sw check CROSS=$(CROSS)

sw-clean:
	$(MAKE) -C sw clean

clean:
	rm -rf obj_dir
	rm -rf sim/build
	$(MAKE) -C sw clean

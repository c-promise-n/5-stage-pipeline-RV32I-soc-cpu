#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../../.."
mkdir -p sw/build/boot work/bitstream
python3 sw/boot/tests/vectors.py "$@" >sw/build/boot/vectors.txt
defines=(-DSYNTHESIS)
if [[ -f rtl/soc/seg_led.v ]]; then
  defines+=(-DTEST_SEG_LED)
fi
verilator --binary -j 4 --timing -Wno-fatal "${defines[@]}" -Irtl/core \
  --top-module tb_boot --Mdir sw/build/boot/test \
  rtl/core/*.v rtl/soc/*.v rtl/top/*.v sw/boot/tests/tb_boot.sv
# Match scripts/build.tcl. Use soc_top's synthesis default without overriding it.
cd work/bitstream
../../sw/build/boot/test/Vtb_boot

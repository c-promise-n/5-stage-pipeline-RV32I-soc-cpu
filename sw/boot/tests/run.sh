#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../../.."
mkdir -p sw/build/boot/run
python3 sw/boot/tests/vectors.py "$@" >sw/build/boot/run/vectors.txt
verilator --binary -j 4 --timing -Wno-fatal -DSYNTHESIS -Irtl/core \
  --top-module tb_boot --Mdir sw/build/boot/test \
  rtl/core/*.v rtl/soc/*.v rtl/top/*.v sw/boot/tests/tb_boot.sv
cd sw/build/boot/run
../test/Vtb_boot

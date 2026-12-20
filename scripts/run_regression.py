#!/usr/bin/env python3
"""跑 tb/ 下所有 tb_*.v。

判定一条 TB 通过的条件（三条同时满足）：
  1. 编译返回码为 0；
  2. 运行返回码为 0；
  3. 输出里出现 "PASS"，且不出现 "FAIL"。

第 3 条是关键：TB 用 `$display("FAIL: ...")` 报错、然后 `$finish`，
而 `$finish` 的退出码永远是 0。只看返回码的话，所有失败的 TB 都会显示成通过。
"""

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BUILD = ROOT / "sim" / "build"
BUILD.mkdir(parents=True, exist_ok=True)

# 参与仿真的 RTL 目录
RTL_FILES = (
    sorted((ROOT / "rtl" / "core").glob("*.v"))
    + sorted((ROOT / "rtl" / "soc").glob("*.v"))
    + sorted((ROOT / "rtl" / "top").glob("*.v"))
)

# 自动发现 tb 下所有 tb_*.v，支持子目录
TB_FILES = sorted((ROOT / "tb").rglob("tb_*.v"))

# include 搜索路径
INCLUDE_DIRS = [
    p for p in [
        ROOT / "rtl" / "core",
        ROOT / "rtl" / "soc",
        ROOT / "tb",
        ROOT / "rtl" / "top",
    ]
    if p.exists()
]

# 特例：某个 testbench 需要额外文件或 plusarg
SPECIAL = {
    # "tb_top": {
    #     "files": ["rtl/top/basys3_top.v"],
    #     "args": ["+UART_BAUD=115200"],
    # },
}

PASS_KEY = "PASS"
FAIL_KEY = "FAIL"


def include_args():
    args = []
    for d in INCLUDE_DIRS:
        args += ["-I", str(d)]
    return args


def run(cmd, timeout=300):
    print("+", " ".join(str(c) for c in cmd), flush=True)
    return subprocess.run(
        cmd,
        cwd=ROOT,
        text=True,
        timeout=timeout,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )


def tail(text, n=3):
    lines = [ln for ln in (text or "").splitlines() if ln.strip()]
    return "\n".join(lines[-n:])


def judge(out):
    """返回失败原因；None 表示通过。"""
    if out is None:
        return "no output"
    if FAIL_KEY in out:
        return "output contains FAIL"
    if PASS_KEY not in out:
        return "output has no PASS line"
    return None


def sources_for(tb: Path):
    extra = SPECIAL.get(tb.stem, {}).get("files", [])
    return RTL_FILES + [tb] + [ROOT / f for f in extra]


def run_args_for(tb: Path):
    return SPECIAL.get(tb.stem, {}).get("args", [])


def main():
    if not TB_FILES:
        print("No tb/**/tb_*.v found")
        return 1

    failed = []   # [(name, reason)]
    passed = []

    for tb in TB_FILES:
        name = tb.stem
        vvp = BUILD / f"{name}.vvp"

        compile_cmd = [
            "iverilog",
            "-g2012",
            *include_args(),
            "-s", name,
            "-o", str(vvp),
        ]
        compile_cmd += [str(p) for p in sources_for(tb)]

        try:
            result = run(compile_cmd)
        except subprocess.TimeoutExpired:
            failed.append((name, "compile timeout"))
            continue

        if result.returncode != 0:
            print(tail(result.stdout, 6), flush=True)
            failed.append((name, f"compile failed (rc={result.returncode})"))
            continue

        run_cmd = ["vvp", str(vvp)] + run_args_for(tb)

        try:
            result = run(run_cmd)
        except subprocess.TimeoutExpired:
            failed.append((name, "run timeout"))
            continue

        out = result.stdout or ""
        print(tail(out), flush=True)

        reason = judge(out)
        if reason is None and result.returncode != 0:
            reason = f"run failed (rc={result.returncode})"

        if reason is None:
            passed.append(name)
        else:
            failed.append((name, reason))

    print()
    for name, reason in failed:
        print(f"FAIL {name}: {reason}")

    total = len(TB_FILES)
    print(f"{len(passed)}/{total} passed")

    if failed:
        return 1

    print(f"ALL {total} TESTS PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main())

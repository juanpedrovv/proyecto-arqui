#!/usr/bin/env python3
"""run_all.py - Ensambla, compila y simula todo el proyecto (E1 + E2) en Linux.

Hace, en orden:
  1. Ensambla los programas a .mem (E1 en rv32i, E2 RVC en rv32ic + sus twins rv32i).
  2. Corre el test unitario del decompressor (test/decomp_tb.v).
  3. Simula los 4 programas de E1 (CON y SIN hazard unit) -> sim_out/.
  4. Simula los 2 programas de E2 (RVC) -> sim_out/.
  5. Imprime la comparativa de tamano RVC vs RV32I.

Requisitos: iverilog, vvp, riscv64-unknown-elf-{as,ld,objcopy}.
Uso:  python3 tools/run_all.py
"""
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
sys.path.insert(0, os.path.join(ROOT, "tools"))
import asm  # noqa: E402

SRCS = sorted(["src/" + f for f in os.listdir("src") if f.endswith(".v")])

# (nombre .s, march)  ->  .mem
E1 = ["01_isa_sin_deps", "02_forwarding", "03_stalling", "04_flushing"]
E2_RVC = ["10_rvc_aritmetica", "11_rvc_memoria_saltos"]
E2_RV32I = ["10_rv32i_aritmetica", "11_rv32i_memoria_saltos"]


def build_mem(name, march):
    data = asm.assemble("mem/%s.s" % name, march)
    with open("mem/%s.mem" % name, "w") as f:
        f.write("\n".join(asm.to_halfword_mem(data)) + "\n")
    return len(data)


def run_tb(tb, files, define=None):
    out = "build/%s.out" % tb
    os.makedirs("build", exist_ok=True)
    cmd = ["iverilog", "-g2012"]
    if define:
        cmd += ["-D" + define]
    cmd += ["-o", out, "-s", tb] + files
    subprocess.run(cmd, check=True, stderr=subprocess.DEVNULL)
    res = subprocess.run(["vvp", out], capture_output=True, text=True)
    skip = ("$readmemh", "VCD info", "VCD warning")
    lines = [l for l in res.stdout.splitlines() if not any(s in l for s in skip)]
    return "\n".join(lines)


def main():
    os.makedirs("sim_out", exist_ok=True)
    os.makedirs("waves", exist_ok=True)

    print("== 1) Ensamblando programas ==")
    sizes = {}
    for p in E1:
        build_mem(p, "rv32i")
    for p in E2_RVC:
        sizes[p] = build_mem(p, "rv32ic")
    for p in E2_RV32I:
        sizes[p] = build_mem(p, "rv32i")

    print("== 2) Test unitario del decompressor ==")
    subprocess.run([sys.executable, "tools/gen_decomp_test.py"], check=True)
    txt = run_tb("decomp_tb", ["test/decomp_tb.v", "src/decompressor.v"])
    print("   " + [l for l in txt.splitlines() if "RESULTADO" in l][0].strip())

    print("== 3) E1: 4 programas CON y SIN hazard unit ==")
    e1_tbs = ["tb_prog1", "tb_prog2", "tb_prog3", "tb_prog4"]
    for i, tb in enumerate(e1_tbs, 1):
        con = run_tb(tb, ["test/riscvtb.v"] + SRCS)
        sin = run_tb(tb, ["test/riscvtb.v"] + SRCS, define="NO_HAZARD")
        open("sim_out/prog%d_CON_hazard.txt" % i, "w").write(con + "\n")
        open("sim_out/prog%d_SIN_hazard.txt" % i, "w").write(sin + "\n")
        rc = [l for l in con.splitlines() if "RESULTADO" in l][0].strip()
        print("   prog%d: %s" % (i, rc))

    print("== 4) E2: programas RVC ==")
    e2_tbs = [("tb_prog10", "10_rvc_aritmetica"), ("tb_prog11", "11_rvc_memoria_saltos")]
    for tb, name in e2_tbs:
        out = run_tb(tb, ["test/riscvtb.v", "test/tb_rvc.v"] + SRCS)
        open("sim_out/%s.txt" % name, "w").write(out + "\n")
        rc = [l for l in out.splitlines() if "RESULTADO" in l][0].strip()
        print("   %s: %s" % (name, rc))

    print("== 5) Comparativa de tamano RVC vs RV32I ==")
    print("   %-26s %8s %8s %8s" % ("programa", "RVC", "RV32I", "ahorro"))
    for rvc, rv32 in zip(E2_RVC, E2_RV32I):
        a, b = sizes[rvc], sizes[rv32]
        print("   %-26s %6dB %6dB %6.1f%%" %
              (rvc.split("_", 1)[1], a, b, 100.0 * (b - a) / b))


if __name__ == "__main__":
    main()

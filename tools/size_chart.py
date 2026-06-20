#!/usr/bin/env python3
"""size_chart.py - Grafica la comparativa de tamano RVC vs RV32I.

Ensambla cada programa en sus dos versiones y dibuja un grafico de barras con
los bytes de cada una y el % de ahorro. Salida: informe/img/size_chart.png
"""
import os
import sys
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import asm  # noqa: E402

PROGS = [
    ("aritmetica\n(prog 10)", "mem/10_rvc_aritmetica.s", "mem/10_rv32i_aritmetica.s"),
    ("memoria/saltos\n(prog 11)", "mem/11_rvc_memoria_saltos.s", "mem/11_rv32i_memoria_saltos.s"),
]


def size(src, march):
    return len(asm.assemble(os.path.join(ROOT, src), march))


def main():
    labels, rvc, rv32 = [], [], []
    for name, s_rvc, s_rv32 in PROGS:
        labels.append(name)
        rvc.append(size(s_rvc, "rv32ic"))
        rv32.append(size(s_rv32, "rv32i"))

    x = range(len(labels))
    w = 0.35
    fig, ax = plt.subplots(figsize=(6.2, 4))
    b1 = ax.bar([i - w / 2 for i in x], rv32, w, label="RV32I (32 bits)", color="#9aa7b1")
    b2 = ax.bar([i + w / 2 for i in x], rvc, w, label="RVC (16+32 bits)", color="#1f6feb")
    ax.set_ylabel("tamano del programa (bytes)")
    ax.set_title("Tamano de codigo: RV32I vs RVC")
    ax.set_xticks(list(x))
    ax.set_xticklabels(labels)
    ax.legend()
    for bars in (b1, b2):
        for r in bars:
            ax.text(r.get_x() + r.get_width() / 2, r.get_height() + 1,
                    "%dB" % int(r.get_height()), ha="center", fontsize=9)
    for i in x:
        ahorro = 100.0 * (rv32[i] - rvc[i]) / rv32[i]
        ax.text(i, max(rv32[i], rvc[i]) + 9, "-%.0f%%" % ahorro, ha="center",
                fontsize=10, color="#cf222e", fontweight="bold")
    ax.set_ylim(0, max(rv32) + 28)
    plt.tight_layout()
    out = os.path.join(ROOT, "informe/img/size_chart.png")
    plt.savefig(out, dpi=140)
    print("escrito", out)


if __name__ == "__main__":
    main()

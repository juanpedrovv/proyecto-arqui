#!/usr/bin/env python3
"""wave.py - Renderiza un waveform (diagrama de tiempos) desde un VCD.

Parsea el VCD de la simulacion y dibuja, por ciclo de reloj, las senales clave
del fetch con extension 'C': PCF, la instruccion cruda leida de imem (InstrF),
el bit CompressedF y la instruccion ya expandida que entra al pipeline (InstrD).
Asi se ve, sobre datos reales de simulacion, como una instruccion de 16 bits se
expande a 32 y como el PC avanza 2 o 4.

Uso: python3 tools/wave.py <vcd> <salida.png> <ciclo_ini> <ciclo_fin> [titulo]
"""
import sys
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Polygon


def parse_vcd(path):
    """Devuelve (samples, ) donde samples = lista de dicts por posedge de clk."""
    syms = {}          # (scope_tuple, name) -> symbol
    width = {}         # symbol -> width
    scope = []
    # --- header ---
    f = open(path)
    for line in f:
        t = line.split()
        if not t:
            continue
        if t[0] == "$scope":
            scope.append(t[2])
        elif t[0] == "$upscope":
            if scope:
                scope.pop()
        elif t[0] == "$var":
            w = int(t[2]); sym = t[3]; name = t[4]
            syms[(tuple(scope), name)] = sym
            width[sym] = w
        elif t[0] == "$enddefinitions":
            break

    def find(name, scope_has):
        for (sc, nm), sym in syms.items():
            if nm == name and scope_has in sc:
                return sym
        return None

    want = {
        "clk": find("clk", "rvpipe"),
        "PCF": find("PCF", "dp"),
        "InstrF": find("InstrF", "dp"),
        "Compressed": find("CompressedF", "dp"),
        "InstrD": find("InstrD", "dp"),
    }
    sym2key = {v: k for k, v in want.items() if v}
    cur = {k: "x" for k in want}
    samples = []
    prev_clk = "0"
    for line in f:
        line = line.strip()
        if not line:
            continue
        if line[0] == "#":
            continue
        if line[0] == "b":
            val, sym = line[1:].split()
            if sym in sym2key:
                # VCD recorta ceros a la izquierda: rellenar al ancho declarado
                pad = "x" if val[0] in "xz" else "0"
                cur[sym2key[sym]] = val.rjust(width[sym], pad)
        else:
            val, sym = line[0], line[1:]
            if sym in sym2key:
                cur[sym2key[sym]] = val
            if sym == want["clk"]:
                if prev_clk == "0" and val == "1":   # posedge
                    samples.append(dict(cur))
                prev_clk = val
    f.close()
    return samples


def b2h(bits, nibbles):
    if not bits or "x" in bits or "z" in bits:
        return "x"
    return ("%0*x" % (nibbles, int(bits, 2)))


# mnemonico corto para anotar InstrD (por opcode/funct3)
def mnem(bits):
    if not bits or "x" in bits:
        return ""
    v = int(bits, 2)
    op = v & 0x7f
    f3 = (v >> 12) & 7
    f7 = (v >> 25) & 0x7f
    table = {0x33: {0: "sub" if f7 == 0x20 else "add", 4: "xor", 6: "or", 7: "and"},
             0x13: {0: "addi", 1: "slli", 5: "srai" if f7 == 0x20 else "srli",
                    7: "andi"},
             0x03: {2: "lw"}, 0x23: {2: "sw"}, 0x37: {0: "lui"},
             0x6f: {0: "jal"}, 0x67: {0: "jalr"},
             0x63: {0: "beq", 1: "bne"}}
    if op == 0x37:
        return "lui"
    if op in (0x6f,):
        return "jal"
    return table.get(op, {}).get(f3, "")


def draw(samples, out, c0, c1, title):
    rows = ["clk", "PCF", "InstrF (imem)", "Compressed", "InstrD (expandida)"]
    sel = samples[c0:c1 + 1]
    n = len(sel)
    fig, ax = plt.subplots(figsize=(max(8, n * 0.95), 3.6))
    yrow = {r: (len(rows) - 1 - i) * 1.4 for i, r in enumerate(rows)}
    h = 0.5

    for i, s in enumerate(sel):
        x = i
        # clk: ciclo completo (sube en x, baja en x+0.5)
        cy = yrow["clk"]
        ax.add_line(plt.Line2D([x, x, x + 0.5, x + 0.5, x + 1],
                               [cy, cy + h, cy + h, cy, cy], color="black", lw=1.2))
        # buses (PCF, InstrF, InstrD)
        for name, nib in (("PCF", 8), ("InstrF (imem)", 8), ("InstrD (expandida)", 8)):
            key = name.split()[0]
            y = yrow[name]
            comp = s.get("Compressed") == "1"
            if key == "InstrF" and comp:
                txt = b2h(s["InstrF"][16:], 4)  # solo los 16 bits bajos
            else:
                txt = b2h(s[key], nib)
            draw_bus(ax, x, y, h, txt)
            if key == "InstrD":
                m = mnem(s["InstrD"])
                if m:
                    ax.text(x + 0.5, y - 0.28, m, ha="center", va="top",
                            fontsize=7, color="#1f6feb")
        # Compressed: 1-bit
        y = yrow["Compressed"]
        v = 1 if s.get("Compressed") == "1" else 0
        ax.add_line(plt.Line2D([x, x + 1], [y + v * h, y + v * h],
                               color="#cf222e" if v else "#888", lw=1.4))
        if i > 0:
            pv = 1 if sel[i - 1].get("Compressed") == "1" else 0
            if pv != v:
                ax.add_line(plt.Line2D([x, x], [y, y + h], color="#888", lw=1.0))

    for r in rows:
        ax.text(-0.15, yrow[r] + h / 2, r, ha="right", va="center", fontsize=9)
    for i, s in enumerate(sel):
        ax.text(i + 0.5, yrow["clk"] + h + 0.12, str(c0 + i + 1),
                ha="center", va="bottom", fontsize=7, color="#555")
    ax.set_xlim(-1.6, n + 0.1)
    ax.set_ylim(-0.6, len(rows) * 1.4)
    ax.axis("off")
    ax.set_title(title, fontsize=11)
    plt.tight_layout()
    plt.savefig(out, dpi=140)
    print("escrito", out)


def draw_bus(ax, x, y, h, txt):
    color = "#0b7285"
    pts = [(x + 0.06, y + h / 2), (x + 0.16, y + h), (x + 0.94, y + h),
           (x + 1.0, y + h / 2), (x + 0.94, y), (x + 0.16, y)]
    ax.add_patch(Polygon(pts, closed=True, fill=False, edgecolor=color, lw=1.1))
    ax.text(x + 0.55, y + h / 2, txt, ha="center", va="center", fontsize=7,
            family="monospace")


if __name__ == "__main__":
    vcd, out = sys.argv[1], sys.argv[2]
    c0, c1 = int(sys.argv[3]), int(sys.argv[4])
    title = sys.argv[5] if len(sys.argv) > 5 else ""
    s = parse_vcd(vcd)
    draw(s, out, c0, c1, title)

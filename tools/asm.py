#!/usr/bin/env python3
"""asm.py - Ensambla un .s de RISC-V a un .mem de halfwords para imem.v.

Usa el ensamblador GNU oficial (riscv64-unknown-elf-as), asi los encodings (y en
particular los de la extension 'C') son los correctos por construccion. La
memoria de instrucciones (imem.v) esta organizada en halfwords de 16 bits, asi
que el .mem lleva un halfword por linea, en orden de memoria (little-endian).

Uso:  python3 tools/asm.py entrada.s salida.mem [--march rv32ic]
"""
import subprocess
import sys
import os
import tempfile

AS = "riscv64-unknown-elf-as"
LD = "riscv64-unknown-elf-ld"
OBJCOPY = "riscv64-unknown-elf-objcopy"


def assemble(src_path, march="rv32ic"):
    """Devuelve los bytes de .text con el programa enlazado en la direccion 0.

    El paso de link resuelve las direcciones (%hi/%lo de etiquetas, etc.) y deja
    el .text listo para correr desde PC=0. --no-relax evita que el linker toque
    las instrucciones que elegimos a mano (no comprime de mas)."""
    with tempfile.TemporaryDirectory() as d:
        obj = os.path.join(d, "a.o")
        elf = os.path.join(d, "a.elf")
        binr = os.path.join(d, "a.bin")
        subprocess.run([AS, "-march=" + march, "-o", obj, src_path], check=True)
        subprocess.run([LD, "-m", "elf32lriscv", "-Ttext=0", "--no-relax",
                        "-o", elf, obj], check=True, stderr=subprocess.DEVNULL)
        subprocess.run([OBJCOPY, "-O", "binary", "-j", ".text", elf, binr], check=True)
        with open(binr, "rb") as f:
            return f.read()


def to_halfword_mem(data):
    """Bytes -> lineas de halfword (4 hex), little-endian."""
    if len(data) % 2 != 0:
        data = data + b"\x00"  # padding por si acaso
    lines = []
    for i in range(0, len(data), 2):
        hw = data[i] | (data[i + 1] << 8)
        lines.append("%04x" % hw)
    return lines


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(1)
    src, out = sys.argv[1], sys.argv[2]
    march = "rv32ic"
    if "--march" in sys.argv:
        march = sys.argv[sys.argv.index("--march") + 1]
    data = assemble(src, march)
    lines = to_halfword_mem(data)
    with open(out, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("%s -> %s  (%d bytes, %d halfwords)" % (src, out, len(data), len(lines)))


if __name__ == "__main__":
    main()

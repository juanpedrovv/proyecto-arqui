#!/usr/bin/env python3
"""gen_rv32i_twin.py - Genera la version RV32I (todo 32 bits) de un programa RVC.

Toma el .s con instrucciones comprimidas y reescribe cada c.* a su equivalente de
32 bits (el mapeo del Cuadro 1) y quita las directivas .option. Sirve para la
comparativa de tamano: mismo programa, una version con RVC y otra sin.

Uso:  python3 tools/gen_rv32i_twin.py entrada_rvc.s salida_rv32i.s
"""
import re
import sys

# c.<mnemo> args  ->  equivalente de 32 bits.  rd/rs1/rs2 son los operandos.
def expand(mnemo, args):
    a = [x.strip() for x in args.split(",")] if args.strip() else []
    if mnemo == "c.addi":  return "addi   %s, %s, %s" % (a[0], a[0], a[1])
    if mnemo == "c.add":   return "add    %s, %s, %s" % (a[0], a[0], a[1])
    if mnemo == "c.sub":   return "sub    %s, %s, %s" % (a[0], a[0], a[1])
    if mnemo == "c.and":   return "and    %s, %s, %s" % (a[0], a[0], a[1])
    if mnemo == "c.or":    return "or     %s, %s, %s" % (a[0], a[0], a[1])
    if mnemo == "c.xor":   return "xor    %s, %s, %s" % (a[0], a[0], a[1])
    if mnemo == "c.slli":  return "slli   %s, %s, %s" % (a[0], a[0], a[1])
    if mnemo == "c.srli":  return "srli   %s, %s, %s" % (a[0], a[0], a[1])
    if mnemo == "c.srai":  return "srai   %s, %s, %s" % (a[0], a[0], a[1])
    if mnemo == "c.andi":  return "andi   %s, %s, %s" % (a[0], a[0], a[1])
    if mnemo == "c.lui":   return "lui    %s, %s" % (a[0], a[1])
    if mnemo == "c.lw":    return "lw     %s, %s" % (a[0], a[1])
    if mnemo == "c.sw":    return "sw     %s, %s" % (a[0], a[1])
    if mnemo == "c.lwsp":  return "lw     %s, %s" % (a[0], a[1])
    if mnemo == "c.swsp":  return "sw     %s, %s" % (a[0], a[1])
    if mnemo == "c.beqz":  return "beq    %s, x0, %s" % (a[0], a[1])
    if mnemo == "c.bnez":  return "bne    %s, x0, %s" % (a[0], a[1])
    if mnemo == "c.j":     return "jal    x0, %s" % (a[0])
    if mnemo == "c.jal":   return "jal    x1, %s" % (a[0])
    if mnemo == "c.jr":    return "jalr   x0, %s, 0" % (a[0])
    if mnemo == "c.jalr":  return "jalr   x1, %s, 0" % (a[0])
    raise ValueError("instruccion comprimida no reconocida: " + mnemo)


def convert(line):
    # separa comentario
    code, sep, comment = line.partition("#")
    raw = code.rstrip()
    # quita directivas .option (la version RV32I no las necesita)
    if raw.strip() in (".option rvc", ".option norvc"):
        return None
    # separa una etiqueta inicial (token terminado en :)
    m = re.match(r"^(\s*[A-Za-z_.$][\w.$]*:\s*)(.*)$", raw)
    label, rest = (m.group(1), m.group(2)) if m else ("", raw.strip())
    rest = rest.strip()
    if rest.startswith("c."):
        parts = rest.split(None, 1)
        mnemo = parts[0]
        args = parts[1] if len(parts) > 1 else ""
        rest = expand(mnemo, args)
    out = (label + rest).rstrip() if (label or rest) else ""
    if sep:
        # quita la marca de tamano "16 "/"32 " del comentario: aca todo es 32 bits
        ctext = re.sub(r"^\s*(16|32)\s+", "", comment.strip())
        out = (out + "  # " + ctext) if out.strip() else ("# " + ctext)
    return out


def main():
    src, dst = sys.argv[1], sys.argv[2]
    with open(src) as f:
        lines = f.readlines()
    out = []
    out.append("# Version RV32I (todo 32 bits) generada de %s" % src.split("/")[-1])
    out.append("# por tools/gen_rv32i_twin.py. Misma logica, sin instrucciones comprimidas.")
    for ln in lines:
        if ln.lstrip().startswith("#") and ("- Instrucciones comprimidas" in ln or
                                            "- Loads/stores" in ln):
            continue  # encabezado propio del RVC
        c = convert(ln.rstrip("\n"))
        if c is not None:
            out.append(c)
    with open(dst, "w") as f:
        f.write("\n".join(out) + "\n")
    print("%s -> %s" % (src, dst))


if __name__ == "__main__":
    main()

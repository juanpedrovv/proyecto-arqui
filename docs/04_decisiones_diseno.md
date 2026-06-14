# 04 — Decisiones de diseño (qué cambiamos respecto al libro y por qué)

> El procesador pipelined del libro (Fig. 7.61) soporta: R-type (add, sub, and, or, slt), `lw`,
> `sw`, `beq`, I-type ALU (addi, andi, ori, slti) y `jal`. El Cuadro 1 pide **más**
> instrucciones. Aquí se listan, de forma mínima y justificada, los cambios necesarios. La
> filosofía es: **mínimo cambio, máxima fidelidad al libro, todo defendible.**

## Punto de partida

Tomamos los building blocks del libro (HDL Examples 7.1–7.15 + register file del Ej. 5.8 + ALU
de los Ej. 5.11–5.14) y construimos el pipeline de 5 etapas según las Figuras 7.49–7.61. Sobre
esa base aplicamos los siguientes cambios.

---

## Cambio 1 — ALU ampliada de 3 a 4 bits de control

**Por qué:** el Cuadro 1 incluye `xor/xori`, los desplazamientos `sll/slli`, `srl/srli`,
`sra/srai` y `lui`. El `ALUControl` de 3 bits del libro (5 operaciones) no alcanza. Se necesitan
**10 operaciones** → 4 bits.

**Qué se hace:** se mantiene la estructura elegante del libro (un solo sumador para add/sub/slt
con `condinvb`/`sum`/overflow `v`) y se añaden, como casos legibles del `case`: `xor`, `sll`,
`srl`, `sra` y `lui` (pasa B). Codificación en `03 §3`.

**Defensa:** es la extensión natural de la ALU del libro; no se inventa una arquitectura nueva,
solo se añaden operaciones que faltaban.

## Cambio 2 — Inmediato U-type (lui): `ImmSrc` de 2 a 3 bits

**Por qué:** `lui` usa formato U-type, que no está entre los 4 tipos (I/S/B/J) del `extend` del
libro. Hace falta un quinto tipo → `ImmSrc` pasa de 2 a 3 bits.

**Qué se hace:** se añade el caso U al `extend`: `immext = {instr[31:12], 12'b0}`. `lui`
entonces se ejecuta como "ALU pasa B" (B = ImmExt), y el resultado fluye por `ALUResult` →
Writeback como cualquier instrucción ALU. **No** se añaden registros de pipeline nuevos para
lui (reutiliza el camino de `ALUResult`).

**Alternativa descartada:** llevar `ImmExt` hasta Writeback con un `ResultSrc=11`. Se descartó
porque obligaría a pipelinear `ImmExt` por las etapas M y W (más registros), mientras que
pasarlo por la ALU reutiliza el datapath existente.

## Cambio 3 — Branches `bne`, `blt`, `bge`

**Por qué:** el libro solo resuelve `beq` (`PCSrc = Branch & Zero | Jump`). El Cuadro 1 pide
también `bne`, `blt`, `bge`.

**Qué se hace:**
- Se pipelinea `funct3` hasta Execute (`funct3E`, 3 bits).
- El ALU Decoder elige `SUB` para beq/bne y `SLT` para blt/bge.
- Una pequeña lógica `case(funct3E)` decide `taken` a partir de `Zero` (ver `03 §6`).
- `PCSrcE = (BranchE & taken) | JumpE`.

**Defensa:** mínimo hardware. No se exponen flags nuevos de la ALU; todo se reduce a `Zero` /
`~Zero` gracias a reutilizar la operación `slt` para la comparación con signo.

## Cambio 4 — `jalr`

**Por qué:** el libro tiene `jal` (destino = PC+imm). `jalr` salta a `rs1+imm`.

**Qué se hace:** la ALU calcula `rs1+imm` (es un add normal, `ALUOp=00`). Se añade un bit de
control `Jalr` y un mux de destino de salto:
`PCJumpTargetE = Jalr ? {ALUResultE[31:1],1'b0} : PCTargetE`. El `&~1` (bit 0 a cero) es lo que
exige el ISA. `rd` recibe `PC+4` (`ResultSrc=10`), igual que `jal`.

**Defensa:** un solo bit de control y un mux 2:1; reaprovecha la ALU y el camino de `jal`.

## Cambio 5 — `lui` en el Main Decoder

Fila nueva en el Main Decoder (`op=0110111`): `RegWrite=1`, `ImmSrc=U`, `ALUSrc=1`,
`ALUOp=11` (la ALU pasa B), `ResultSrc=00`.

---

## Lo que **no** cambia (para no sobre-complicar)

- La estructura de 5 etapas y los registros de pipeline son los del libro.
- El hazard unit es **idéntico** al del libro (forwarding/stall/flush, ecuaciones de `02 §6`).
  Las instrucciones nuevas no introducen hazards nuevos: siguen el patrón "produce en Execute"
  (forwardeable) o "es load" (stall). Por eso el hazard unit no necesita cambios.
- El register file (escritura en negedge), el `extend`, los muxes y los flip-flops son los del
  libro.

## Estructura de módulos (fiel a la Figura 7.61)

```
top
├── riscv (procesador pipelined)
│   ├── controller   (maindec + aludec + registros de pipeline de control + lógica de branch)
│   ├── datapath     (5 etapas, registros de pipeline, muxes de forwarding)
│   └── hazard       (forwarding + stall + flush)
├── imem
└── dmem
```

Building blocks reutilizados: `alu`, `regfile`, `extend`, `adder`, `mux2`, `mux3`, `flopr`,
`flopenr`, y dos variantes con clear para los hazards: `floprc` (reset+clear) y `flopenrc`
(reset+enable+clear).

## Resumen de señales nuevas/ampliadas vs. el libro

| Señal | Libro | Este proyecto | Motivo |
|-------|-------|---------------|--------|
| `ALUControl` | 3 bits | **4 bits** | xor, shifts, lui |
| `ImmSrc` | 2 bits | **3 bits** | U-type (lui) |
| `ALUOp` | 2 bits | 2 bits (se usa el valor `11` para lui) | lui |
| `funct3E` | no se pipelinea | **se pipelinea** | bne/blt/bge |
| `Jalr` | no existe | **nuevo (1 bit)** | jalr |
| Hazard unit | — | **sin cambios** | no hay hazards nuevos |

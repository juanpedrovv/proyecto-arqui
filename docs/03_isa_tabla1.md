# 03 — Análisis de la ISA (Cuadro 1) y señales de control

> Aquí se analiza cada instrucción del Cuadro 1, su codificación y cómo se mapea a las señales
> de control. Es la base de la sección "Implementación de instrucciones" del informe.

## 1. Formatos de instrucción RISC-V (RV32I)

```
R-type:  funct7[31:25] rs2[24:20] rs1[19:15] funct3[14:12] rd[11:7] op[6:0]
I-type:  imm[31:20]               rs1[19:15] funct3[14:12] rd[11:7] op[6:0]
S-type:  imm[31:25]   rs2[24:20]  rs1[19:15] funct3[14:12] imm[11:7] op[6:0]
B-type:  imm[12|10:5] rs2[24:20]  rs1[19:15] funct3[14:12] imm[4:1|11] op[6:0]
U-type:  imm[31:12]                                        rd[11:7] op[6:0]
J-type:  imm[20|10:1|11|19:12]                             rd[11:7] op[6:0]
```

## 2. Codificación de cada instrucción del Cuadro 1

| Instr | Tipo | opcode | funct3 | funct7 (bit30) | Notas |
|-------|------|-----------|--------|----------------|-------|
| `lw`   | I | `0000011` | `010` | — | rd = M[rs1+imm] |
| `addi` | I | `0010011` | `000` | — | |
| `slli` | I | `0010011` | `001` | `0` | shamt = imm[4:0] |
| `xori` | I | `0010011` | `100` | — | |
| `srli` | I | `0010011` | `101` | `0` | shamt = imm[4:0] |
| `srai` | I | `0010011` | `101` | `1` | distingue de srli por bit30 |
| `ori`  | I | `0010011` | `110` | — | |
| `andi` | I | `0010011` | `111` | — | |
| `sw`   | S | `0100011` | `010` | — | M[rs1+imm] = rs2 |
| `add`  | R | `0110011` | `000` | `0` | |
| `sub`  | R | `0110011` | `000` | `1` | distingue de add por bit30 |
| `sll`  | R | `0110011` | `001` | `0` | |
| `xor`  | R | `0110011` | `100` | `0` | |
| `srl`  | R | `0110011` | `101` | `0` | |
| `sra`  | R | `0110011` | `101` | `1` | distingue de srl por bit30 |
| `or`   | R | `0110011` | `110` | `0` | |
| `and`  | R | `0110011` | `111` | `0` | |
| `lui`  | U | `0110111` | — | — | rd = {imm[31:12], 12'b0} |
| `beq`  | B | `1100011` | `000` | — | toma si rs1==rs2 |
| `bne`  | B | `1100011` | `001` | — | toma si rs1!=rs2 |
| `blt`  | B | `1100011` | `100` | — | toma si rs1<rs2 (con signo) |
| `bge`  | B | `1100011` | `101` | — | toma si rs1>=rs2 (con signo) |
| `jalr` | I | `1100111` | `000` | — | rd=PC+4; PC=(rs1+imm)&~1 |
| `jal`  | J | `1101111` | — | — | rd=PC+4; PC=PC+imm |

## 3. Codificaciones internas (las que definimos en el diseño)

### `ImmSrc[2:0]` — tipo de inmediato a extender
| Valor | Tipo | Usado por |
|-------|------|-----------|
| `000` | I | lw, I-ALU, jalr |
| `001` | S | sw |
| `010` | B | branches |
| `011` | J | jal |
| `100` | U | lui |

> El libro usa `ImmSrc` de 2 bits (4 tipos). Como añadimos `lui` (U-type), **se amplía a 3 bits**.

### `ResultSrc[1:0]` — qué se escribe al register file
| Valor | Fuente |
|-------|--------|
| `00` | `ALUResult` (R-type, I-ALU, **lui**) |
| `01` | `ReadData` (lw) |
| `10` | `PCPlus4` (jal, jalr → dirección de retorno) |

### `ALUOp[1:0]` — selector grueso para el ALU Decoder
| Valor | Significado |
|-------|-------------|
| `00` | suma (lw, sw, jalr → calcular dirección/destino) |
| `01` | branch (beq/bne→resta, blt/bge→slt) |
| `10` | R/I-type (mirar `funct3`) |
| `11` | lui (pasar B) |

### `ALUControl[3:0]` — operación de la ALU
| Valor | Operación | Instrucciones |
|-------|-----------|---------------|
| `0000` | add | add, addi, lw, sw, jalr |
| `0001` | sub | sub, beq, bne |
| `0010` | and | and, andi |
| `0011` | or  | or, ori |
| `0100` | xor | xor, xori |
| `0101` | slt (con signo) | blt, bge (comparación interna) |
| `0110` | sll | sll, slli |
| `0111` | srl | srl, srli |
| `1000` | sra | sra, srai |
| `1001` | lui (pasa B) | lui |

> El libro usa `ALUControl` de 3 bits (5 operaciones). Necesitamos 10 operaciones → **se amplía
> a 4 bits**.

## 4. Tabla del Main Decoder (qué produce a partir de `op`)

| Instr | op | RegWrite | ImmSrc | ALUSrc | MemWrite | ResultSrc | Branch | ALUOp | Jump | Jalr |
|-------|------|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| lw     | `0000011` | 1 | 000 | 1 | 0 | 01 | 0 | 00 | 0 | 0 |
| sw     | `0100011` | 0 | 001 | 1 | 1 | xx | 0 | 00 | 0 | 0 |
| R-type | `0110011` | 1 | xxx | 0 | 0 | 00 | 0 | 10 | 0 | 0 |
| I-ALU  | `0010011` | 1 | 000 | 1 | 0 | 00 | 0 | 10 | 0 | 0 |
| branch | `1100011` | 0 | 010 | 0 | 0 | xx | 1 | 01 | 0 | 0 |
| jal    | `1101111` | 1 | 011 | 0 | 0 | 10 | 0 | xx | 1 | 0 |
| jalr   | `1100111` | 1 | 000 | 1 | 0 | 10 | 0 | 00 | 1 | 1 |
| lui    | `0110111` | 1 | 100 | 1 | 0 | 00 | 0 | 11 | 0 | 0 |

(Respecto a la Tabla 7.2 del libro, las filas nuevas/ampliadas son: `lui`, `jalr`, la columna
`Jalr`, el `ImmSrc` de 3 bits y el `ALUOp=11` para lui.)

## 5. Tabla del ALU Decoder (produce `ALUControl[3:0]`)

| ALUOp | funct3 | {op5,bit30} | ALUControl | Instr |
|-------|--------|-------------|------------|-------|
| `00`  | x | x | `0000` add | lw, sw, jalr |
| `01`  | `000`/`001` | x | `0001` sub | beq, bne |
| `01`  | `100`/`101` | x | `0101` slt | blt, bge |
| `10`  | `000` | bit30=0 ó op5=0 | `0000` add | add, addi |
| `10`  | `000` | op5=1 y bit30=1 | `0001` sub | sub |
| `10`  | `001` | x | `0110` sll | sll, slli |
| `10`  | `100` | x | `0100` xor | xor, xori |
| `10`  | `101` | bit30=0 | `0111` srl | srl, srli |
| `10`  | `101` | bit30=1 | `1000` sra | sra, srai |
| `10`  | `110` | x | `0011` or | or, ori |
| `10`  | `111` | x | `0010` and | and, andi |
| `11`  | x | x | `1001` lui | lui |

Notas de implementación:
- **add/sub** se distinguen con `RtypeSub = op5 & bit30` (solo el `sub` R-type resta; `addi`
  con inmediato negativo sigue sumando porque op5=0).
- **srl/sra** (y **srli/srai**) se distinguen solo con `bit30` (instr[30]); aquí **no** se gatea
  con op5 porque `srai` es I-type (op5=0) y aun así usa el bit30 como parte del `funct7`.
- `funct3=010` (slt) en ALUOp=10 produce `0101` aunque `slt` no esté en el Cuadro 1: es
  inofensivo y mantiene la tabla regular.

## 6. Lógica de branch (etapa Execute)

El libro solo hace `beq` con `PCSrc = Branch & Zero | Jump`. Para soportar `bne/blt/bge`
pipelineamos `funct3` hasta Execute (`funct3E`) y decidimos:

```
case (funct3E)
  000 (beq): taken = Zero        // ALU hizo SUB; Zero = (a==b)
  001 (bne): taken = ~Zero
  100 (blt): taken = ~Zero       // ALU hizo SLT; result=1 si a<b -> Zero=0
  101 (bge): taken = Zero        // ALU hizo SLT; result=0 si a>=b -> Zero=1
endcase
PCSrcE = (BranchE & taken) | JumpE
```

Clave: para `blt/bge` el ALU Decoder eligió `slt`, cuyo resultado es 1 si `a<b`. Entonces
`Zero` (= resultado==0) vale 1 exactamente cuando `a>=b`. Así, **toda** la decisión se reduce a
`Zero`/`~Zero` y no hace falta exponer más flags de la ALU.

## 7. Jumps: `jal` vs `jalr`

- `jal`:  PC destino = `PCTargetE = PCE + ImmExtE` (J-type). `Jump=1`, `Jalr=0`.
- `jalr`: PC destino = `(rs1 + imm) & ~1` = `ALUResultE` con bit 0 a cero. `Jump=1`, `Jalr=1`.

Se añade un mux de destino de salto controlado por `Jalr`:
```
PCJumpTargetE = Jalr ? {ALUResultE[31:1], 1'b0} : PCTargetE
PCNextF       = PCSrcE ? PCJumpTargetE : PCPlus4F
```
Ambos escriben `PC+4` en `rd` (`ResultSrc=10`).

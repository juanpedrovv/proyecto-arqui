# Proyecto 2 - Parte 1 (E1)
## Procesador RISC-V pipelined base con hazard unit

**Curso:** Arquitectura de Computadoras
**Entrega:** E1 - Procesador pipelined funcionando (5 pts)

Alcance de esta entrega: la E1 es solo el procesador pipelined base de 5 etapas con su hazard
unit (forwarding, stalling y flushing). La extensión 'A' (instrucciones atómicas) no entra acá;
eso lo vamos a armar en E2/EF encima de este procesador.

---

## Índice

1. Introducción
2. Teoría del pipeline: datapath y control *(0.5 pts)*
3. Implementación de las instrucciones del Cuadro 1 *(1.0 pts)*
4. Programa ISA sin dependencias *(1.0 pts)*
5. Teoría del hazard unit y demostración de fallos sin él *(0.5 pts)*
6. Implementación del hazard unit *(1.0 pts)*
7. Programas de prueba del hazard unit *(1.0 pts)*
8. Cómo compilar y simular
9. Conclusiones
10. Anexos

---

## 1. Introducción

La E1 consiste en implementar el procesador RISC-V pipelined de 5 etapas que vimos en clase
(Harris & Harris, Digital Design and Computer Architecture, RISC-V Edition, §7.5) con su hazard
unit. Partimos de los bloques que ya trae el libro (ALU, register file, extend, multiplexores,
flip-flops, decodificadores) y armamos el pipeline agregando los registros entre etapas y la
lógica que maneja los hazards, siguiendo la Figura 7.61.

Las instrucciones a implementar (Cuadro 1 del enunciado) son:

| Tipo | Instrucciones |
|------|---------------|
| Load/Store | `lw`, `sw` |
| ALU inmediato | `addi`, `slli`, `xori`, `srli`, `srai`, `ori`, `andi` |
| ALU registro | `add`, `sub`, `sll`, `xor`, `srl`, `sra`, `or`, `and` |
| Upper immediate | `lui` |
| Branch | `beq`, `bne`, `blt`, `bge` |
| Jump | `jalr`, `jal` |

El procesador del libro ya soporta una parte de esto (R-type básico, `lw`, `sw`, `beq`, las de
tipo I y `jal`). En las secciones 3 y 6 explico qué hubo que agregar para cubrir todo el Cuadro 1,
tratando de tocar lo menos posible.

Estructura del código: un módulo por archivo `.v`, igual que el ejemplo de single-cycle que nos
dio el profesor. La jerarquía es la de la Figura 7.61:

```
top.v
├── riscvpipelined.v  (procesador)
│   ├── controller.v  (maindec.v + aludec.v + registros de control + lógica de branch)
│   ├── datapath.v    (5 etapas, registros de pipeline, muxes de forwarding)
│   └── hazard.v      (forwarding + stalling + flushing)
├── imem.v            (memoria de instrucciones)
└── dmem.v            (memoria de datos)
```

Los bloques básicos van en su propio archivo: `alu.v`, `regfile.v`, `extend.v`, `adder.v`,
`mux2.v`, `mux3.v` y los flip-flops `flopr.v`, `flopenr.v`, `floprc.v` y `flopenrc.v`.

---

## 2. Teoría del pipeline: datapath y control *(0.5 pts)*

### 2.1 Idea

El procesador single-cycle hace una instrucción completa por ciclo, así que el reloj tiene que
durar lo que tarda el camino más largo (fetch + leer registros + ALU + memoria + escribir). Por
eso el reloj es lento. El pipeline parte ese camino en 5 etapas separadas por registros, y así
puede haber 5 instrucciones avanzando a la vez, una en cada etapa. El reloj puede ir como 5 veces
más rápido y, en el caso ideal, sale una instrucción por ciclo (CPI = 1). Cada instrucción por
separado no termina antes, pero en total salen más instrucciones por segundo.

### 2.2 Las cinco etapas

| # | Etapa | Sufijo | Función |
|---|-------|--------|---------|
| 1 | Fetch (IF)     | `F` | Genera el PC y lee la instrucción de la instruction memory. |
| 2 | Decode (ID)    | `D` | Lee el register file, extiende el inmediato y genera el control. |
| 3 | Execute (EX)   | `E` | Calcula con la ALU y resuelve los branches/jumps. |
| 4 | Memory (MEM)   | `M` | Lee o escribe la data memory. |
| 5 | Writeback (WB) | `W` | Escribe el resultado al register file. |

Cada señal lleva un sufijo `F/D/E/M/W` que indica su etapa (`InstrD`, `ALUResultM`, `ResultW`, etc.).

### 2.3 Datapath

El datapath pipelined es el single-cycle "cortado" en 5 pedazos por 4 registros de pipeline
(Figura 7.49). Hay dos cosas a las que hay que prestarles atención:

- El register file se lee en Decode pero se escribe en Writeback. Por eso la dirección de
  escritura `Rd` también tiene que viajar por el pipeline (`RdE -> RdM -> RdW`), para llegar a
  Writeback junto con `ResultW`. En general, todas las señales de una instrucción van avanzando
  juntas.
- El register file escribe en el flanco de bajada (`negedge`): escribe en la primera mitad del
  ciclo y se lee en la segunda, así una instrucción puede escribir un registro y otra leerlo en
  el mismo ciclo.

Lógica del próximo PC: `PCPlus4F = PCF + 4`, `PCTargetE = PCE + ImmExtE`, y
`PCNextF = PCSrcE ? <destino salto> : PCPlus4F`, donde `PCSrcE` se decide en Execute.

### 2.4 Control

El control es el mismo que el del single-cycle: mira `op`, `funct3` y `funct7b5` de la
instrucción en Decode y saca las señales, que después viajan por el pipeline junto con los datos.
Se parte en dos: el Main Decoder (usa `op`) y el ALU Decoder (usa `ALUOp`, `funct3` y `funct7b5`).
Cada señal viaja hasta la etapa donde se necesita: `ALUControl` y `ALUSrc` hasta Execute,
`MemWrite` hasta Memory y `RegWrite` hasta Writeback.

---

## 3. Implementación de las instrucciones del Cuadro 1 *(1.0 pts)*

El procesador del libro soporta `add, sub, and, or, addi, andi, ori, lw, sw, beq, jal`. Para
llegar al Cuadro 1 completo hicimos cinco cambios sobre esa base; todo lo demás (registros de
pipeline, register file, muxes, hazard unit) quedó igual. Abajo va cada cambio con el porqué.

### 3.1 Cambio 1 - ALU ampliada de 3 a 4 bits de control

El Cuadro 1 agrega `xor/xori`, los corrimientos `sll/srl/sra` (con sus versiones inmediatas) y
`lui`. Con los 3 bits de `ALUControl` del libro solo entran 5 operaciones, y acá necesitamos 10,
así que lo subimos a 4 bits.

Dejamos igual el sumador único del libro para `add/sub/slt` (con `condinvb`, `sum` y la
corrección de overflow `v`) y solo agregamos los casos nuevos del `case`: `xor`, `sll`, `srl`,
`sra` y `lui` (este último simplemente deja pasar `b`).

| `ALUControl` | Operación | Instrucciones |
|:---:|---|---|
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

Fragmento (`src/alu.v`):

```verilog
always @* case (alucontrol)
    4'b0000: result_reg = sum;                   // add
    4'b0001: result_reg = sum;                   // sub
    4'b0010: result_reg = a & b;                 // and
    4'b0011: result_reg = a | b;                 // or
    4'b0100: result_reg = a ^ b;                 // xor
    4'b0101: result_reg = sum[31] ^ v;           // slt (con signo)
    4'b0110: result_reg = a << b[4:0];           // sll
    4'b0111: result_reg = a >> b[4:0];           // srl
    4'b1000: result_reg = $signed(a) >>> b[4:0]; // sra
    4'b1001: result_reg = b;                     // lui (pasa B)
  endcase
```

### 3.2 Cambio 2 - Inmediato U-type (`lui`): `ImmSrc` de 2 a 3 bits

`lui` usa el formato U-type, que no está entre los 4 tipos (I/S/B/J) del `extend` del libro.
Agregamos un quinto tipo, así que `ImmSrc` pasa de 2 a 3 bits.

```verilog
// en extend.v, caso nuevo del case(immsrc):
3'b100:  immext_reg = {instr[31:12], 12'b0};   // U-type (lui)
// ImmSrc: 000=I, 001=S, 010=B, 011=J, 100=U
```

`lui` se ejecuta como "la ALU deja pasar b" con `b = ImmExt`; el resultado sale por `ALUResult`
hacia Writeback como cualquier instrucción de ALU, sin agregar registros de pipeline.

### 3.3 Cambio 3 - Branches `bne`, `blt`, `bge`

El libro solo resuelve `beq` (`PCSrc = Branch & Zero | Jump`).

Lo que hicimos fue llevar `funct3` hasta Execute (`funct3E`). El ALU Decoder elige `SUB` para
`beq/bne` y `SLT` para `blt/bge`, y una lógica chica decide si el salto se toma mirando `Zero`:

```verilog
case (funct3E)
  3'b000: BranchTakenE = ZeroE;   // beq  (a==b)
  3'b001: BranchTakenE = ~ZeroE;  // bne
  3'b100: BranchTakenE = ~ZeroE;  // blt  (slt: result=1 si a<b -> Zero=0)
  3'b101: BranchTakenE = ZeroE;   // bge  (slt: result=0 si a>=b -> Zero=1)
endcase
assign PCSrcE = (BranchE & BranchTakenE) | JumpE;
```

De esta forma no hace falta sacar más flags de la ALU: como reusamos `slt` para la comparación
con signo, toda la decisión del salto queda en `Zero` o `~Zero`.

### 3.4 Cambio 4 - `jalr`

El libro tiene `jal`, que salta a PC+imm; `jalr` en cambio salta a `rs1+imm`.

Para eso la ALU calcula `rs1+imm` (un `add` normal) y agregamos un bit de control `Jalr` y un mux
que elige el destino del salto:

```verilog
assign PCJumpTargetE = JalrE ? {ALUResultE[31:1], 1'b0} : PCTargetE;
```

Poner el bit 0 en cero es lo que pide el ISA. A `rd` le llega `PC+4` (`ResultSrc=10`), igual que
en `jal`.

### 3.5 Cambio 5 - `lui` en el Main Decoder

Fila nueva (`op=0110111`): `RegWrite=1, ImmSrc=U, ALUSrc=1, ALUOp=11` (la ALU deja pasar b) y
`ResultSrc=00`.

### 3.6 Tabla final del Main Decoder

| Instr | op | RegWrite | ImmSrc | ALUSrc | MemWrite | ResultSrc | Branch | ALUOp | Jump | Jalr |
|---|---|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| lw     | `0000011` | 1 | 000 | 1 | 0 | 01 | 0 | 00 | 0 | 0 |
| sw     | `0100011` | 0 | 001 | 1 | 1 | xx | 0 | 00 | 0 | 0 |
| R-type | `0110011` | 1 | xxx | 0 | 0 | 00 | 0 | 10 | 0 | 0 |
| I-ALU  | `0010011` | 1 | 000 | 1 | 0 | 00 | 0 | 10 | 0 | 0 |
| branch | `1100011` | 0 | 010 | 0 | 0 | xx | 1 | 01 | 0 | 0 |
| jal    | `1101111` | 1 | 011 | 0 | 0 | 10 | 0 | xx | 1 | 0 |
| jalr   | `1100111` | 1 | 000 | 1 | 0 | 10 | 0 | 00 | 1 | 1 |
| lui    | `0110111` | 1 | 100 | 1 | 0 | 00 | 0 | 11 | 0 | 0 |

### 3.7 Diagrama de datapath final

El datapath final es el de la Figura 7.61 del libro, con los
cinco cambios de arriba. Por etapas queda así:

```
        IF                ID                 EX                  MEM            WB
   +----------+      +-----------+      +-------------+      +---------+    +----------+
PC | imem     |      | regfile   |      | ALU 4-bit*  |      | dmem    |    | mux Result|
-->| +4       |----->| extend(U)*|----->| fwd muxes   |----->| (datos) |--->| (a regfile)
   | mux PC   |      | control   |      | branch log* |      |         |    |          |
   +----------+      +-----------+      | jalr mux*   |      +---------+    +----------+
        ^                                +-------------+
        |  PCNextF = PCSrcE ? (Jalr? rs1+imm : PC+imm) : PC+4
        +--------------------------------------------------------------------+
   (*) = bloques modificados respecto al libro
```

Lo marcado con `*` es lo que cambiamos: la ALU a 4 bits, el extend con U-type, la lógica de
branch (`funct3E`) para bne/blt/bge y el mux del destino de jalr. El resto (registros de
pipeline, register file, muxes, hazard unit) es igual a la Figura 7.61.

---

## 4. Programa ISA sin dependencias *(1.0 pts)*

### 4.1 Descripción

`mem/01_isa_sin_deps.s` prueba las instrucciones de datos del Cuadro 1. Dejamos todas las
dependencias separadas por 3 instrucciones o más, así el resultado sale bien incluso sin hazard
unit; de esa forma este programa prueba que la ISA esté bien sin mezclarlo con el tema de los
hazards. Las instrucciones de control (`beq/bne/blt/bge/jal/jalr`) las probamos en el programa 4.
Pasa si `M[100] = 25`.

Valores calculados (verificados): `x1=15, x2=12, x3=-5, x4=3, x5=0x10010000, x6=25, x7=27,
x8=3, x9=12, x10=15, x11=3, x12=12, x13=7, x14=-3, x15=-4, x16=8, x17=6, x18=96, x19=1,
x20=-1, x21=15, x22=12`.

### 4.2 Waveform (traza por ciclo) y resultados intermedios

La traza de abajo es lo que imprime el testbench, y es lo mismo que se ve en el waveform
`waves/01_isa.vcd` (se abre con GTKWave usando `waves/01_isa.gtkw`). La columna `WB: rd<=valor`
es lo que cada instrucción escribe en el register file en Writeback, o sea su resultado.

```
 ciclo  PCF   InstrD    | Stall Flush(D/E) | FwdA FwdB | WB: rd<=valor
    5  00000010  00300213 |   0     0/0    |  00   00 | x1 <= 15 (0x0000000f)
    6  00000014  100102b7 |   0     0/0    |  00   10 | x2 <= 12 (0x0000000c)
    7  00000018  01900313 |   0     0/0    |  00   00 | x3 <= -5 (0xfffffffb)
    8  0000001c  002083b3 |   0     0/0    |  00   00 | x4 <= 3  (0x00000003)
    9  00000020  40208433 |   0     0/0    |  00   00 | x5 <= 268500992 (0x10010000)
   10  00000024  0020f4b3 |   0     0/0    |  00   00 | x6 <= 25 (0x00000019)
   11  00000028  00226533 |   0     0/0    |  00   00 | x7 <= 27 (0x0000001b)   # add
   12  0000002c  0020c5b3 |   0     0/0    |  00   00 | x8 <= 3  (0x00000003)   # sub
   13  00000030  00221613 |   0     0/0    |  00   00 | x9 <= 12 (0x0000000c)   # and
   14  00000034  0010d693 |   0     0/0    |  00   00 | x10 <= 15 (0x0000000f)  # or
   15  00000038  4011d713 |   0     0/0    |  00   00 | x11 <= 3  (0x00000003)  # xor
   16  0000003c  fff24793 |   0     0/0    |  00   00 | x12 <= 12 (0x0000000c)  # slli
   17  00000040  00806813 |   0     0/0    |  00   00 | x13 <= 7  (0x00000007)  # srli
   18  00000044  0060f893 |   0     0/0    |  00   00 | x14 <= -3 (0xfffffffd)  # srai
   19  00000048  00411933 |   0     0/0    |  00   00 | x15 <= -4 (0xfffffffc)  # xori
   20  0000004c  0040d9b3 |   0     0/0    |  00   00 | x16 <= 8  (0x00000008)  # ori
   21  00000050  4041da33 |   0     0/0    |  00   00 | x17 <= 6  (0x00000006)  # andi
   22  00000054  00102023 |   0     0/0    |  00   00 | x18 <= 96 (0x00000060)  # sll
   23  00000058  00202223 |   0     0/0    |  00   00 | x19 <= 1  (0x00000001)  # srl
   24  0000005c  00002a83 |   0     0/0    |  00   00 | x20 <= -1 (0xffffffff)  # sra
   27  00000068  00000063 |   0     0/0    |  00   00 | x21 <= 15 (0x0000000f)  # lw M[0]
   28  0000006c  00000000 |   0     1/1    |  00   00 | x22 <= 12 (0x0000000c)  # lw M[4]
```

Se ve que no hay forwarding ni stalls (`FwdA/FwdB=00`, `Stall=0`), porque el programa no tiene
dependencias cercanas. El único flush (ciclo 28) es el del branch del bucle infinito del final, y
ese no afecta el resultado.

### 4.3 Verificación

Volcado final del testbench (CON hazard unit):

```
 Register file: x1=15 x2=12 x3=-5 x4=3 x5=0x10010000 x6=25 x7=27 x8=3 x9=12
                x10=15 x11=3 x12=12 x13=7 x14=-3 x15=-4 x16=8 x17=6 x18=96
                x19=1 x20=-1 x21=15 x22=12
 Data memory:   M[0]=15  M[4]=12  M[100]=25
 RESULTADO: PASS  (M[100]=25 esperado 25)
```

Todos los valores dan lo esperado, así que la ISA está bien implementada. El programa también da
PASS sin hazard unit, lo que confirma que no tiene dependencias cercanas.

---

## 5. Teoría del hazard unit y demostración de fallos sin él *(0.5 pts)*

### 5.1 Qué es un hazard

En el pipeline hay varias instrucciones avanzando a la vez. Un hazard pasa cuando una instrucción
necesita un resultado de otra que todavía no terminó:

- Data hazard (RAW): se lee un registro que una instrucción anterior todavía no escribió. Como el
  register file escribe en `negedge` y se lee en la segunda mitad del ciclo, las dependencias a
  distancia 3 o más no dan problema; las que sí dan son las de distancia 1 y 2.
- Control hazard: no sabemos qué instrucción buscar porque la decisión del salto todavía no se
  tomó (se toma en Execute).

### 5.2 Las tres soluciones (resumen)

- Forwarding: mandar el resultado desde MEM o WB directo a la entrada de la ALU, sin esperar a
  que llegue al register file. Sirve cuando el dato ya está calculado.
- Stalling: cuando el forwarding no alcanza (el caso load-use: el `lw` no tiene el dato hasta el
  final de MEM), se frena el pipeline un ciclo (una burbuja) hasta que el dato se pueda mandar.
- Flushing: cuando un branch se toma (o hay un jump), las 2 instrucciones que ya se buscaron
  detrás del salto se descartan (se vuelven burbujas).

### 5.3 Demostración: sin hazard unit los programas 2, 3 y 4 fallan

Compilamos el procesador con `-DNO_HAZARD`, que deja `ForwardAE=ForwardBE=00`, `StallF=StallD=0`
y `FlushD=FlushE=0` (el resto del datapath queda igual). Los resultados:

| Programa | CON hazard unit | SIN hazard unit |
|----------|:---:|:---:|
| 1 - ISA sin dependencias | PASS (`M[100]=25`) | **PASS** (`M[100]=25`) - no tiene dependencias cercanas |
| 2 - Forwarding | PASS (`M[100]=25`) | **FAIL** (`M[100]=0`) |
| 3 - Stalling | PASS (`M[100]=14`) | **FAIL** (`M[100]=7`) |
| 4 - Flushing | PASS (`M[96]=0`) | **FAIL** (`M[96]=130`, no 0) |

Esto muestra dos cosas: el programa 1 no depende del hazard unit, y los programas 2, 3 y 4 solo
dan el resultado correcto cuando el hazard unit está activo. El detalle de cada fallo está en la
sección 7.

---

## 6. Implementación del hazard unit *(1.0 pts)*

El hazard unit es un módulo combinacional (`module hazard`) con las mismas ecuaciones del libro
(§7.5.3). Las instrucciones nuevas del Cuadro 1 no traen hazards nuevos, así que no hubo que
cambiarlo: cada instrucción cae en uno de dos casos, o "produce el dato en Execute" (se puede
forwardear) o "es un load" (necesita stall).

### 6.1 Forwarding

Dos multiplexores 3:1 delante de la ALU (`00`=register file, `01`=`ResultW`, `10`=`ALUResultM`):

```verilog
// SrcAE
if      ((Rs1E == RdM) & RegWriteM & (Rs1E != 0)) ForwardAE = 2'b10;  // desde Memory
else if ((Rs1E == RdW) & RegWriteW & (Rs1E != 0)) ForwardAE = 2'b01;  // desde Writeback
else                                              ForwardAE = 2'b00;  // sin forwarding
// SrcBE: idéntico con Rs2E
```

Las reglas son: solo se reenvía si la etapa de origen va a escribir (`RegWriteM/W`); el registro
tiene que coincidir; `x0` nunca se reenvía; y MEM tiene prioridad sobre WB, porque es la
instrucción más reciente.

### 6.2 Stalling (load-use)

```verilog
assign lwStall = ResultSrcE0 & ((Rs1D == RdE) | (Rs2D == RdE));
assign StallF  = lwStall;   // congela PC e IF/ID
assign StallD  = lwStall;
```

`ResultSrcE0` (el bit 0 de `ResultSrcE`) vale 1 cuando la instrucción en Execute es un `lw`. Si
ese destino es uno de los registros que lee la instrucción en Decode, metemos una burbuja.

### 6.3 Flushing

```verilog
assign FlushD = PCSrcE;             // descarta la instrucción en Decode al saltar
assign FlushE = lwStall | PCSrcE;   // burbuja del stall, o descarte al saltar
```

### 6.4 Soporte en el datapath

- Al PC y al registro IF/ID les agregamos enable (`flopenr`/`flopenrc`), controlado por `~StallF`
  y `~StallD`.
- El registro IF/ID además tiene clear síncrono (`flopenrc`) por `FlushD`.
- El registro ID/EX tiene clear síncrono (`floprc`) por `FlushE`, que es lo que mete la burbuja:
  pone en 0 el control de Execute.
- Los muxes de forwarding son `mux3`, uno para `SrcAE` y otro para el dato de `SrcBE`/store.

### 6.5 Diagrama

Es la Figura 7.61 del libro: el hazard unit recibe
`Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW, RegWriteM, RegWriteW, ResultSrcE[0], PCSrcE` y saca
`ForwardAE, ForwardBE, StallF, StallD, FlushD, FlushE`.

---

## 7. Programas de prueba del hazard unit *(1.0 pts)*

Para cada programa pongo la traza por ciclo (que es el waveform) y explico cómo el hazard unit
resuelve el conflicto, y qué pasa cuando lo apagamos.

### 7.1 Programa 2 - Forwarding (`mem/02_forwarding.s`)

Cadena de ALU dependientes a distancia 1 y 2:

```asm
addi x1, x0, 5      # x1 = 5
addi x2, x1, 10     # x2 = 15   (fwd x1 desde MEM, distancia 1)
add  x3, x2, x1     # x3 = 20   (fwd x2 desde MEM, x1 desde WB)
sub  x4, x3, x2     # x4 = 5    (fwd x3 desde MEM, x2 desde WB)
add  x5, x4, x3     # x5 = 25   (fwd x4 desde MEM, x3 desde WB)
sw   x5, 100(x0)    # M[100]=25 (fwd x5 al dato de store)
```

Waveform (con hazard unit):

```
 ciclo  PCF   InstrD    | Stall Flush(D/E) | FwdA FwdB | WB: rd<=valor
    4  0000000c  001101b3 |   0     0/0    |  10   00 |                 # add x3 en ID; addi x2 en EX -> FwdA=10 (x1 de MEM)
    5  00000010  40218233 |   0     0/0    |  10   01 | x1 <= 5         # FwdA=10 (MEM), FwdB=01 (WB)
    6  00000014  003202b3 |   0     0/0    |  10   01 | x2 <= 15
    7  00000018  06502223 |   0     0/0    |  10   01 | x3 <= 20
    8  0000001c  00000063 |   0     0/0    |  00   10 | x4 <= 5         # FwdB=10: x5 reenviado al dato del sw
    9  00000020  00000000 |   0     1/1    |  00   00 | x5 <= 25
```

Cómo lo resuelve: en el ciclo 4 la ALU necesita `x1` para `addi x2,x1,10`, pero `addi x1` todavía
está en MEM, así que el hazard unit pone `ForwardAE=10` y la ALU toma `ALUResultM`. En los ciclos
5 a 7, cada instrucción reenvía su operando más nuevo desde MEM (`10`) y el de distancia 2 desde
WB (`01`). En el ciclo 8, `FwdB=10` manda `x5` al dato del store, así que el `sw` también
aprovecha el forwarding. Al final queda `x1=5, x2=15, x3=20, x4=5, x5=25, M[100]=25`, o sea PASS,
y sin perder ningún ciclo.

Sin hazard unit (FAIL): `addi x2,x1,10` lee `x1` del register file antes de que se escriba
(distancia 1), entonces lee 0 y `x2=10`. El error se arrastra y termina en `M[100]=0` (se
esperaba 25).

### 7.2 Programa 3 - Stalling / load-use (`mem/03_stalling.s`)

```asm
sw   x1, 80(x0)     # M[80] = 7
nop
lw   x2, 80(x0)     # x2 = 7
add  x3, x2, x1     # x3 = 14   <-- LOAD-USE: x2 a distancia 1 -> STALL
...
sw   x3, 100(x0)    # M[100] = 14
```

Waveform (con hazard unit):

```
 ciclo  PCF   InstrD    | Stall Flush(D/E) | FwdA FwdB | WB: rd<=valor
    7  00000018  05002103 |   0     0/0    |  00   00 |                 # lw x2 en ID
    8  0000001c  001101b3 |   1     0/1    |  00   00 |                 # add en ID, lw en EX -> STALL=1, FlushE=1 (burbuja)
    9  0000001c  001101b3 |   0     0/0    |  00   00 |                 # add SE MANTIENE en ID (PCF no avanza)
   10  00000020  00000013 |   0     0/0    |  01   00 | x2 <= 7         # add en EX -> FwdA=01 (x2 desde WB del lw)
   11  00000024  00000013 |   0     0/0    |  00   00 |
   12  00000028  06302223 |   0     0/0    |  00   00 | x3 <= 14
```

Cómo lo resuelve: en el ciclo 8 el `lw` está en Execute y el `add` que usa `x2` está en Decode.
El hazard unit detecta el load-use (`lwStall=1`), frena el PC y el IF/ID (`StallF=StallD=1`) y
limpia el ID/EX (`FlushE=1`), metiendo una burbuja. El `add` se queda en Decode (en el ciclo 9 el
`PCF` no avanza). En el ciclo 10 el `lw` ya pasó a Writeback y el dato se reenvía
(`ForwardAE=01`), así que `x3 = 7+7 = 14`. PASS.

Sin hazard unit (FAIL): sin stall ni forwarding, el `add` lee el `x2` viejo (0), entonces `x3=7`
y `M[100]=7` (se esperaba 14).

### 7.3 Programa 4 - Flushing (`mem/04_flushing.s`)

Cada salto tomado tiene detrás 2 instrucciones de "sombra" que no deberían ejecutarse. `x3` es un
canario: solo se ensucia si alguna sombra llega a ejecutarse. Acá se prueban `beq, bne, blt, bge`
(todos tomados), `jal` y `jalr`.

Waveform (con hazard unit):

```
 ciclo  PCF   InstrD    | Stall Flush(D/E) | FwdA FwdB | WB: rd<=valor
    7  00000018  00a18193 |   0     1/1    |  00   00 | x3 <= 0     # beq x1,x1 TOMADO -> Flush D/E
    9  00000020  00209663 |   0     0/0    |  00   00 |             # bne en ID
   10  00000024  00a18193 |   0     1/1    |  00   00 |             # bne TOMADO -> Flush
   13  00000030  00a18193 |   0     1/1    |  00   00 |             # blt TOMADO -> Flush
   16  0000003c  00a18193 |   0     1/1    |  00   00 |             # bge TOMADO -> Flush
   19  00000048  00700313 |   0     1/1    |  00   00 |             # jal TOMADO -> Flush (salta a FUNC=0x54)
   21  00000058  00020067 |   0     0/0    |  00   00 | x4 <= 68    # jalr; x4=0x44 = dir. retorno (la guardó jal)
   22  0000005c  03218193 |   0     1/1    |  00   00 |             # jalr TOMADO -> Flush (vuelve a 0x44)
   26  00000050  01e18193 |   0     1/1    |  00   00 |             # beq x0,x0,FIN TOMADO -> Flush
   27  00000060  00000000 |   0     0/0    |  00   00 | x6 <= 7     # punto de retorno ejecutado
```

Cómo lo resuelve: cada `beq/bne/blt/bge/jal/jalr` que se toma pone `PCSrcE=1`, y el hazard unit lo
convierte en `FlushD=FlushE=1`, lo que descarta las 2 sombras (quedan como burbujas, con
`InstrD=0` en el ciclo siguiente). Así el canario `x3` nunca se ensucia. El `jal` guarda la
dirección de retorno en `x4` (ciclo 21, `x4=0x44`) y el `jalr` vuelve a ella. Queda `x3=0` y
`M[96]=0`, y `x6=7` y `M[100]=7`. PASS.

Sin hazard unit (FAIL): sin flush, las sombras se ejecutan y ensucian el canario: `x3=170` y
`M[96]=130`, que no es 0. El salto igual ocurre (porque `PCSrcE` no depende del hazard unit), pero
las sombras ya no se descartan.

---

## 8. Cómo compilar y simular

Requisitos: **Icarus Verilog 12** (con GTKWave) y **PowerShell 7**.

```powershell
# Ensamblar, compilar y simular los 4 programas (CON y SIN hazard unit):
pwsh tools/run_all.ps1
#   -> trazas en sim_out/  y waveforms (VCD) en waves/

# Simular un programa suelto (ejemplo: forwarding, CON hazard unit):
$srcs = (Get-ChildItem src/*.v).FullName
iverilog -g2012 -o build/p2.out -s tb_prog2 test/riscvtb.v $srcs
vvp build/p2.out

# Sin hazard unit: añadir -DNO_HAZARD a la línea de iverilog.

# Ver waveforms:
gtkwave waves/02_forwarding.vcd waves/02_forwarding.gtkw
```

Ensamblar un programa a `.mem`:
`pwsh tools/asm.ps1 -in mem/02_forwarding.s -out mem/02_forwarding.mem`

---

## 9. Conclusiones

- Quedó implementado el procesador RISC-V pipelined de 5 etapas con su hazard unit completo
  (forwarding, stalling y flushing), siguiendo el diseño del libro (Figura 7.61).
- El Cuadro 1 se cubre con cinco cambios chicos sobre la base del libro (ALU de 4 bits, U-type,
  branches bne/blt/bge, jalr y la fila de lui), sin complicar el diseño de más.
- Las 24 instrucciones las verificamos con el programa 1 (PASS, todos los registros bien).
- El hazard unit lo probamos con tres programas, cada uno aislando un conflicto. Los tres dan el
  resultado correcto solo con el hazard unit prendido, y sin él fallan.

## 10. Anexos

- **Documentos de diseño:** `docs/01` a `docs/04` (teoría y justificación detallada).
- **Codificaciones:** `docs/03_isa_tabla1.md` (formatos, ImmSrc, ALUOp, ALUControl).
- **Programas:** `mem/*.s` (fuente) y `mem/*.mem` (máquina).
- **Trazas completas:** `sim_out/progN_CON_hazard.txt` y `sim_out/progN_SIN_hazard.txt`.
- **Waveforms:** `waves/*.vcd` (+ `*.gtkw` para GTKWave).
- **Ensamblador:** `tools/asm.ps1` (validado contra los encodings del libro, Fig. 7.65).

# 05 — Extensión 'C' (instrucciones comprimidas): decisiones de diseño (E2)

> La E2 implementa la **extensión 'C' de RISC-V** (instrucciones comprimidas de 16 bits) sobre el
> pipeline de la E1. Aclaración: el doc `00` de la E1 supuso que la E2 sería la extensión 'A'
> (atómica); el enunciado de la parte 2 aclara que es la **'C'**. La E1 es solo el pipeline base,
> así que esa suposición no cambia nada de lo ya entregado.

La filosofía es la misma de la E1: **mínimo cambio, máxima fidelidad al libro, todo defendible.**

## Idea central

Cada instrucción comprimida tiene **exactamente un** equivalente de 32 bits. Entonces ponemos un
**descompresor en Fetch** que traduce la instrucción de 16 bits a su forma de 32 bits *antes* de
que entre al registro IF/ID. De Decode para abajo el pipeline solo ve instrucciones RV32I
normales, así que **decode, execute, memory, writeback, control y hazard unit no cambian**. Toda
la extensión 'C' se reduce a tres cosas: el descompresor, el fetch alineado a 2 bytes, y que el PC
avance 2 o 4.

---

## Cambio 1 — Módulo `decompressor` (16 → 32 bits)

**Por qué:** es lo único realmente nuevo que pide la extensión. Sin él el pipeline no entiende los
16 bits.

**Qué se hace:** `src/decompressor.v` es combinacional. Mira el cuadrante (`c[1:0]`) y el
`funct3` (`c[15:13]`) y arma la instrucción de 32 bits concatenando los campos en el orden del
formato (R/I/S/B/U/J). Los inmediatos comprimidos vienen reordenados; cada `wire` de inmediato del
módulo deja ese reordenamiento a la vista (ej: `immLW = {5'b0, c[5], c[12:10], c[6], 2'b00}`).
Implementa las 21 instrucciones del Cuadro 1 (más `c.mv`, que comparte el decode de la familia CR
con `c.jr/c.jalr/c.add` y sale gratis).

**Defensa:** es una tabla de traducción, igual que las tablas de la spec RVC. No hay lógica
"inteligente": cada caso es una concatenación de campos. Y está verificado instrucción por
instrucción contra el ensamblador GNU (ver "Verificación").

## Cambio 2 — `imem` organizada en halfwords

**Por qué:** con RVC una instrucción puede empezar en cualquier frontera de 2 bytes, y una de 32
bits puede quedar a caballo entre dos palabras (*straddling*). La `imem` de la E1 (palabras de 32
bits indexadas por `a[31:2]`) no puede leer eso.

**Qué se hace:** la memoria pasa a ser un arreglo de halfwords de 16 bits, indexado por `a[31:1]`,
y devuelve 32 bits = `{RAM[a[31:1]+1], RAM[a[31:1]]}`. Así entrega los 32 bits que empiezan en
*cualquier* frontera de 2 bytes. Si en el PC hay una comprimida, está en `rd[15:0]`; si hay una de
32 bits, viene completa aunque cruce una palabra. El `.mem` ahora lleva un halfword por línea.

**Defensa:** es el cambio mínimo que habilita fetch de 16 bits y resuelve el straddling de una
sola vez, sin lógica de alineación extra en el datapath.

## Cambio 3 — PC que avanza 2 o 4 (y el link address)

**Por qué:** una comprimida ocupa 2 bytes; el PC debe avanzar 2 en vez de 4. Y el valor de retorno
que guardan `jal/jalr` (`PC + tamaño`) también tiene que ser PC+2 cuando la instrucción era
comprimida.

**Qué se hace:** en Fetch, `CompressedF = (InstrF[1:0] != 2'b11)`. El sumador del PC ahora suma
`CompressedF ? 2 : 4`. Ese "próximo PC secuencial" (lo que el libro llamaba `PCPlus4`) lo
renombramos a **`PCPlusInc`** porque ya no siempre es +4, y lo seguimos llevando por el pipeline
hasta Writeback. Como ese mismo valor es el que `jal/jalr` escriben en `rd` (`ResultSrc=10`), el
link address sale correcto solo (PC+2 para `c.jal/c.jalr`, PC+4 para los de 32 bits) sin tocar
nada más.

**Defensa:** un solo mux de 2/4 en el sumador del PC y un rename honesto. Los targets de
branch/jump no necesitan nada: `c.beqz/c.j/...` se expanden a B/J normales y el `extend` + el
sumador de branch de la E1 ya producen destinos alineados a 2 bytes.

## Cambio 4 — Hazard unit: **sin cambios**

**Por qué (no cambia):** el descompresor corre *antes* de Decode. Cuando una instrucción llega al
hazard unit ya es RV32I normal, con sus campos `rs1/rs2/rd` en las posiciones de siempre. Una
`c.add` es indistinguible de un `add`: produce su dato en Execute (forwardeable); una `c.lw` es un
load (load-use → stall) igual que `lw`. No aparece ningún hazard nuevo, así que las ecuaciones de
forwarding/stall/flush de la E1 siguen igual. Lo confirmamos: el programa 10 tiene cadenas de
dependencias entre comprimidas y el forwarding las resuelve sin tocar el hazard unit.

## Cambio 5 — Flip-flops a estilo `output reg`

**Por qué:** los flip-flops de la E1 declaraban el puerto `output [W-1:0] q;` y además `reg
[W-1:0] q;`, lo que Icarus Verilog 12 rechaza como redeclaración.

**Qué se hace:** se pasan a la forma estándar del libro: `#(parameter WIDTH=8)` en la cabecera y
`output reg [WIDTH-1:0] q`. Es solo sintaxis; la lógica es idéntica.

---

## Detección comprimida vs no comprimida

`instr[1:0] != 2'b11` → comprimida (16 bits). `== 2'b11` → instrucción de 32 bits del ISA base.
Ese par de bits es lo único que decide si se usa la salida del descompresor y si el PC suma 2 o 4.

## Lo que **no** cambia (para no sobre-complicar)

- Decode, Execute, Memory, Writeback: idénticos a la E1.
- Controller (maindec/aludec), `extend`, ALU, register file, muxes: idénticos.
- Hazard unit: idéntico (ver Cambio 4).
- La `dmem`: idéntica (los datos no se comprimen).

## Verificación

1. **Test unitario del descompresor** (`test/decomp_tb.v`, generado por
   `tools/gen_decomp_test.py`): para cada instrucción se ensambla la forma comprimida
   (`-march=rv32ic`) y su equivalente de 32 bits (`-march=rv32i`) con el **ensamblador GNU**, y se
   comprueba que `decompressor(16) == 32`. 34 casos, todos PASS. Compara contra la "verdad"
   oficial, no contra lo que creemos.
2. **Programas end-to-end**: cada programa RVC (mezcla 16/32 bits) corre en el CPU y se compara su
   resultado con la versión RV32I equivalente. Ambos dan el mismo resultado → la expansión y la
   integración son correctas. De paso, dan la comparativa de tamaño.

## Encodings: cómo se arma cada inmediato

El reordenamiento de bits de cada formato comprimido está en los `wire` del módulo
`decompressor`. Resumen:

| Inmediato | Instrucciones | Origen (bits de la comprimida) |
|---|---|---|
| `immCI` (6b, signo) | c.addi, c.andi | `{c[12], c[6:2]}` |
| `shamt` (5b) | c.slli, c.srli, c.srai | `c[6:2]` |
| `immLUI` (→U) | c.lui | `{c[12], c[6:2]}` a bits [17:12] |
| `immLW` (×4) | c.lw, c.sw | `{c[5], c[12:10], c[6]}` |
| `immLWSP` (×4) | c.lwsp | `{c[3:2], c[12], c[6:4]}` |
| `immSWSP` (×4) | c.swsp | `{c[8:7], c[12:9]}` |
| `immCB` (×2, signo) | c.beqz, c.bnez | `{c[12], c[6:5], c[2], c[11:10], c[4:3]}` |
| `immCJ` (×2, signo) | c.j, c.jal | `{c[12], c[8], c[10:9], c[6], c[7], c[2], c[11], c[5:3]}` |

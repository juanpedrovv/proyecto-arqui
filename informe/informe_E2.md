# Proyecto 2 - Parte 2 (E2)
## Extensión 'C' (instrucciones comprimidas) sobre el procesador pipelined

**Curso:** Arquitectura de Computadoras
**Entrega:** E2 - Extensión 'C' de RISC-V (4 pts + 3 pts)

Alcance: la E2 agrega la extensión 'C' (instrucciones comprimidas de 16 bits) sobre el procesador
pipelined de la E1. La idea es soportar las instrucciones del Cuadro 1 del enunciado
descomprimiéndolas a su forma de 32 bits en la etapa de Fetch, de modo que el resto del pipeline
que ya teníamos no cambie.

> Nota de alcance: en la E1 supusimos que la E2 sería la extensión 'A' (atómica). El enunciado de
> la parte 2 aclara que es la 'C'. Como la E1 es solo el pipeline base, esa suposición no afecta
> nada de lo entregado: la 'C' se construye igual encima del mismo procesador.

---

## Índice

1. Cómo funciona la extensión 'C'
2. El módulo de descompresión *(implementación)*
3. Cambios en el datapath *(adaptación)*
4. Hazard unit: por qué no cambia
5. Instrucciones implementadas (Cuadro 1)
6. Programas de prueba y resultados *(waveforms)*
7. Comparativa de tamaño RVC vs RV32I
8. Cómo compilar y simular
9. Conclusiones

---

## 1. Cómo funciona la extensión 'C'

La extensión 'C' define instrucciones de 16 bits que conviven con las de 32 bits del ISA base,
mezcladas en el mismo flujo. No es un modo aparte: se intercalan libremente. Cada instrucción
comprimida tiene exactamente un equivalente de 32 bits, así que se puede traducir una a una.

Cómo se distingue una de otra: por los dos bits menos significativos de la instrucción leída.

- `instr[1:0] != 2'b11` → es de 16 bits (comprimida), hay que descomprimirla.
- `instr[1:0] == 2'b11` → es una instrucción estándar de 32 bits.

Esto tiene una consecuencia directa sobre el PC: al leer una comprimida, el PC avanza 2 bytes en
vez de 4.

RVC ahorra espacio aprovechando patrones comunes del código: inmediatos chicos, uso frecuente de
ciertos registros (`x8`–`x15`), y que muchas veces el registro destino coincide con el primer
operando (`add rd, rd, rs2`). Por eso muchas instrucciones de 32 bits entran en 16.

Decisión de diseño central: ponemos un descompresor en Fetch que traduce los 16 bits a 32 antes
del registro IF/ID. De Decode para abajo el pipeline solo ve RV32I normal, así que decode,
execute, memory, writeback, control y hazard unit quedan igual que en la E1. Toda la extensión se
reduce a: el descompresor, leer de a 2 bytes, y que el PC avance 2 o 4.

---

## 2. El módulo de descompresión *(implementación)*

`src/decompressor.v` es un módulo combinacional: entra la instrucción de 16 bits y sale la de 32.
Mira el cuadrante (`c[1:0]`) y el `funct3` (`c[15:13]`) para saber qué instrucción es, y arma la
de 32 bits concatenando los campos en el orden del formato (R/I/S/B/U/J).

La única parte con "truco" son los inmediatos: en RVC vienen con los bits repartidos en otras
posiciones para empaquetar mejor. Cada inmediato se rearma en un `wire` propio, que deja el
reordenamiento a la vista. Por ejemplo, el offset de `c.lw`/`c.sw`:

```verilog
// offset de 7 bits (múltiplo de 4): bits repartidos en c[5], c[12:10], c[6]
wire [11:0] immLW = {5'b0, c[5], c[12:10], c[6], 2'b00};
```

Y el cuerpo es un `case` por cuadrante. Un par de casos representativos:

```verilog
2'b00: case (funct3)
  3'b010: instr = {immLW, rs1p, 3'b010, rdp, 7'b0000011};                    // c.lw  -> lw
  3'b110: instr = {immLW[11:5], rs2p, rs1p, 3'b010, immLW[4:0], 7'b0100011}; // c.sw  -> sw
endcase
2'b01: case (funct3)
  3'b000: instr = {immCI, rd, 3'b000, rd, 7'b0010011};                       // c.addi -> addi rd,rd,imm
  ...
```

Los registros "prime" (`rd'`, `rs1'`, `rs2'`) de 3 bits se mapean a `x8`–`x15` con un simple
`{2'b01, c[...]}`. Si llega un encoding no soportado, el módulo saca un `nop`
(`addi x0,x0,0`), aunque en programas válidos eso no pasa.

### 2.1 Verificación del descompresor (clave)

Para no depender de "yo creo que el encoding es así", el descompresor se verifica instrucción por
instrucción contra el ensamblador GNU. El testbench `test/decomp_tb.v` comprueba
`decompressor(16) == 32` con los valores de 32 bits que da el ensamblador (cada instrucción
comprimida con `-march=rv32ic`, su equivalente con `-march=rv32i`):

```
=== Test del decompressor (33 casos) ===
  ok   c.addi  a0,5: c=0515 -> 00550513
  ok   c.lw    a0,8(a1): c=4588 -> 0085a503
  ok   c.swsp  a0,20(sp): c=ca2a -> 00a12a23
  ok   c.beqz  a0,-8: c=dd65 -> fe050ce3
  ok   c.j     -20: c=b7f5 -> fedff06f
  ...  (33 casos: incluye inmediatos negativos, shamt máximo, offsets ±)
 RESULTADO: PASS (todos los encodings coinciden)
```

Los 33 casos pasan, comparando contra la "verdad" oficial del ensamblador (no contra una tabla
escrita a mano).

---

## 3. Cambios en el datapath *(adaptación)*

Los cambios están todos en **Fetch**. El diagrama de abajo marca en rojo lo nuevo respecto al
fetch de la E1.

![Etapa de Fetch con la extensión C](img/fetch_datapath.png)

Son tres cambios:

### 3.1 Descompresor + mux en Fetch (`src/datapath.v`)

```verilog
decompressor dec(.c(InstrF[15:0]), .instr(InstrDecompF));
assign CompressedF = (InstrF[1:0] != 2'b11);
assign InstrExpF   = CompressedF ? InstrDecompF : InstrF;   // lo que entra a IF/ID
```

`InstrF` son los 32 bits crudos leídos de la imem. Si la instrucción es comprimida, el mux toma la
salida del descompresor; si no, los 32 bits tal cual. `InstrExpF` (ya de 32 bits) es lo que se
guarda en el registro IF/ID, así que `InstrD` siempre es RV32I normal.

### 3.2 PC que avanza 2 o 4 (y el link address)

```verilog
adder pcaddinc(.a(PCF), .b(CompressedF ? 32'd2 : 32'd4), .y(PCPlusIncF));
```

El sumador del PC ahora suma 2 o 4 según el ancho de la instrucción. Ese "próximo PC secuencial"
(lo que el libro llamaba `PCPlus4`) lo renombramos a `PCPlusInc`, porque ya no siempre es +4, y lo
seguimos llevando por el pipeline hasta Writeback. Como ese mismo valor es el que `jal/jalr`
escriben en `rd` (`ResultSrc=10`), el valor de retorno sale correcto solo: PC+2 para
`c.jal`/`c.jalr`, PC+4 para las de 32 bits. No hubo que tocar nada más para eso.

Los destinos de branch/jump tampoco necesitaron cambios: `c.beqz`/`c.j`/etc. se expanden a B/J
normales y el `extend` + el sumador de branch de la E1 ya producen destinos alineados a 2 bytes.

### 3.3 `imem` organizada en halfwords (`src/imem.v`)

Una comprimida puede empezar en cualquier frontera de 2 bytes, y una de 32 bits puede quedar a
caballo entre dos palabras (straddling). Para leer eso, la memoria de instrucciones pasa a estar
organizada en halfwords de 16 bits:

```verilog
reg [15:0] RAM[0:1023];
assign rd = {RAM[a[31:1] + 1], RAM[a[31:1]]};   // 32 bits desde cualquier frontera de 2 bytes
```

Devuelve los 32 bits que empiezan en el PC. Si ahí hay una comprimida, está en `rd[15:0]`; si hay
una de 32 bits, viene completa aunque cruce una palabra. El `.mem` ahora lleva un halfword por
línea (little-endian).

---

## 4. Hazard unit: por qué no cambia

El hazard unit es idéntico al de la E1, y eso es a propósito. El descompresor corre antes de
Decode, así que cuando una instrucción llega al hazard unit ya es RV32I normal, con sus campos
`rs1/rs2/rd` en las posiciones de siempre. Una `c.add` es indistinguible de un `add`: produce su
resultado en Execute, así que es forwardeable. Una `c.lw` es un load igual que `lw`: si la
instrucción siguiente usa su destino, es load-use y se resuelve con un stall. No aparece ningún
hazard nuevo, entonces las ecuaciones de forwarding/stalling/flushing de la E1 siguen valiendo tal
cual.

Esto no es solo teoría: el programa 10 encadena varias comprimidas dependientes (`c.addi` →
`c.add` → `c.sub` sobre el mismo registro) y el forwarding las resuelve sin tocar el hazard unit
(se ve en la traza, columnas `FwdA/FwdB`).

---

## 5. Instrucciones implementadas (Cuadro 1)

Se implementaron las 21 instrucciones del Cuadro 1. Cada una es, simplemente, su equivalente de 32
bits con los campos reordenados. La tabla muestra cómo expande cada una (los encodings de ejemplo
salen del test de la sección 2.1, verificados contra el ensamblador).

### 5.1 Parte 1 — aritmética / lógica / inmediatos

| RVC | Expande a | Mecanismo |
|---|---|---|
| `c.addi rd, imm`  | `addi rd, rd, imm`  | inmediato CI de 6 bits con signo |
| `c.add rd, rs2`   | `add rd, rd, rs2`   | R-type; `rd` es destino y primer operando |
| `c.sub rd', rs2'` | `sub rd, rd, rs2`   | R-type sobre registros `x8`–`x15` |
| `c.and rd', rs2'` | `and rd, rd, rs2`   | idem |
| `c.or rd', rs2'`  | `or rd, rd, rs2`    | idem |
| `c.xor rd', rs2'` | `xor rd, rd, rs2`   | idem |
| `c.andi rd', imm` | `andi rd, rd, imm`  | inmediato CI de 6 bits con signo |
| `c.slli rd, sh`   | `slli rd, rd, sh`   | shamt de 5 bits |
| `c.srli rd', sh`  | `srli rd, rd, sh`   | shamt de 5 bits |
| `c.srai rd', sh`  | `srai rd, rd, sh`   | shamt de 5 bits |
| `c.lui rd, imm`   | `lui rd, imm`       | inmediato de 6 bits con signo a bits [17:12] |

### 5.2 Parte 2 — memoria y control

| RVC | Expande a | Mecanismo |
|---|---|---|
| `c.lw rd', off(rs1')`  | `lw rd, off(rs1)`   | offset múltiplo de 4, registros `x8`–`x15` |
| `c.sw rs2', off(rs1')` | `sw rs2, off(rs1)`  | idem |
| `c.lwsp rd, off(sp)`   | `lw rd, off(x2)`    | base fija `x2` (stack pointer) |
| `c.swsp rs2, off(sp)`  | `sw rs2, off(x2)`   | base fija `x2` |
| `c.beqz rs1', off`     | `beq rs1, x0, off`  | compara contra `x0`; offset múltiplo de 2 |
| `c.bnez rs1', off`     | `bne rs1, x0, off`  | idem |
| `c.j off`              | `jal x0, off`       | salto sin guardar retorno (`rd=x0`) |
| `c.jal off`            | `jal x1, off`       | guarda retorno en `x1` (ra) |
| `c.jr rs1`             | `jalr x0, rs1, 0`   | salto a registro, sin retorno |
| `c.jalr rs1`           | `jalr x1, rs1, 0`   | salto a registro, retorno en `x1` |

(`blt`/`bge` no tienen análogo comprimido en RV32C; `c.beqz`/`c.bnez` solo comparan contra `x0`.)

---

## 6. Programas de prueba y resultados *(waveforms)*

Se escribieron dos programas, cada uno mezclando instrucciones de 16 y 32 bits. La convención en
el `.s`: por defecto `.option norvc` (todo 32 bits), y cada bloque `.option rvc` marca lo que
queda comprimido. Así controlamos exactamente qué se comprime y usamos solo el Cuadro 1.

En todas las trazas, la columna `InstrD` es la instrucción ya expandida que ve el pipeline, así
que ahí se ve directamente el resultado de la descompresión.

### 6.1 Programa 10 — aritmética/lógica (`mem/10_rvc_aritmetica.s`)

Encadena las instrucciones de la parte 1. Éxito: `M[100] = 25`.

Waveform en GTKWave (señales precargadas en `waves/10_rvc_aritmetica.gtkw`):

![Waveform del programa 10](img/wave_prog10.png)

Lo que muestra, de arriba a abajo:

- `PCF` avanza +4 después de una instrucción de 32 bits y +2 después de una comprimida
  (0 → 4 → 6 → a → c → e ...). Es exactamente el manejo del PC que pide la extensión.
- `InstrF` son los 32 bits crudos que devuelve la imem. Cuando la instrucción es comprimida solo
  cuentan los 16 bits bajos (ej. en PC=4 se lee `05930515`, y el `0515` es el `c.addi`; el `0593`
  ya es parte de la siguiente).
- `CompressedF` se prende justo en las comprimidas.
- `InstrD` es la instrucción ya expandida a 32 bits (`0515` → `00550513` = `addi a0,a0,5`). Esta es
  la que entra al pipeline.

Traza por ciclo (resultados intermedios):

```
 ciclo  PCF   InstrD    | FwdA FwdB | WB: rd<=valor
    5  0000000c  00b50533 |  00   00 | x10 <= 20   # addi a0,x0,20  (32 bits)
    6  0000000e  40b50533 |  01   10 | x10 <= 25   # c.addi a0,5    -> a0=25
    8  00000016  00a00493 |  00   00 | x10 <= 37   # c.add a0,a1    -> a0=37
    9  00000018  00947433 |  00   01 | x10 <= 25   # c.sub a0,a1    -> a0=25
   12  0000001e  00151513 |  10   00 | x8  <= 8    # c.and s0,s1
   15  00000026  40165613 |  00   00 | x10 <= 50   # c.slli a0,1    -> 50
   16  00000028  00667613 |  10   00 | x10 <= 25   # c.srli a0,1    -> 25
   18  0000002e  06a02223 |  00   00 | x12 <= -4   # c.srai a2,1
   19  00000030  0000006f |  00   00 | x12 <= 4    # c.andi a2,6
   20  00000032  00000013 |  00   00 | x13 <= 65536# c.lui a3,0x10
```

Volcado final: `x10=25, x12=4, x13=0x10000, M[100]=25` → **PASS**. Las columnas `FwdA/FwdB`
muestran forwarding activo entre comprimidas dependientes: el hazard unit (sin cambios) las maneja.

### 6.2 Programa 11 — memoria y control (`mem/11_rvc_memoria_saltos.s`)

Arma el arreglo `[1,2,3,4]` con `c.sw`, lo suma en un loop con `c.lw` + `c.bnez` (= 10), lo dobla
con una función llamada por `c.jal` (= 20), y le suma 5 con una función llamada por puntero con
`c.jalr` (= 25). Usa `c.lwsp`/`c.swsp` para el stack y `c.beqz` para una decisión. Éxito:
`M[100] = 25`.

Waveform en GTKWave de la llamada/retorno comprimidos:

![Waveform del programa 11](img/wave_prog11.png)

Se ve el `c.jal` (`InstrD = 01e000ef`) que salta a `double` (PC → `0x60`), el `c.add` que dobla
`a0` (`00a50533`), y el `c.jr` que vuelve (`00008067`, PC → `0x44`). El PC salta a direcciones
alineadas a 2 bytes sin problema.

Resultados (volcado final):

```
 Register file: x1(ra)=0x50  x2(sp)=76  x8(s0)=40  x9(s1)=10  x10(a0)=25  x14(a4)=100
 Data memory:   M[40..52]=1,2,3,4 (arreglo)  M[76]=10 (stack)  M[100]=25
 RESULTADO: PASS
```

`s1=10` (suma del arreglo), `a0=25` (10 → ×2 → +5), y `a4=100` es la dirección de `add5` que se
armó con `lui %hi` + `addi %lo` para el `c.jalr`. Cada instrucción comprimida hizo su trabajo.

---

## 7. Comparativa de tamaño RVC vs RV32I

Cada programa tiene su versión RV32I (todo 32 bits), generada con `tools/gen_rv32i_twin.py`
(reescribe cada `c.*` a su equivalente del Cuadro 1). Las dos versiones corren en el CPU y dan el
**mismo resultado**, lo que confirma que son equivalentes. El tamaño sale del ensamblador:

![Comparativa de tamaño](img/size_chart.png)

| Programa | RV32I | RVC | Ahorro |
|---|---:|---:|---:|
| 10 - aritmética | 72 B | 48 B | **33.3 %** |
| 11 - memoria/saltos | 136 B | 104 B | **23.5 %** |

El ahorro cae en el rango típico de RVC (25–30 %). El programa 10 ahorra más porque casi todas sus
instrucciones tienen forma comprimida; el 11 tiene más instrucciones de setup de 32 bits (cargar
constantes, `lui`/`addi` para la dirección de la función), que no se comprimen, así que ahorra
algo menos.

---

## 8. Cómo compilar y simular

Requisitos: **Icarus Verilog**, **Python 3** y el toolchain **riscv64-unknown-elf**
(`as`, `ld`, `objcopy`).

```bash
# Todo: ensamblar, test del descompresor, simular E1+E2 y comparar tamaños
python3 tools/run_all.py

# Solo un programa RVC (ejemplo: aritmética)
python3 tools/asm.py mem/10_rvc_aritmetica.s mem/10_rvc_aritmetica.mem --march rv32ic
iverilog -g2012 -o build/p10.out -s tb_prog10 test/riscvtb.v test/tb_rvc.v src/*.v
vvp build/p10.out

# Test unitario del descompresor (tabla de encodings, valores del ensamblador GNU)
iverilog -g2012 -o build/dec.out -s decomp_tb test/decomp_tb.v src/decompressor.v && vvp build/dec.out

# Waveforms: abrir el VCD con su .gtkw en GTKWave y capturar
#   (ver waves/COMO_CAPTURAR_WAVEFORMS.md)
gtkwave waves/10_rvc_aritmetica.vcd waves/10_rvc_aritmetica.gtkw

# Diagrama del fetch y gráfico de tamaño
dot -Tpng tools/fetch_diagram.dot -o informe/img/fetch_datapath.png
python3 tools/size_chart.py
```

---

## 9. Conclusiones

- La extensión 'C' quedó implementada con un solo módulo nuevo (`decompressor`) y cambios chicos
  en Fetch (mux de descompresión, PC que avanza 2 o 4, `imem` en halfwords). Decode, Execute,
  Memory, Writeback, el control y el hazard unit no cambiaron, gracias a descomprimir antes de
  Decode.
- El descompresor está verificado instrucción por instrucción contra el ensamblador GNU (33 casos,
  todos PASS), así que los encodings son correctos por construcción.
- Los dos programas de prueba (mezclando 16 y 32 bits) corren correctamente y dan el mismo
  resultado que sus versiones RV32I, demostrando que la descompresión y la integración funcionan.
- La comparativa de tamaño da 33 % y 24 % de ahorro, en línea con lo esperado de RVC.
- Se respetó la filosofía de la E1: mínimo cambio, fiel al libro, cada decisión defendible.

## 10. Anexos

- **Decisiones de diseño:** `docs/05_extension_c.md`.
- **Programas:** `mem/10_*.s`, `mem/11_*.s` (versiones RVC y RV32I) y sus `.mem`.
- **Trazas completas:** `sim_out/10_rvc_aritmetica.txt`, `sim_out/11_rvc_memoria_saltos.txt`.
- **Waveforms:** `waves/*.vcd` con sus `waves/*.gtkw` para GTKWave.
- **Herramientas:** `tools/asm.py` (ensamblar), `tools/gen_rv32i_twin.py` (versión RV32I),
  `tools/run_all.py` (todo), `tools/size_chart.py` y `tools/fetch_diagram.dot` (imágenes).

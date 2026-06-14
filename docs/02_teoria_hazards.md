# 02 — Teoría del Hazard Unit (forwarding, stalling, flushing)

> Base: Harris & Harris, sección 7.5.3 (Figuras 7.52–7.61). Aquí están las **ecuaciones
> exactas** que implementaremos.

## 1. ¿Qué es un hazard?

En un pipeline hay varias instrucciones en vuelo a la vez. Un **hazard** ocurre cuando una
instrucción necesita un resultado de otra que **aún no ha terminado**. Hay dos clases:

- **Data hazard (RAW, read-after-write):** una instrucción intenta leer un registro que una
  instrucción anterior todavía no ha escrito en el register file.
- **Control hazard:** no se sabe qué instrucción buscar (fetch) porque la decisión de salto
  (branch/jump) aún no se ha tomado.

> Recordatorio del datapath: el register file **escribe en la primera mitad del ciclo (negedge)
> y se lee en la segunda mitad**. Por eso, si una instrucción escribe un registro y otra lo lee
> **3 instrucciones después o más**, no hay hazard (la escritura ya ocurrió). El problema son
> las dependencias a distancia **1 y 2**.

## 2. Ilustración del RAW hazard (Figura 7.52)

```
add s8, s4, s5   # escribe s8 en la 1ª mitad del ciclo 5
sub s2, s8, s3   # lee s8 en el ciclo 3  -> valor viejo (MAL)
or  s9, t6, s8   # lee s8 en el ciclo 4  -> valor viejo (MAL)
and s7, s8, t2   # lee s8 en la 2ª mitad del ciclo 5 -> valor correcto (OK)
```

La instrucción a distancia 1 (`sub`) y a distancia 2 (`or`) leen un valor obsoleto. La de
distancia 3 (`and`) ya lee bien gracias a la escritura en negedge.

## 3. Solución 1: FORWARDING (bypassing) — Figura 7.55

El resultado de `add` ya está calculado por la ALU al final del ciclo 3 (está en el registro
EX/MEM como `ALUResultM`). No hace falta esperar a que llegue al register file: se puede
**reenviar (forward)** directamente a la entrada de la ALU de la instrucción dependiente.

Se añaden **dos multiplexores de forwarding** delante de la ALU (uno para `SrcAE`, otro para
`SrcBE`) y el **Hazard Unit** los controla. Cada mux elige entre 3 fuentes:

| `ForwardAE` | Fuente de `SrcAE` |
|-------------|-------------------|
| `00` | `RD1E` (valor leído del register file en Decode) |
| `01` | `ResultW` (resultado en la etapa Writeback) |
| `10` | `ALUResultM` (resultado en la etapa Memory) |

**Lógica de forwarding** (para `SrcAE`; `ForwardBE` es idéntico pero con `Rs2E`):

```
if      ((Rs1E == RdM) & RegWriteM & (Rs1E != 0))  ForwardAE = 10   // desde Memory
else if ((Rs1E == RdW) & RegWriteW & (Rs1E != 0))  ForwardAE = 01   // desde Writeback
else                                               ForwardAE = 00   // sin forwarding
```

Reglas que codifica esa lógica:
- Solo se reenvía si la etapa fuente **va a escribir** un registro (`RegWriteM`/`RegWriteW`);
  así, instrucciones como `sw`/`beq` que no escriben no contaminan.
- El registro fuente debe coincidir con el destino (`Rs1E == RdM/RdW`).
- **`x0` nunca se reenvía** (`Rs1E != 0`), porque x0 está cableado a 0.
- **Prioridad a Memory sobre Writeback:** si ambas etapas coinciden, Memory tiene la
  instrucción más reciente, así que gana.

## 4. Solución 2: STALLING — Figura 7.57/7.58

El forwarding resuelve los RAW cuando el dato se produce en la etapa Execute. Pero el **`lw`**
no termina de leer la memoria hasta el final de la etapa **Memory**, por lo que su resultado no
puede reenviarse a tiempo a la instrucción inmediatamente siguiente. Esto se llama
**load-use hazard** (latencia de dos ciclos del `lw`).

```
lw  s7, 40(s5)   # el dato llega al final del ciclo 4
and s8, s7, t3   # necesita s7 al comienzo del ciclo 4  -> imposible con forwarding
```

La solución es **stall** (congelar) el pipeline un ciclo, hasta que el dato pueda reenviarse
desde Writeback.

**Cómo se hace un stall:**
- Se **deshabilitan** (mantienen su valor) los registros PC e IF/ID → `StallF`, `StallD` (pines
  `EN`).
- Se **limpia** (flush → bubble) el registro ID/EX → `FlushE` (pin `CLR`), poniendo a 0 las
  señales de control de Execute para que la "burbuja" no cambie ningún estado.

**Condición de stall (load-use):**
```
lwStall = ResultSrcE0 & ((Rs1D == RdE) | (Rs2D == RdE))
StallF  = lwStall
StallD  = lwStall
```
- `ResultSrcE0` = bit 0 de `ResultSrcE`; vale 1 cuando la instrucción en Execute es un `lw`
  (su resultado viene de memoria).
- `(Rs1D == RdE) | (Rs2D == RdE)`: la instrucción en Decode usa el registro que el `lw` va a
  cargar.

## 5. Solución 3: FLUSHING (control hazards) — Figura 7.59/7.60

El branch decide si se toma en la etapa **Execute** (`PCSrcE`). Para entonces, ya se han hecho
fetch de las **dos** instrucciones siguientes (en Fetch y Decode). Si el branch se toma, esas
dos instrucciones no debían ejecutarse y hay que **descartarlas (flush)**.

Estrategia: **predict not-taken**. Se sigue ejecutando secuencialmente; si resulta que el
branch se toma (o es un jump), se limpian los registros IF/ID y ID/EX (pines `CLR`),
convirtiendo esas dos instrucciones en burbujas. Es el *branch misprediction penalty* (2 ciclos).

**Ecuaciones de flush:**
```
FlushD = PCSrcE
FlushE = lwStall | PCSrcE
```
- `FlushD = PCSrcE`: si el salto se toma, se descarta la instrucción en Decode.
- `FlushE = lwStall | PCSrcE`: el registro ID/EX se limpia por dos motivos distintos — para
  introducir la burbuja del stall del `lw`, o para descartar la instrucción al tomar un salto.

## 6. Resumen del Hazard Unit (Figura 7.61)

**Entradas:** `Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW, RegWriteM, RegWriteW, ResultSrcE[0],
PCSrcE`.
**Salidas:** `ForwardAE, ForwardBE, StallF, StallD, FlushD, FlushE`.

```
// Forwarding
ForwardAE = (Rs1E==RdM & RegWriteM & Rs1E!=0) ? 10 :
            (Rs1E==RdW & RegWriteW & Rs1E!=0) ? 01 : 00
ForwardBE = (Rs2E==RdM & RegWriteM & Rs2E!=0) ? 10 :
            (Rs2E==RdW & RegWriteW & Rs2E!=0) ? 01 : 00

// Stall (load-use)
lwStall = ResultSrcE0 & ((Rs1D==RdE) | (Rs2D==RdE))
StallF  = lwStall
StallD  = lwStall

// Flush
FlushD  = PCSrcE
FlushE  = lwStall | PCSrcE
```

## 7. Cómo lo demuestran los programas de prueba (para el informe)

- **Forwarding (programa 2):** dos instrucciones ALU dependientes consecutivas (distancia 1 y
  2). Sin hazard unit se obtiene un valor viejo; con forwarding, correcto y **sin** perder ciclos.
- **Stalling (programa 3):** un `lw` seguido inmediatamente por una instrucción que usa el
  dato. Sin hazard unit el resultado es erróneo; con stall se inserta **una burbuja** y luego se
  reenvía desde Writeback.
- **Flushing (programa 4):** un branch tomado (o un jump) seguido de instrucciones que **no**
  deben ejecutarse. Sin flush, esas instrucciones corrompen el estado; con flush se convierten
  en burbujas.

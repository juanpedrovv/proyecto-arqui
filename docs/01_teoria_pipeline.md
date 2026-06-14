# 01 — Teoría del procesador pipelined (datapath y control)

> Base: Harris & Harris, *Digital Design and Computer Architecture, RISC-V Edition*,
> sección 7.5 (Figuras 7.47–7.51). Este documento explica el procesador pipelined base **sin**
> hazard unit; los hazards se tratan en `02`.

## 1. Idea del pipelining

El procesador *single-cycle* ejecuta una instrucción completa por ciclo: en un mismo ciclo se
hace fetch, lectura de registros, ALU, acceso a memoria y escritura al register file. El ciclo
debe durar lo que tarda el **camino más largo** (la suma de todas esas etapas), por lo que el
reloj es lento.

El *pipelining* divide ese camino en **5 etapas** separadas por **registros de pipeline**. Así
pueden ejecutarse 5 instrucciones simultáneamente, una en cada etapa. Cada etapa hace solo
~1/5 del trabajo, de modo que el reloj puede ser ~5× más rápido. La **latencia** de una
instrucción individual no mejora (incluso empeora un poco por el *overhead* de los registros),
pero el **throughput** ideal sube a **1 instrucción por ciclo** (CPI = 1). Como un procesador
ejecuta miles de millones de instrucciones, el throughput es lo que importa.

## 2. Las 5 etapas

| # | Etapa | Sufijo | Qué hace |
|---|-------|--------|----------|
| 1 | **Fetch** (IF) | `F` | Genera el PC y lee la instrucción de la *instruction memory*. |
| 2 | **Decode** (ID) | `D` | Lee operandos del *register file*, extiende el inmediato y genera señales de control. |
| 3 | **Execute** (EX) | `E` | Calcula con la ALU y resuelve los branches. |
| 4 | **Memory** (MEM) | `M` | Lee o escribe la *data memory*. |
| 5 | **Writeback** (WB) | `W` | Escribe el resultado al *register file*. |

Cada señal lleva un sufijo `F/D/E/M/W` que indica en qué etapa reside (p. ej. `InstrD`,
`ALUResultM`, `ResultW`).

## 3. Construcción del datapath pipelined (Figura 7.49 → 7.50)

El datapath pipelined se obtiene **cortando** el datapath single-cycle en 5 trozos e
insertando 4 registros de pipeline:

```
   IF/ID        ID/EX        EX/MEM       MEM/WB
[Fetch] -|- [Decode] -|- [Execute] -|- [Memory] -|- [Writeback]
```

### Detalle crítico: el register file (Figura 7.49(b), corrección de 7.50)

- El register file se **lee en Decode** pero se **escribe en Writeback**. Por eso, aunque se
  dibuja en la etapa Decode, su dirección de escritura (`Rd`) y su dato (`Result`) provienen
  de la etapa Writeback.
- **Error a evitar (Fig. 7.49b):** el dato de escritura `ResultW` es de Writeback, pero si la
  dirección `Rd` se tomara de Decode (`RdD`), se escribiría al registro equivocado (el de la
  instrucción que va 3 etapas por delante). **Solución (Fig. 7.50):** se *pipelinea* `Rd` por
  las etapas E, M y W (`RdE → RdM → RdW`), de modo que `RdW` y `ResultW` llegan juntos al
  register file. **Regla general: todas las señales de una instrucción deben avanzar juntas por
  el pipeline.**
- El register file **escribe en el flanco de bajada (negedge)** del reloj: escribe en la
  primera mitad del ciclo y se lee en la segunda mitad. Esto permite que una instrucción
  escriba un registro y otra lo lea **en el mismo ciclo** (resuelve el hazard de distancia 3 sin
  hardware extra).

### Lógica del próximo PC

- `PCPlus4F = PCF + 4` (secuencial).
- `PCTargetE = PCE + ImmExtE` (destino de branch/jal; se calcula en Execute).
- `PCNextF = PCSrcE ? PCTargetE : PCPlus4F`. `PCSrcE` se decide en Execute (ver `02`).

## 4. Control pipelined (Figura 7.51)

El procesador pipelined usa **exactamente la misma unidad de control** que el single-cycle: la
unidad examina `op` (Instr[6:0]), `funct3` (Instr[14:12]) y `funct7b5` (Instr[30]) en la etapa
**Decode** y produce las señales de control. Esas señales se **pipelinean** junto con los datos
para mantenerse sincronizadas con su instrucción.

La unidad de control se divide en dos (igual que en el single-cycle, Fig. 7.16):

- **Main Decoder:** a partir de `op` produce `RegWrite`, `ImmSrc`, `ALUSrc`, `MemWrite`,
  `ResultSrc`, `Branch`, `Jump` y la señal interna `ALUOp`.
- **ALU Decoder:** a partir de `ALUOp`, `funct3` y `{op5, funct7b5}` produce `ALUControl`.

### Señales de control (base del libro)

| Señal | Significado |
|-------|-------------|
| `RegWrite` | Habilita escritura al register file (en WB). |
| `ImmSrc` | Tipo de inmediato a extender (I/S/B/J/U). |
| `ALUSrc` | `SrcB` = register (0) o inmediato (1). |
| `MemWrite` | Habilita escritura a la data memory (en MEM). |
| `ResultSrc` | Qué vuelve al register file: ALUResult / ReadData / PC+4. |
| `Branch` | La instrucción es un branch. |
| `Jump` | La instrucción es un jump (jal/jalr). |
| `ALUControl` | Operación de la ALU. |

### Cuál señal vive en cada etapa

- **Decode:** `ImmSrc` (lo usa el `extend`).
- **Execute:** `ALUControl`, `ALUSrc`, `Branch`, `Jump`, `funct3` (para el branch) → se
  computa `PCSrcE`.
- **Memory:** `MemWrite`, `ResultSrc`.
- **Writeback:** `RegWrite`, `ResultSrc`.

`RegWrite` debe llegar pipelineado hasta Writeback antes de realimentar al register file (igual
que `Rd`).

## 5. Registros de pipeline (resumen)

| Registro | Contenido principal | Capacidades especiales |
|----------|---------------------|------------------------|
| PC | `PCF` | `EN` (para stall) |
| IF/ID | `InstrD`, `PCD`, `PCPlus4D` | `EN` (stall) + `CLR` (flush) |
| ID/EX | control E + `RD1E`,`RD2E`,`PCE`,`Rs1E`,`Rs2E`,`RdE`,`ImmExtE`,`PCPlus4E` | `CLR` (flush/bubble) |
| EX/MEM | control M + `ALUResultM`,`WriteDataM`,`RdM`,`PCPlus4M` | — |
| MEM/WB | control W + `ALUResultW`,`ReadDataW`,`RdW`,`PCPlus4W` | — |

Las capacidades `EN`/`CLR` solo se necesitan por los hazards (ver `02`). Sin hazards, todos los
registros serían `flopr` sencillos.

## 6. Rendimiento (idea, para el informe)

- CPI ideal = 1 (una instrucción nueva entra cada ciclo).
- Stalls y flushes añaden 1–2 ciclos perdidos ocasionalmente, así que el CPI real es algo > 1.
- La frecuencia sube respecto al single-cycle porque cada etapa es más corta, pero no llega a
  ×5 por el *overhead* de secuenciamiento (clk-to-Q + setup de cada registro) y por el
  desbalance entre etapas (la etapa Execute, con la resolución de branch, es la más lenta).

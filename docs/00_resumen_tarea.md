# E1 — Resumen de la tarea y entregables

> Documento de trabajo. Recoge **qué** hay que entregar para la Entrega 1 (E1) y sirve de
> checklist. La teoría y las decisiones de diseño están en los documentos `01`–`04`.

## Contexto del proyecto

El proyecto completo (Proyecto 2) consiste en implementar la **extensión 'A' (atómica)** de
RISC-V sobre un procesador *pipelined*. Se entrega en tres partes:

| Entrega | Contenido | Puntos |
|---------|-----------|--------|
| **E1** | **Procesador pipelined base** (5 etapas) + hazard unit | 5 |
| E2 | Primera parte de instrucciones atómicas | 4 |
| EF  | Instrucciones atómicas completas + informe final | 3 (+8 exposición) |

> **MUY IMPORTANTE:** la E1 **NO** implementa nada de la extensión 'A'. Solo el procesador
> pipelined base sobre el que después (E2/EF) se construirá la extensión atómica.

## Instrucciones a implementar en E1 (Cuadro 1 del enunciado)

| Tipo | Instrucciones |
|------|---------------|
| Load/Store | `lw`, `sw` |
| ALU inmediato (I-type) | `addi`, `slli`, `xori`, `srli`, `srai`, `ori`, `andi` |
| ALU registro (R-type) | `add`, `sub`, `sll`, `xor`, `srl`, `sra`, `or`, `and` |
| Upper immediate | `lui` |
| Branch | `beq`, `bne`, `blt`, `bge` |
| Jump | `jalr`, `jal` |

(Nótese que **no** se pide `slt`/`slti` como instrucción de usuario, pero sí se necesita una
comparación con signo internamente para `blt`/`bge`.)

## Entregables E1

### 1. Código Verilog
- Procesador pipelined de 5 etapas (IF, ID, EX, MEM, WB) funcionando.
- Hazard unit con **forwarding**, **stalling** y **flushing**.
- Testbenches que muestren el flujo de señales del pipeline.

### 2. Programas `.mem`
- **Programa (1):** test de ISA **sin dependencias** (ejercita las instrucciones del Cuadro 1).
- **Programa (2):** test de **forwarding**.
- **Programa (3):** test de **stalling** (dependencia load-use).
- **Programa (4):** test de **flushing** (branch tomado / jump).

### 3. Informe (estructura puntuada)
- (0.5) Resumen de teoría de pipeline: datapath y control.
- (1.0) Implementación de instrucciones (Cuadro 1): descripción de cambios al código + diagrama de datapath final.
- (1.0) Programa ISA sin dependencias: waveform + resultados intermedios que demuestren correctitud.
- (0.5) Resumen de teoría de hazard unit + mostrar que **sin** hazard unit los programas (2,3,4) fallan.
- (1.0) Implementación del hazard unit: descripción de cambios + diagrama.
- (1.0) Programas de prueba (2,3,4): waveforms + explicación de cómo el hazard unit resuelve cada conflicto.

## Estrategia de trabajo (orden)

1. **Entendimiento + documentación** (docs `01`–`04`).  ← fase actual
2. **Implementación Verilog** del pipeline base (partiendo de los building blocks del libro).
3. **Programas `.mem` + testbenches**.
4. **Simulación** (Icarus Verilog) + captura de waveforms (VCD).
5. **Informe** (reutilizando los docs `01`–`04` + resultados de simulación).

## Principio rector

> El profesor advierte: la tarea **no es complicada**; los agentes de IA tienden a
> sobre-complicar el código y eso se detecta. **Mantener el código simple, modular y fiel al
> estilo del libro de Harris & Harris.** Cada decisión debe ser justificable y defendible en
> la exposición.

# Proyecto 2 — Parte 1 (E1): Procesador RISC-V con pipeline

Procesador RISC-V con pipeline de 5 etapas (IF / ID / EX / MEM / WB) y su hazard unit
(forwarding, stalling y flushing), escrito en Verilog. Es la base sobre la que en E2/EF se
construirá la extensión 'A' (atómica). **Esta entrega (E1) NO incluye la extensión 'A'.**

El diseño sigue el libro de Harris & Harris, *Digital Design and Computer Architecture
(RISC-V Edition)*, capítulo 7.5 (Figura 7.61).

## Qué hay en cada carpeta

```
src/        Código fuente del procesador. Un módulo por archivo .v (Verilog plano).
test/       Testbench de simulación.
mem/        Programas de prueba (ensamblador .s + código máquina .mem).
docs/       Documentos de entendimiento y decisiones de diseño.
informe/    El informe de la entrega (LaTeX, PDF y versión de trabajo).
tools/      Scripts: el ensamblador y el que corre todas las pruebas.
waves/      Waveforms para GTKWave.
sim_out/    Salida de texto de cada simulación (traza por ciclo).
fuentes/    Material de referencia: el enunciado y el libro (con sus figuras), en fuentes/libro/.
build/      Binarios compilados por Icarus Verilog (se genera solo; git lo ignora).
.vscode/    Configuración para compilar el informe LaTeX desde VSCode.
```

Detalle de cada carpeta:

- **`src/`** — el procesador, un módulo por archivo (mismo estilo que el ejemplo de clase):
  - `riscvpipelined.v` — el procesador completo; instancia `controller`, `datapath` y `hazard`.
  - `controller.v`, `maindec.v`, `aludec.v` — la lógica de control.
  - `datapath.v`, `alu.v`, `regfile.v`, `extend.v`, `adder.v` — el camino de datos y sus bloques.
  - `hazard.v` — la hazard unit (forwarding, stalling, flushing).
  - `mux2.v`, `mux3.v`, `flopr.v`, `flopenr.v`, `floprc.v`, `flopenrc.v` — multiplexores y
    flip-flops (con enable y clear para los registros del pipeline).
  - `top.v`, `imem.v`, `dmem.v` — el top-level y las memorias de instrucciones y de datos.
- **`test/`** — `riscvtb.v`: un testbench parametrizado que imprime una traza por ciclo, vuelca
  el waveform y al final compara la memoria con el valor esperado (PASS / FAIL). Trae un módulo
  raíz por programa (`tb_prog1` a `tb_prog4`).
- **`mem/`** — los cuatro programas de prueba. De cada uno hay dos archivos: `.s` (ensamblador,
  el que se lee) y `.mem` (código máquina en hexadecimal, el que carga la simulación con
  `$readmemh`). Son: `01_isa_sin_deps`, `02_forwarding`, `03_stalling`, `04_flushing`.
- **`docs/`** — notas de diseño: `01_teoria_pipeline.md`, `02_teoria_hazards.md`,
  `03_isa_tabla1.md` (formatos y codificaciones) y `04_decisiones_diseno.md` (los cambios que se
  hicieron sobre el procesador del libro y por qué).
- **`informe/`** — el informe de la entrega:
  - `informe_E1.tex` — el informe en LaTeX (este es el entregable).
  - `informe_E1.pdf` — el informe ya compilado.
  - `informe_E1.md` — la misma idea en Markdown (versión de trabajo).
- **`tools/`** — `asm.ps1` (ensamblador propio del subconjunto del Cuadro 1), `run_all.ps1`
  (ensambla, compila y simula los 4 programas) y `valida*.s` / `valida*.mem` (programitas para
  comprobar que el ensamblador da los encodings correctos).
- **`waves/`** — un `.vcd` por programa (el waveform, se regenera al simular), su `.gtkw` (la
  sesión de GTKWave ya armada para abrirlo) y `COMO_CAPTURAR_WAVEFORMS.md` con los pasos para
  sacar las capturas del informe.
- **`sim_out/`** — la salida de texto de cada simulación, en dos versiones por programa:
  `progN_CON_hazard.txt` y `progN_SIN_hazard.txt`.
- **`fuentes/`** — material de referencia que no es código nuestro: el enunciado del proyecto
  (`Proyecto 2 Indicaciones Generales.pdf`, `Proyecto2_1.pdf`) y, en `fuentes/libro/`, el extracto
  del libro de Harris & Harris con sus figuras y ejemplos HDL (`fuentes/libro/Figures/`). El
  informe usa `fuentes/libro/Figures/figure7_61.png` como diagrama del datapath.

## Requisitos

- **Icarus Verilog 12** (incluye GTKWave), instalado en `C:\iverilog\` — para simular.
- **PowerShell 7** (`pwsh`) — para el ensamblador y los scripts.
- *(Opcional)* **MiKTeX** o **Overleaf** — solo si quieres recompilar el informe en LaTeX.

## Cómo correr las pruebas

```powershell
# Ensambla, compila y simula los 4 programas (CON y SIN hazard unit) de una sola vez:
pwsh tools/run_all.ps1
```

Deja las trazas en `sim_out/` y los waveforms en `waves/`. La salida esperada:

```
prog1 (ISA sin deps)  CON: PASS   SIN: PASS   <- no depende del hazard unit
prog2 (forwarding)    CON: PASS   SIN: FAIL
prog3 (stalling)      CON: PASS   SIN: FAIL
prog4 (flushing)      CON: PASS   SIN: FAIL
```

Que los programas 2, 3 y 4 fallen **sin** la hazard unit es a propósito: demuestra que la unidad
es la que los hace funcionar.

### Simular un solo programa

```powershell
$env:Path = "C:\iverilog\bin;" + $env:Path
$srcs = (Get-ChildItem src/*.v).FullName
# CON hazard unit:
iverilog -g2012 -o build/p2.out -s tb_prog2 test/riscvtb.v $srcs
vvp build/p2.out
# SIN hazard unit: agregar -DNO_HAZARD a la línea de iverilog.
```

Módulos raíz: `tb_prog1` (ISA), `tb_prog2` (forwarding), `tb_prog3` (stalling), `tb_prog4` (flushing).

### Ver un waveform

```powershell
& "C:\iverilog\gtkwave\bin\gtkwave.exe" waves/02_forwarding.vcd waves/02_forwarding.gtkw
```

### Ensamblar un programa a mano

```powershell
pwsh tools/asm.ps1 -in mem/02_forwarding.s -out mem/02_forwarding.mem
```

## Cómo compilar el informe

Con MiKTeX instalado (dos pasadas, por el índice):

```powershell
pdflatex --enable-installer -interaction=nonstopmode -output-directory=informe informe/informe_E1.tex
pdflatex --enable-installer -interaction=nonstopmode -output-directory=informe informe/informe_E1.tex
```

Desde VSCode, con la extensión *LaTeX Workshop*, basta `Ctrl+Alt+B` (la receta ya está
configurada en `.vscode/settings.json` para usar `pdflatex`). O subir `informe_E1.tex` y
`fuentes/libro/Figures/figure7_61.png` a Overleaf.

## Instrucciones implementadas (Cuadro 1)

`lw, sw, addi, slli, xori, srli, srai, ori, andi, add, sub, sll, xor, srl, sra, or, and, lui,
beq, bne, blt, bge, jalr, jal`.

## Notas

- El procesador parte de los bloques del libro (Harris & Harris, RISC-V Edition, §7.5, Fig. 7.61).
  Los cinco cambios que hicimos para cubrir el Cuadro 1 (ALU de 4 bits, inmediato U-type, branches
  bne/blt/bge, jalr y la fila de `lui`) están explicados en `docs/04_decisiones_diseno.md` y en el
  informe.
- La compilación es limpia salvo dos avisos cosméticos de `$readmemh` ("not enough words"),
  inofensivos: la memoria de instrucciones arranca en 0 y luego carga el programa, así que las
  posiciones que no se usan quedan como NOP.

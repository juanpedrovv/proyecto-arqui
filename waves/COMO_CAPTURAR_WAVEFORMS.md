# Cómo capturar los waveforms para el informe

Las trazas por ciclo en `sim_out/` ya contienen toda la información del waveform de forma
legible (y están en el informe). Para incluir **capturas visuales** del waveform:

## 1. Abrir en GTKWave

```powershell
& "C:\iverilog\gtkwave\bin\gtkwave.exe" waves\02_forwarding.vcd waves\02_forwarding.gtkw
```

El archivo `.gtkw` ya precarga las señales clave:

- `clk`
- `PCF[31:0]` — program counter (Fetch)
- `InstrD[31:0]` — instrucción en Decode
- `StallF`, `FlushD`, `FlushE` — control de stall/flush
- `PCSrcE` — salto tomado
- `ForwardAE[1:0]`, `ForwardBE[1:0]` — control de forwarding
- `RdW[4:0]`, `ResultW[31:0]` — escritura al register file

Si las señales no cargan automáticamente, agréguelas desde el árbol SST navegando a
`tb_progN → t → dut → rvpipe` (y `rvpipe → dp` para `ResultW`).

## 2. Ajustar la vista

- Menú **View → Zoom → Zoom Best Fit** (o `Ctrl+Shift+F`).
- Para buses, click derecho sobre la señal → **Data Format → Hexadecimal**.
- Conviene mostrar solo los primeros ~12–15 ciclos (donde ocurre el hazard).

## 3. Exportar la imagen

- **File → Grab To File** (o **Print to File**) → PNG, o
- simplemente una captura de pantalla (`Win+Shift+S`).

## Qué señalar en cada waveform (para el informe)

| Programa | Señal clave a resaltar | Momento |
|----------|------------------------|---------|
| 02 forwarding | `ForwardAE`/`ForwardBE` = `10`/`01` | ciclos 4–8 |
| 03 stalling | `StallF`/`FlushE` = 1 (burbuja) y luego `ForwardAE`=`01` | ciclos 8–10 |
| 04 flushing | `PCSrcE`=1 y `FlushD`/`FlushE`=1 en cada salto tomado | ciclos 7,10,13,16,19,22,26 |
| 01 ISA | `Stall`/`Fwd` = 0 todo el tiempo (sin dependencias) | todo |

## Parte 2 (E2): waveforms de la extensión 'C'

Para los programas con instrucciones comprimidas, los `.gtkw` precargan: `clk`, `PCF[31:0]`,
`InstrF[31:0]` (los 32 bits crudos de la imem), `CompressedF` (1 si la instrucción es de 16 bits)
e `InstrD[31:0]` (la instrucción ya expandida que entra al pipeline).

```powershell
& "C:\iverilog\gtkwave\bin\gtkwave.exe" waves\10_rvc_aritmetica.vcd waves\10_rvc_aritmetica.gtkw
```

| Programa | Qué resaltar | Momento |
|----------|--------------|---------|
| 10 RVC aritmética | `PCF` avanza +2 (comprimida) o +4 (32 bits); `InstrF` 16b → `InstrD` 32b | ciclos 2–13 |
| 11 RVC memoria/saltos | `c.jal`/`c.jr`: `PCF` salta a `0x60` y vuelve a `0x44` (alineado a 2 bytes) | ciclos 46–55 |

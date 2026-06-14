# run_all.ps1 - Ensambla, compila y simula los 4 programas CON y SIN hazard unit.
# Guarda las trazas en sim_out/ y los waveforms (VCD) en waves/ (version CON hazard).

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$env:Path = "C:\iverilog\bin;" + $env:Path
New-Item -ItemType Directory -Force build, sim_out, waves | Out-Null

$progs = @('01_isa_sin_deps','02_forwarding','03_stalling','04_flushing')
$tbs   = @('tb_prog1','tb_prog2','tb_prog3','tb_prog4')
$srcs  = (Get-ChildItem src/*.v).FullName

# 1) ensamblar
foreach ($p in $progs) {
  pwsh -NoProfile -File tools/asm.ps1 -in "mem/$p.s" -out "mem/$p.mem" | Out-Null
}

function FilterWarn($lines) {
  $lines | Where-Object { $_ -notmatch '\$readmemh' -and $_ -notmatch 'VCD info' }
}

for ($i = 0; $i -lt 4; $i++) {
  $tb = $tbs[$i]; $n = $i + 1
  # --- SIN hazard unit (primero, para que el VCD final sea el CON hazard) ---
  iverilog -g2012 -DNO_HAZARD -o "build/$tb`_nohaz.out" -s $tb test/riscvtb.v $srcs 2>&1 | Out-Null
  $out = vvp "build/$tb`_nohaz.out" 2>&1
  FilterWarn $out | Set-Content "sim_out/prog${n}_SIN_hazard.txt"
  # --- CON hazard unit ---
  iverilog -g2012 -o "build/$tb`_haz.out" -s $tb test/riscvtb.v $srcs 2>&1 | Out-Null
  $out = vvp "build/$tb`_haz.out" 2>&1
  FilterWarn $out | Set-Content "sim_out/prog${n}_CON_hazard.txt"
  Write-Host "Programa $n listo (sim_out/prog${n}_CON_hazard.txt, prog${n}_SIN_hazard.txt)"
}
Write-Host "`nResumen PASS/FAIL:"
Get-ChildItem sim_out/*.txt | ForEach-Object {
  $r = Select-String -Path $_.FullName -Pattern 'RESULTADO:' | ForEach-Object { $_.Line.Trim() }
  "{0,-30} {1}" -f $_.Name, $r
}

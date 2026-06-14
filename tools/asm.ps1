# asm.ps1 - Ensamblador minimo RISC-V (RV32I, subconjunto del Cuadro 1)
#
# Uso:   pwsh tools/asm.ps1 -in mem/01_isa_sin_deps.s -out mem/01_isa_sin_deps.mem
#
# Soporta: lw, sw, addi, slli, xori, srli, srai, ori, andi, add, sub, sll, xor,
#          srl, sra, or, and, lui, beq, bne, blt, bge, jalr, jal, nop.
# Etiquetas (label:) y referencias a etiquetas en branches/jal. Registros x0..x31.
# Inmediatos en decimal (con signo) o hex (0x...). Comentarios con '#'.
# Salida: un word hexadecimal de 8 digitos por linea (formato $readmemh).

param(
  [Parameter(Mandatory=$true)][string]$in,
  [Parameter(Mandatory=$true)][string]$out
)

function Reg([string]$r) {
  $r = $r.Trim().ToLower()
  if ($r -match '^x([0-9]+)$') { return [int]$Matches[1] }
  throw "Registro invalido: '$r'"
}

function Imm([string]$s) {
  $s = $s.Trim()
  if ($s -match '^-?0x[0-9a-fA-F]+$') {
    if ($s.StartsWith('-')) { return -[Convert]::ToInt64($s.Substring(1),16) }
    return [Convert]::ToInt64($s,16)
  }
  return [int64]$s
}

# --- Lectura y tokenizado ---
$rawLines = Get-Content $in
$insns = @()   # cada elemento: @{addr=..; op=..; args=@(..); line=..}
$labels = @{}
$addr = 0

foreach ($line in $rawLines) {
  $l = $line
  $hash = $l.IndexOf('#')
  if ($hash -ge 0) { $l = $l.Substring(0,$hash) }
  $l = $l.Trim()
  if ($l -eq '') { continue }
  # etiqueta(s) al inicio:  label:
  while ($l -match '^([A-Za-z_][A-Za-z0-9_]*)\s*:\s*(.*)$') {
    $labels[$Matches[1]] = $addr
    $l = $Matches[2].Trim()
    if ($l -eq '') { break }
  }
  if ($l -eq '') { continue }
  # instruccion
  $parts = $l -split '\s+', 2
  $op = $parts[0].ToLower()
  $argstr = if ($parts.Count -gt 1) { $parts[1] } else { '' }
  $args = @()
  if ($argstr -ne '') { $args = ($argstr -split ',') | ForEach-Object { $_.Trim() } }
  $insns += @{ addr = $addr; op = $op; args = $args; line = $line }
  $addr += 4
}

# --- Codificacion ---
function ToHex([int64]$word) {
  $u = [uint32]($word -band 0xFFFFFFFF)
  return ('{0:x8}' -f $u)
}

# parsea "imm(rs1)" -> @(imm, rs1)
function MemOperand([string]$s) {
  if ($s -match '^\s*(-?(0x)?[0-9a-fA-F]+)\s*\(\s*(x[0-9]+)\s*\)\s*$') {
    return @((Imm $Matches[1]), (Reg $Matches[3]))
  }
  throw "Operando de memoria invalido: '$s'"
}

$rtype = @{
  'add'=@('000','0000000'); 'sub'=@('000','0100000');
  'sll'=@('001','0000000'); 'xor'=@('100','0000000');
  'srl'=@('101','0000000'); 'sra'=@('101','0100000');
  'or' =@('110','0000000'); 'and'=@('111','0000000')
}
$itype_alu = @{ 'addi'='000'; 'xori'='100'; 'ori'='110'; 'andi'='111' }
$itype_sh  = @{ 'slli'=@('001','0000000'); 'srli'=@('101','0000000'); 'srai'=@('101','0100000') }
$btype     = @{ 'beq'='000'; 'bne'='001'; 'blt'='100'; 'bge'='101' }

$outLines = @()
foreach ($ins in $insns) {
  $op = $ins.op; $a = $ins.args; $pc = $ins.addr
  [int64]$w = 0

  if ($op -eq 'nop') {
    $w = 0x00000013   # addi x0,x0,0
  }
  elseif ($rtype.ContainsKey($op)) {
    $rd=Reg $a[0]; $rs1=Reg $a[1]; $rs2=Reg $a[2]
    $f3=[Convert]::ToInt32($rtype[$op][0],2); $f7=[Convert]::ToInt32($rtype[$op][1],2)
    $w = ($f7 -shl 25) -bor ($rs2 -shl 20) -bor ($rs1 -shl 15) -bor ($f3 -shl 12) -bor ($rd -shl 7) -bor 0x33
  }
  elseif ($itype_alu.ContainsKey($op)) {
    $rd=Reg $a[0]; $rs1=Reg $a[1]
    # el inmediato puede ser una etiqueta (se usa su direccion en bytes)
    if ($labels.ContainsKey($a[2])) { $imm = $labels[$a[2]] -band 0xFFF }
    else { $imm = (Imm $a[2]) -band 0xFFF }
    $f3=[Convert]::ToInt32($itype_alu[$op],2)
    $w = ($imm -shl 20) -bor ($rs1 -shl 15) -bor ($f3 -shl 12) -bor ($rd -shl 7) -bor 0x13
  }
  elseif ($itype_sh.ContainsKey($op)) {
    $rd=Reg $a[0]; $rs1=Reg $a[1]; $shamt=(Imm $a[2]) -band 0x1F
    $f3=[Convert]::ToInt32($itype_sh[$op][0],2); $f7=[Convert]::ToInt32($itype_sh[$op][1],2)
    $w = ($f7 -shl 25) -bor ($shamt -shl 20) -bor ($rs1 -shl 15) -bor ($f3 -shl 12) -bor ($rd -shl 7) -bor 0x13
  }
  elseif ($op -eq 'lw') {
    $rd=Reg $a[0]; $mo=MemOperand $a[1]; $imm=$mo[0] -band 0xFFF; $rs1=$mo[1]
    $w = ($imm -shl 20) -bor ($rs1 -shl 15) -bor (0x2 -shl 12) -bor ($rd -shl 7) -bor 0x03
  }
  elseif ($op -eq 'sw') {
    $rs2=Reg $a[0]; $mo=MemOperand $a[1]; $imm=$mo[0]; $rs1=$mo[1]
    $immL = $imm -band 0x1F; $immH = ($imm -shr 5) -band 0x7F
    $w = ($immH -shl 25) -bor ($rs2 -shl 20) -bor ($rs1 -shl 15) -bor (0x2 -shl 12) -bor ($immL -shl 7) -bor 0x23
  }
  elseif ($op -eq 'lui') {
    $rd=Reg $a[0]; $imm=(Imm $a[1]) -band 0xFFFFF
    $w = ($imm -shl 12) -bor ($rd -shl 7) -bor 0x37
  }
  elseif ($btype.ContainsKey($op)) {
    $rs1=Reg $a[0]; $rs2=Reg $a[1]
    if ($labels.ContainsKey($a[2])) { $off = $labels[$a[2]] - $pc } else { $off = Imm $a[2] }
    $f3=[Convert]::ToInt32($btype[$op],2)
    $b12=($off -shr 12) -band 1; $b11=($off -shr 11) -band 1
    $b10_5=($off -shr 5) -band 0x3F; $b4_1=($off -shr 1) -band 0xF
    $w = ($b12 -shl 31) -bor ($b10_5 -shl 25) -bor ($rs2 -shl 20) -bor ($rs1 -shl 15) -bor ($f3 -shl 12) -bor ($b4_1 -shl 8) -bor ($b11 -shl 7) -bor 0x63
  }
  elseif ($op -eq 'jal') {
    $rd=Reg $a[0]
    if ($labels.ContainsKey($a[1])) { $off = $labels[$a[1]] - $pc } else { $off = Imm $a[1] }
    $b20=($off -shr 20) -band 1; $b10_1=($off -shr 1) -band 0x3FF
    $b11=($off -shr 11) -band 1; $b19_12=($off -shr 12) -band 0xFF
    $w = ($b20 -shl 31) -bor ($b10_1 -shl 21) -bor ($b11 -shl 20) -bor ($b19_12 -shl 12) -bor ($rd -shl 7) -bor 0x6F
  }
  elseif ($op -eq 'jalr') {
    $rd=Reg $a[0]; $rs1=Reg $a[1]; $imm=(Imm $a[2]) -band 0xFFF
    $w = ($imm -shl 20) -bor ($rs1 -shl 15) -bor (0x0 -shl 12) -bor ($rd -shl 7) -bor 0x67
  }
  else {
    throw "Instruccion no soportada: '$op' (linea: $($ins.line))"
  }

  $outLines += (ToHex $w)
}

Set-Content -Path $out -Value $outLines -Encoding ascii
Write-Host "Ensamblado: $($outLines.Count) instrucciones -> $out"

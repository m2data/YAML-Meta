# Testlauf: powershell -NoProfile -ExecutionPolicy Bypass -File tests\run-tests.ps1
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$skript = Join-Path $here '..\skill\scripts\strukturvorlage.ps1'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('strukturvorlage-test-' + [guid]::NewGuid())
New-Item -ItemType Directory $tmp | Out-Null
$fehler = 0

function Pruefe([string]$name, [bool]$ok, [string]$detail) {
  if ($ok) { "OK    $name" } else { "FEHLER $name - $detail"; $script:fehler++ }
}

try {
  # ER-1: jedes Konstrukt der Notation wird abgebildet, Ergebnis entspricht der Erwartung
  $ist = Join-Path $tmp 'alle-konstrukte.mmd'
  $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $skript -Template (Join-Path $here 'er\alle-konstrukte-strukturvorlage.yaml') -Mermaid $ist -Root Test
  $code = $LASTEXITCODE
  Pruefe 'ER-1a alle Konstrukte abgedeckt (Exit 0)' ($code -eq 0) (($out | Out-String).Trim())
  Pruefe 'ER-1b keine Meldung NICHT ABGEDECKT/ABBILDBAR' (-not ($out -match 'NICHT')) (($out -match 'NICHT') -join '; ')
  $erw = [IO.File]::ReadAllText((Join-Path $here 'er\alle-konstrukte.erwartet.mmd')).Replace("`r`n", "`n")
  $got = [IO.File]::ReadAllText($ist).Replace("`r`n", "`n")
  Pruefe 'ER-1c Diagramm entspricht alle-konstrukte.erwartet.mmd' ($erw -eq $got) "Unterschied: fc.exe `"$ist`" tests\er\alle-konstrukte.erwartet.mmd"

  # ER-2: nicht vorgesehene Konstrukte werden gemeldet statt still uebergangen
  $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $skript -Template (Join-Path $here 'er\nicht-abbildbar-strukturvorlage.yaml') -Mermaid (Join-Path $tmp 'n.mmd') -Root Test
  $code = $LASTEXITCODE
  $n = @($out -match 'NICHT ABBILDBAR').Count
  Pruefe 'ER-2a Exit-Code 2 bei nicht abbildbaren Elementen' ($code -eq 2) "Exit $code"
  Pruefe 'ER-2b alle 5 Negativfaelle gemeldet' ($n -eq 5) "$n gemeldet: $(($out -match 'NICHT') -join '; ')"
}
finally {
  Remove-Item -Recurse -Force $tmp
}

if ($fehler -gt 0) { "`n$fehler Test(s) fehlgeschlagen"; exit 1 }
"`nAlle Tests bestanden"

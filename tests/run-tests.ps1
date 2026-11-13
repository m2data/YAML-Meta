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

  # BSP: anonymisiertes Beispiel in Originalgroesse (tests/beispiel/gemuese-mapping)
  $bsp = Join-Path $here 'beispiel\gemuese-mapping'
  $bspVorlage = Join-Path $bsp 'vorlage\gemuese-mapping-strukturvorlage.yaml'
  $bspEingang = Join-Path $bsp 'eingang\gemuese-mapping.yaml'
  $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $skript -Template $bspVorlage -Data $bspEingang
  Pruefe 'BSP-1 Beispiel passt zur Vorlage' ([bool]($out -match 'passen zur Vorlage')) (($out | Select-Object -Last 1))

  $ist = Join-Path $tmp 'gemuese-mapping-er.md'
  $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $skript -Template $bspVorlage -Mermaid $ist -Root Gemuese_Mapping
  $erw = [IO.File]::ReadAllText((Join-Path $bsp 'ergebnisse\gemuese-mapping-er.md')).Replace("`r`n", "`n")
  $got = [IO.File]::ReadAllText($ist).Replace("`r`n", "`n")
  Pruefe 'BSP-2 ER-Diagramm entspricht ergebnisse/gemuese-mapping-er.md' ($erw -eq $got -and [bool]($out -match '78 von 78')) "Unterschied: fc.exe `"$ist`" tests\beispiel\gemuese-mapping\ergebnisse\gemuese-mapping-er.md"

  # BSP-3: eingebaute Fehler muessen gefunden werden (neues Feld, fehlendes Pflichtfeld, zwei falsche Typen)
  $zeilen = [System.Collections.Generic.List[string]]([IO.File]::ReadAllLines($bspEingang))
  $i = $zeilen.FindIndex([Predicate[string]] { param($z) $z -match '^    leer_bei: -1$' }); $zeilen[$i] = '    leer_bei: keiner'
  $i = $zeilen.FindIndex([Predicate[string]] { param($z) $z -match '^    verarbeitet_in: ' }); $zeilen.Insert($i + 1, '    beschreibung: "Test # kein Kommentar"')
  $i = $zeilen.FindIndex([Predicate[string]] { param($z) $z -match '^        verb: ' }); $zeilen.RemoveAt($i)
  # erstes Vorkommen im Feld, nicht im Kommentarkopf
  $i = $zeilen.FindIndex([Predicate[string]] { param($z) $z -match '^\s*- \{.*mehrfach: true' }); $zeilen[$i] = $zeilen[$i].Replace('mehrfach: true', 'mehrfach: ja')
  $kaputt = Join-Path $tmp 'kaputt.yaml'
  [IO.File]::WriteAllLines($kaputt, $zeilen.ToArray(), (New-Object System.Text.UTF8Encoding($false)))
  $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $skript -Template $bspVorlage -Data $kaputt) -join "`n"
  $erwartet = @(
    "link_tabellen.<*>.beschreibung`n    Typ: string",
    "knoten.<*>.kanten[].verb (Vorlage",
    "lookup_tabellen.<*>.leer_bei`n    erwartet: integer | gefunden: string",
    "lookups[].mehrfach`n    erwartet: boolean | gefunden: string",
    '4 Befund(e)')
  $fehlt = @($erwartet | Where-Object { -not $out.Contains($_) })
  Pruefe 'BSP-3 eingebaute Fehler gefunden (A, B, 2x C)' ($fehlt.Count -eq 0) "nicht gefunden: $($fehlt -join ', ')"

  # MMD: Mermaid rendert die erzeugten Diagramme (mermaid-cli, einmalig "npm install" im Repository)
  $mmdc = Join-Path $here '..\node_modules\.bin\mmdc.cmd'
  if (-not (Test-Path $mmdc)) {
    "SKIP  MMD-* mermaid-cli fehlt - einmalig 'npm install' im Repository ausfuehren"
  }
  else {
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    function Rendert([string]$datei) {
      $src = $datei
      if ($datei -match '\.md$') {
        $block = [regex]::Match([IO.File]::ReadAllText($datei, $utf8), '(?s)```mermaid\r?\n(.*?)```').Groups[1].Value
        $src = Join-Path $tmp ([IO.Path]::GetFileNameWithoutExtension($datei) + '.mmd')
        [IO.File]::WriteAllText($src, $block, $utf8)
      }
      $svg = Join-Path $tmp ([IO.Path]::GetFileNameWithoutExtension($src) + '.svg')
      $meldung = & cmd /c "`"$mmdc`" -q -i `"$src`" -o `"$svg`" 2>&1"
      return [pscustomobject]@{ Ok = ($LASTEXITCODE -eq 0 -and (Test-Path $svg)); Meldung = (($meldung | Select-Object -First 3) -join ' ') }
    }
    $r = Rendert (Join-Path $here 'er\alle-konstrukte.erwartet.mmd')
    Pruefe 'MMD-1a Mermaid rendert alle-konstrukte.erwartet.mmd' $r.Ok $r.Meldung
    $r = Rendert (Join-Path $bsp 'ergebnisse\gemuese-mapping-er.md')
    Pruefe 'MMD-1b Mermaid rendert gemuese-mapping-er.md' $r.Ok $r.Meldung
    $r = Rendert (Join-Path $tmp 'n.mmd')
    Pruefe 'MMD-1c Mermaid rendert Diagramm ohne abbildbare Elemente' $r.Ok $r.Meldung
    $kaputt = Join-Path $tmp 'kaputt.mmd'
    [IO.File]::WriteAllText($kaputt, "erDiagram`n    direction LR`n    A {`n        string x y z q`n    }`n    A ||--xx B : `"kaputt`"`n", $utf8)
    $r = Rendert $kaputt
    Pruefe 'MMD-2 Gegenprobe: fehlerhaftes Diagramm wird abgelehnt' (-not $r.Ok) 'mermaid-cli hat ein fehlerhaftes Diagramm akzeptiert'
  }
}
finally {
  Remove-Item -Recurse -Force $tmp
}

if ($fehler -gt 0) { "`n$fehler Test(s) fehlgeschlagen"; exit 1 }
"`nAlle Tests bestanden"

<#
  strukturvorlage.ps1 - Hilfsskript fuer Strukturvorlagen von YAML-Dateien

  Inventar / Entwurf (ohne Vorlage):
    -Data a.yaml[,b.yaml] [-Free pfad1,pfad2] [-Draft entwurf.yaml]
      Listet alle Feldpfade mit Vorkommen, Typen und Pflicht-Vorschlag,
      schlaegt Abschnitte mit frei waehlbaren Schluesseln vor und schreibt
      optional einen Vorlagen-Entwurf.
      -Free: Pfade, deren Unterschluessel frei waehlbar sind (z. B. knoten,knoten.<*>.quell_tabellen)

  Pruefung (mit Vorlage):
    -Template vorlage.yaml -Data a.yaml[,b.yaml]
      Frei waehlbare Schluessel werden aus den <Rolle: Typ>-Schluesseln der Vorlage abgeleitet.

  Ausrichten:
    -Template vorlage.yaml -Align
      Setzt alle Kommentare hinter Feldern auf eine gemeinsame Spalte.

  ER-Diagramm (Mermaid) aus einer Vorlage:
    -Template vorlage.yaml -Mermaid diagramm.md [-Root Name]
      Regeln: er-diagramm-regeln.md im Skill-Ordner. Endet die Ausgabe auf .md,
      steht das Diagramm in einem ```mermaid-Block, sonst als reines Mermaid.
      Meldet Elemente der Vorlage, die keine Regel abbildet, und endet dann mit Exit-Code 2.

  Grenzen: keine Anker/Aliase, keine mehrzeiligen Plain-Scalars, keine komplexen Schluessel (? ...).
#>
param(
  [string[]]$Data = @(),
  [string]$Template,
  [string[]]$Free = @(),
  [string]$Draft,
  [switch]$Align,
  [int]$MaxRefs = 5,
  [int]$MaxCol = 80,
  [string]$Mermaid,
  [string]$Root
)
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
$utf8 = New-Object System.Text.UTF8Encoding($false)
# -Data a,b kommt bei -File als ein String an
$Data = @($Data | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
$Free = @($Free | ForEach-Object { $_ -split ',' } | Where-Object { $_ } | ForEach-Object { $_.Trim() })

function Strip-Comment([string]$s) {
  $q = $null
  for ($i = 0; $i -lt $s.Length; $i++) {
    $c = $s[$i]
    if ($q) {
      if ($c -eq '\' -and $q -eq '"') { $i++; continue }
      if ($c -eq $q) {
        if ($q -eq "'" -and $i + 1 -lt $s.Length -and $s[$i + 1] -eq "'") { $i++ } else { $q = $null }
      }
      continue
    }
    if (($c -eq '"' -or $c -eq "'") -and ($i -eq 0 -or "$($s[$i-1])" -match '[\s\[\{,:]')) { $q = $c; continue }
    if ($c -eq '#' -and ($i -eq 0 -or "$($s[$i-1])" -match '\s')) { return $s.Substring(0, $i).TrimEnd() }
  }
  return $s.TrimEnd()
}

function Scalar-Type([string]$v) {
  $v = $v.Trim()
  if ($v -eq '' -or $v -eq '~' -or $v -cmatch '^(null|Null|NULL)$') { return 'null' }
  if ($v -match '^["'']') { return 'string' }
  if ($v -cmatch '^(true|false|True|False|TRUE|FALSE)$') { return 'boolean' }
  if ($v -match '^[-+]?\d+$') { return 'integer' }
  if ($v -match '^[-+]?(\d+\.\d*|\.\d+|\d+)([eE][-+]?\d+)?$' -or $v -match '^[-+]?\.(inf|Inf|INF)$|^\.(nan|NaN|NAN)$') { return 'number' }
  return 'string'
}

function Split-Flow([string]$s) {
  $parts = New-Object System.Collections.ArrayList
  $depth = 0; $q = $null; $sb = New-Object System.Text.StringBuilder
  foreach ($c in $s.ToCharArray()) {
    if ($q) { [void]$sb.Append($c); if ($c -eq $q) { $q = $null }; continue }
    if ($c -eq '"' -or $c -eq "'") { $q = $c; [void]$sb.Append($c); continue }
    if ($c -eq '[' -or $c -eq '{') { $depth++ } elseif ($c -eq ']' -or $c -eq '}') { $depth-- }
    if ($c -eq ',' -and $depth -eq 0) { $t = $sb.ToString().Trim(); if ($t) { [void]$parts.Add($t) }; [void]$sb.Clear(); continue }
    [void]$sb.Append($c)
  }
  $t = $sb.ToString().Trim(); if ($t) { [void]$parts.Add($t) }
  return , $parts
}

function Unquote([string]$k) {
  $k = $k.Trim()
  if ($k.Length -ge 2 -and (($k[0] -eq '"' -and $k[-1] -eq '"') -or ($k[0] -eq "'" -and $k[-1] -eq "'"))) { return $k.Substring(1, $k.Length - 2) }
  return $k
}

function Split-Types([string]$t) {
  return @(($t -split '\s*\|\s*(?![^\[]*\])') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
}

function Parse-Yaml([string]$file, $freeSet, [bool]$isTpl) {
  $nodes = New-Object System.Collections.ArrayList
  $name = [IO.Path]::GetFileName($file)
  $script:seq = 0
  $script:blockInd = $null

  function New-Node($parent, [string]$seg, [string]$kind, [int]$line, [string]$raw, [int]$ind) {
    $script:seq++
    if ($kind -eq 'item') { $path = "$($parent.Path)[]" }
    elseif ($parent.Path -eq '') { $path = $seg }
    else { $path = "$($parent.Path).$seg" }
    $n = [pscustomobject]@{
      Path = $path; ParentPath = $parent.Path; Id = "${name}#$($script:seq)"; ParentId = $parent.Id
      Type = 'pending'; Raw = $raw; File = $name; Line = $line; Key = $seg; Ind = $ind; Kind = $kind
      ChildKind = $null; Elem = (New-Object System.Collections.ArrayList); Owner = $parent; HasChildren = $false
      Orig = $seg; Comment = ''
    }
    $parent.HasChildren = $true
    if ($kind -eq 'item') { $parent.ChildKind = 'list' } else { $parent.ChildKind = 'map' }
    [void]$nodes.Add($n)
    return $n
  }
  function Seg($parent, [string]$key) {
    if ($key.StartsWith('<') -and $key.EndsWith('>')) { return '<*>' }
    if ($freeSet -and $freeSet.Contains($parent.Path)) { return '<*>' }
    return $key
  }
  function Finalize($n) {
    if ($n.Type -eq 'pending') {
      if ($n.ChildKind -eq 'map') { $n.Type = 'object' }
      elseif ($n.ChildKind -eq 'list') { $u = @($n.Elem | Sort-Object -Unique); $n.Type = 'list[' + ($u -join '|') + ']' }
      else { $n.Type = 'null' }
    }
    if ($n.Kind -eq 'item' -and $n.Owner) { [void]$n.Owner.Elem.Add($n.Type) }
  }
  function Pop { $t = $stack[$stack.Count - 1]; $stack.RemoveAt($stack.Count - 1); Finalize $t }
  function Set-Value($n, [string]$v, [int]$line) {
    $v = $v.Trim()
    if ($v -eq '') { return }
    if ($isTpl) { $n.Type = 'tpl'; return }
    if ($v -match '^[|>][-+0-9]*$') { $n.Type = 'string'; $script:blockInd = $n.Ind; return }
    if ($v.StartsWith('[') -and $v.LastIndexOf(']') -gt 0) {
      $parts = Split-Flow ($v.Substring(1, $v.LastIndexOf(']') - 1))
      $ts = @(foreach ($p in $parts) { if ($p.StartsWith('{')) { 'object' } elseif ($p.StartsWith('[')) { 'list' } else { Scalar-Type $p } }) | Sort-Object -Unique
      $n.Type = 'list[' + (@($ts) -join '|') + ']'
      return
    }
    if ($v.StartsWith('{') -and $v.LastIndexOf('}') -gt 0) {
      $n.Type = 'object'; $n.ChildKind = 'map'
      foreach ($p in (Split-Flow ($v.Substring(1, $v.LastIndexOf('}') - 1)))) {
        if ($p -match '^(.+?)\s*:(?:\s+(.*)|)$') {
          $k = Unquote $matches[1]; $val = [string]$matches[2]
          $c = New-Node $n (Seg $n $k) 'key' $line $val $n.Ind
          Set-Value $c $val $line
          if ($c.Type -eq 'pending') { $c.Type = 'null' }
        }
      }
      return
    }
    $n.Type = Scalar-Type $v
  }

  $root = [pscustomobject]@{
    Path = ''; ParentPath = $null; Id = "${name}#0"; ParentId = $null; Type = 'pending'; Raw = ''; File = $name; Line = 0
    Key = ''; Ind = -1; Kind = 'root'; ChildKind = $null; Elem = (New-Object System.Collections.ArrayList); Owner = $null; HasChildren = $false
    Orig = ''; Comment = ''
  }
  [void]$nodes.Add($root)
  $stack = New-Object System.Collections.ArrayList
  [void]$stack.Add($root)
  $keyRx = '^(<[^>]+>|"[^"]*"|''[^'']*''|[^\s\[\{"''].*?)\s*:(?:\s+(.*)|)$'

  $lineNo = 0
  foreach ($rawLine in [IO.File]::ReadAllLines($file, $utf8)) {
    $lineNo++
    $ind0 = $rawLine.Length - $rawLine.TrimStart().Length
    if ($null -ne $script:blockInd) {
      if ($rawLine.Trim() -eq '' -or $ind0 -gt $script:blockInd) { continue } else { $script:blockInd = $null }
    }
    $s = Strip-Comment $rawLine
    $cmt = $rawLine.Substring($s.Length).Trim() -replace '^#\s*', ''
    if ($s.Trim() -eq '') { continue }
    $ind = $s.Length - $s.TrimStart().Length
    $s = $s.Trim()
    if ($s -match '^(---|\.\.\.)(\s|$)' -or $s.StartsWith('%')) { continue }

    while ($s -match '^-(\s+|$)') {
      $adv = $matches[0].Length
      while ($stack[$stack.Count - 1].Ind -gt $ind -or ($stack[$stack.Count - 1].Ind -eq $ind -and $stack[$stack.Count - 1].Kind -eq 'item')) { Pop }
      $owner = $stack[$stack.Count - 1]
      $it = New-Node $owner '[]' 'item' $lineNo '' $ind
      [void]$stack.Add($it)
      $s = $s.Substring($adv); $ind += $adv
      if ($s -eq '') { break }
    }
    if ($s -eq '') { continue }
    $top = $stack[$stack.Count - 1]
    if ($top.Kind -eq 'item' -and $top.Type -eq 'pending' -and -not $top.HasChildren -and $s -match '^[\[\{]') {
      Set-Value $top $s $lineNo; continue
    }
    if ($s -match $keyRx) {
      $k = Unquote $matches[1]; $v = [string]$matches[2]
      while ($stack[$stack.Count - 1].Ind -ge $ind) { Pop }
      $parent = $stack[$stack.Count - 1]
      $n = New-Node $parent (Seg $parent $k) 'key' $lineNo $v $ind
      $n.Orig = $k; $n.Comment = $cmt
      [void]$stack.Add($n)
      Set-Value $n $v $lineNo
    }
    elseif ($top.Kind -eq 'item' -and $top.Type -eq 'pending' -and -not $top.HasChildren) {
      Set-Value $top $s $lineNo
    }
  }
  while ($stack.Count -gt 0) { Pop }
  return , $nodes
}

function Align-File([string]$f) {
  $ls = [IO.File]::ReadAllLines($f, $utf8)
  $rows = foreach ($l in $ls) {
    $left = Strip-Comment $l
    if ($left.Trim() -ne '' -and $left.Length -lt $l.TrimEnd().Length) {
      [pscustomobject]@{ Left = $left; Comment = $l.Substring($left.Length).Trim() }
    } else { [pscustomobject]@{ Left = $l; Comment = $null } }
  }
  $w = ($rows | Where-Object { $_.Comment -and $_.Left.Length + 2 -le $MaxCol } | ForEach-Object { $_.Left.Length } | Measure-Object -Maximum).Maximum
  $col = [int]$w + 2
  $out = foreach ($r in $rows) {
    if ($r.Comment) { if ($r.Left.Length + 2 -le $col) { $r.Left.PadRight($col) + $r.Comment } else { $r.Left + '  ' + $r.Comment } } else { $r.Left }
  }
  [IO.File]::WriteAllLines($f, [string[]]$out, $utf8)
  "Kommentare ausgerichtet auf Spalte $($col + 1): $f"
}

function Refs($list) {
  $a = @($list | Select-Object -First $MaxRefs | ForEach-Object { "$($_.File):$($_.Line)" })
  $more = @($list).Count - $a.Count
  if ($more -gt 0) { $a += "+$more" }
  return ($a -join ', ')
}

function Test-Type([string]$t, [string[]]$allowed) {
  if ($allowed -contains $t) { return $true }
  if ($t -eq 'integer' -and $allowed -contains 'number') { return $true }
  if ($t.StartsWith('list[')) {
    $inner = $t.Substring(5, $t.Length - 6)
    foreach ($a in $allowed) {
      if ($a -eq 'list') { return $true }
      if ($a.StartsWith('list[')) {
        if ($inner -eq '') { return $true }
        $ai = Split-Types ($a.Substring(5, $a.Length - 6))
        $ok = $true
        foreach ($x in ($inner -split '\|')) { if (-not ($ai -contains $x -or ($x -eq 'integer' -and $ai -contains 'number'))) { $ok = $false } }
        if ($ok) { return $true }
      }
    }
  }
  return $false
}

# ---------------------------------------------------------------- ER-Diagramm (Regeln: er-diagramm-regeln.md im Skill-Ordner)
function Ascii([string]$s) {
  # Umlaute als Zeichencodes, weil PowerShell 5.1 Skripte ohne BOM als ANSI liest
  $map = @{ [char]0xE4 = 'ae'; [char]0xF6 = 'oe'; [char]0xFC = 'ue'; [char]0xC4 = 'Ae'; [char]0xD6 = 'Oe'; [char]0xDC = 'Ue'; [char]0xDF = 'ss' }
  $sb = New-Object System.Text.StringBuilder
  foreach ($ch in $s.ToCharArray()) { if ($map.ContainsKey($ch)) { [void]$sb.Append($map[$ch]) } else { [void]$sb.Append($ch) } }
  $s = ($sb.ToString() -replace '[^A-Za-z0-9_]', '_' -replace '_{2,}', '_').Trim('_')
  if ($s -eq '') { $s = 'X' }
  if ($s -match '^\d') { $s = "_$s" }
  return $s
}
function Kids($n) { if ($script:kids.ContainsKey($n.Id)) { $script:kids[$n.Id] } }
function TInfo($n) {
  $raw = [string]$n.Raw
  $opt = $raw -match ',\s*optional\s*$'
  $text = ($raw -replace ',\s*optional\s*$', '').Trim()
  if ($text -eq '') { if ($n.ChildKind -eq 'list') { $text = 'list[object]' } elseif ($n.ChildKind -eq 'map') { $text = 'object' } }
  return [pscustomobject]@{ Opt = [bool]$opt; Text = $text; Types = @(Split-Types $text) }
}
function New-Ent([string]$base, $parent) {
  $e = [pscustomobject]@{ Base = (Ascii $base); Name = ''; Parent = $parent; Attrs = (New-Object System.Collections.ArrayList) }
  [void]$script:erEnt.Add($e)
  return $e
}
function Add-Attr($e, [string]$type, [string]$name, [string]$key, [string]$comment) {
  [void]$e.Attrs.Add([pscustomobject]@{ Type = (Ascii $type); Name = (Ascii $name); Key = $key; Comment = ($comment -replace '"', "'") })
}
function Add-Rel($from, $to, [string]$card, [string]$label) {
  [void]$script:erRel.Add([pscustomobject]@{ From = $from; To = $to; Card = $card; Label = ($label -replace '"', "'") })
}
function Mark($n) { [void]$script:covered.Add($n.Id) }
function Unhandled($n, [string]$why) { [void]$script:unhandled.Add("Z. $($n.Line) $($n.Path): $why") }

# R7/R9: Eintrag mit frei waehlbarem Schluessel
function Free-Entry($f, $parentEnt, [string]$label, [bool]$opt) {
  Mark $f
  $role = $f.Orig; $ktype = 'string'
  if ($f.Orig -match '^<\s*([^:>]+?)\s*(?::\s*([^>]+?))?\s*>$') { $role = $matches[1]; if ($matches[2]) { $ktype = $matches[2] } }
  $e = New-Ent $role $parentEnt
  Add-Rel $parentEnt $e ($(if ($opt) { 'o{' } else { '|{' })) $label
  if ($f.Comment -match 'rekursiv') { Add-Rel $e $e 'o{' 'rekursiv' }
  $ti = TInfo $f
  $isObj = ($ti.Types.Count -eq 1 -and $ti.Types[0] -eq 'object')
  Add-Attr $e $ktype $role 'PK' ($(if ($isObj) { $f.Comment } else { '' }))
  if ($isObj) { Process-Members $f $e }
  else { Add-Member $f $e 'wert' $ti $f.Comment }
}

# R3-R6, R8, R10: ein Feld einer Entitaet
function Add-Member($c, $e, [string]$name, $ti, [string]$comment) {
  $types = $ti.Types
  if ($types.Count -eq 0) { Unhandled $c 'kein Typ und keine Unterfelder'; return }
  if ($types.Count -eq 1 -and $types[0] -eq 'object') {
    $ks = @(Kids $c)
    if ($ks.Count -eq 0) { Unhandled $c 'object ohne Felder'; return }
    $free = @($ks | Where-Object { $_.Key -eq '<*>' })
    if ($free.Count -eq $ks.Count) { foreach ($f in $free) { Free-Entry $f $e $name $ti.Opt }; return }
    $child = New-Ent $name $e
    Add-Rel $e $child ($(if ($ti.Opt) { 'o|' } else { '||' })) $name
    if ($comment -match 'rekursiv') { Add-Rel $child $child 'o|' 'rekursiv' }
    Process-Members $c $child
    return
  }
  if ($types.Count -eq 1 -and $types[0].StartsWith('list[')) {
    $inner = $types[0].Substring(5, $types[0].Length - 6)
    if ($inner -eq 'object') {
      $items = @(Kids $c | Where-Object { $_.Kind -eq 'item' })
      if ($items.Count -eq 0) { Unhandled $c 'list[object] ohne Musterelement'; return }
    }
    elseif ($inner -notmatch '^(string|boolean|integer|number)$') { Unhandled $c "Listentyp $($types[0]) ist nicht vorgesehen"; return }
    $child = New-Ent $name $e
    Add-Rel $e $child ($(if ($ti.Opt) { 'o{' } else { '|{' })) $name
    if ($comment -match 'rekursiv') { Add-Rel $child $child 'o{' 'rekursiv' }
    if ($inner -eq 'object') { foreach ($it in $items) { Mark $it; Process-Members $it $child } }
    else { Add-Attr $child $inner 'wert' '' '' }
    return
  }
  if (@($types | Where-Object { $_ -eq 'object' -or $_ -eq 'list[object]' }).Count -gt 0) { Unhandled $c "Mischtyp '$($ti.Text)' mit Objekt ist nicht abbildbar"; return }
  $unknown = @($types | Where-Object { $_ -notmatch '^(string|boolean|integer|number|null)$' -and -not $_.StartsWith('list[') })
  if ($unknown.Count -gt 0) { Unhandled $c "unbekannter Typ '$($unknown -join ', ')'"; return }
  $scal = @($types | Where-Object { $_ -match '^(string|boolean|integer|number)$' })
  $mt = if ($scal.Count -gt 0) { $scal[0] } else { 'string' }
  $parts = @()
  if ($ti.Opt) { $parts += 'optional' }
  if ($types.Count -gt 1 -or $types[0] -ne $mt) { $parts += "Typ: $($ti.Text)" }
  if ($comment) { $parts += $comment }
  Add-Attr $e $mt $name '' ($parts -join '; ')
}

function Process-Members($node, $e) {
  foreach ($c in @(Kids $node)) {
    if ($c.Kind -eq 'item') { continue }
    Mark $c
    if ($c.Key -eq '<*>') {
      $label = if ($node.Orig) { $node.Orig } else { 'eintraege' }
      Free-Entry $c $e $label $false
      continue
    }
    Add-Member $c $e $c.Orig (TInfo $c) $c.Comment
  }
}

# R11: eindeutige Namen
function Er-Names {
  foreach ($e in $script:erEnt) { $e.Name = $e.Base }
  for ($round = 0; $round -lt 8; $round++) {
    $dups = @($script:erEnt | Group-Object Name | Where-Object { $_.Count -gt 1 })
    if ($dups.Count -eq 0) { return }
    foreach ($g in $dups) { foreach ($e in $g.Group) { if ($e.Parent) { $e.Name = "$($e.Parent.Name)_$($e.Base)" } } }
    foreach ($g in $dups) { $same = @($g.Group | Group-Object Name | Where-Object { $_.Count -gt 1 }); foreach ($s in $same) { $i = 1; foreach ($e in $s.Group) { $e.Name = "$($e.Name)_$i"; $i++ } } }
  }
}

function Er-Render {
  $L = New-Object System.Collections.ArrayList
  [void]$L.Add('erDiagram')
  [void]$L.Add('    direction LR')
  foreach ($e in $script:erEnt) {
    if ($e.Attrs.Count -eq 0) { continue }
    [void]$L.Add("    $($e.Name) {")
    foreach ($a in $e.Attrs) {
      $line = "        $($a.Type) $($a.Name)"
      if ($a.Key) { $line += " $($a.Key)" }
      if ($a.Comment) { $line += " `"$($a.Comment)`"" }
      [void]$L.Add($line)
    }
    [void]$L.Add('    }')
  }
  foreach ($r in $script:erRel) { [void]$L.Add("    $($r.From.Name) ||--$($r.Card) $($r.To.Name) : `"$($r.Label)`"") }
  return $L
}

if ($Mermaid) {
  if (-not $Template) { throw '-Mermaid braucht -Template' }
  $tn = Parse-Yaml $Template $null $true
  $script:kids = @{}
  foreach ($n in $tn) {
    if ($n.ParentId) {
      if (-not $script:kids.ContainsKey($n.ParentId)) { $script:kids[$n.ParentId] = New-Object System.Collections.ArrayList }
      [void]$script:kids[$n.ParentId].Add($n)
    }
  }
  $script:erEnt = New-Object System.Collections.ArrayList
  $script:erRel = New-Object System.Collections.ArrayList
  $script:covered = New-Object 'System.Collections.Generic.HashSet[string]'
  $script:unhandled = New-Object System.Collections.ArrayList
  if (-not $Root) { $Root = [IO.Path]::GetFileNameWithoutExtension($Template) -replace '-strukturvorlage$', '' }
  $rootEnt = New-Ent $Root $null
  Process-Members $tn[0] $rootEnt
  Er-Names
  $lines = @(Er-Render)
  if ($Mermaid -match '\.md$') { $lines = @('```mermaid') + $lines + @('```') }
  [IO.File]::WriteAllLines($Mermaid, [string[]]$lines, $utf8)
  $all = @($tn | Where-Object { $_.Kind -ne 'root' })
  $miss = @($all | Where-Object { -not $script:covered.Contains($_.Id) })
  "ER-Diagramm geschrieben: $Mermaid"
  "  Entitaeten: $($script:erEnt.Count), Beziehungen: $($script:erRel.Count)"
  "  Abdeckung: $($all.Count - $miss.Count) von $($all.Count) Elementen der Vorlage"
  foreach ($m in $miss) { "  NICHT ABGEDECKT Z. $($m.Line) $($m.Path)" }
  foreach ($u in $script:unhandled) { "  NICHT ABBILDBAR $u" }
  if ($miss.Count -gt 0 -or $script:unhandled.Count -gt 0) { exit 2 }
  exit 0
}

# ---------------------------------------------------------------- Ausrichten
if ($Align) {
  if (-not $Template) { throw '-Align braucht -Template' }
  Align-File $Template
  if ($Data.Count -eq 0) { return }
}
if ($Data.Count -eq 0) { throw '-Data fehlt' }

# ---------------------------------------------------------------- Einlesen
$freeSet = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($f in $Free) { [void]$freeSet.Add($f) }

$tplNodes = $null
if ($Template) {
  $tplNodes = Parse-Yaml $Template $null $true
  foreach ($n in $tplNodes) { if ($n.Key -eq '<*>') { [void]$freeSet.Add($n.ParentPath) } }
}

$nodes = New-Object System.Collections.ArrayList
foreach ($f in $Data) { $nodes.AddRange((Parse-Yaml $f $freeSet $false)) }

$byPath = New-Object 'System.Collections.Generic.Dictionary[string,object]'
$order = New-Object System.Collections.ArrayList
$childIdx = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($n in $nodes) {
  if (-not $byPath.ContainsKey($n.Path)) { $byPath[$n.Path] = New-Object System.Collections.ArrayList; [void]$order.Add($n.Path) }
  [void]$byPath[$n.Path].Add($n)
  if ($n.ParentId) { [void]$childIdx.Add("$($n.ParentId)|$($n.Path)") }
}

function Parents-Of([string]$path) {
  $first = $byPath[$path][0]
  if (-not $byPath.ContainsKey($first.ParentPath)) { return @() }
  return @($byPath[$first.ParentPath] | Where-Object { $_.Type -eq 'object' })
}

# ---------------------------------------------------------------- Inventar
if (-not $Template) {
  "=== Feldpfade ($($Data.Count) Datei(en))"
  $stats = @{}
  foreach ($p in $order) {
    if ($p -eq '') { continue }
    $list = $byPath[$p]
    $types = @($list | ForEach-Object { $_.Type } | Sort-Object -Unique)
    $isItem = $p.EndsWith('[]')
    $pc = 0; $wc = 0
    if (-not $isItem) {
      $parents = Parents-Of $p
      $pc = $parents.Count
      $wc = @($parents | Where-Object { $childIdx.Contains("$($_.Id)|$p") }).Count
    }
    $stats[$p] = @{ Types = $types; Parents = $pc; With = $wc }
    $flag = if ($isItem) { '' } elseif ($list[0].Key -eq '<*>') { 'frei' } elseif ($wc -lt $pc) { 'optional' } else { 'pflicht' }
    $ex = ($list | Where-Object { $_.Raw } | Select-Object -First 1).Raw
    if ($ex -and $ex.Length -gt 40) { $ex = $ex.Substring(0, 37) + '...' }
    "{0}`n    {1} x | in {2} von {3} | {4} | {5} | Bsp: {6} | {7}" -f $p, $list.Count, $wc, $pc, ($types -join ' | '), $flag, $ex, (Refs $list)
  }

  "`n=== Kandidaten fuer frei waehlbare Schluessel (dann mit -Free erneut aufrufen)"
  foreach ($p in $order) {
    if ($freeSet.Contains($p)) { continue }
    foreach ($inst in @($byPath[$p] | Where-Object { $_.Type -eq 'object' })) {
      $kids = @($nodes | Where-Object { $_.ParentId -eq $inst.Id })
      $allObj = $kids.Count -ge 4 -and @($kids | Where-Object { $_.Type -ne 'object' }).Count -eq 0
      if ($allObj -or $kids.Count -ge 10) {
        $shown = if ($p -eq '') { '(Wurzel)' } else { $p }
        "  $shown : $($kids.Count) Unterschluessel, z. B. " + (($kids | Select-Object -First 3 | ForEach-Object { $_.Key }) -join ', ')
        break
      }
    }
  }

  if ($Draft) {
    $kidsOf = @{}
    foreach ($p in $order) {
      if ($p -eq '') { continue }
      $pp = $byPath[$p][0].ParentPath
      if (-not $kidsOf.ContainsKey($pp)) { $kidsOf[$pp] = New-Object System.Collections.ArrayList }
      [void]$kidsOf[$pp].Add($p)
    }
    $rank = @{ 'string' = 1; 'boolean' = 2; 'integer' = 3; 'number' = 4; 'object' = 5; 'null' = 9 }
    function TypeText($types) {
      $t = @($types | ForEach-Object { if ($_.StartsWith('list[') -and $_ -ne 'list[object]') { $_ -replace '\[\]$', '[string]' } else { $_ } } | Sort-Object -Unique)
      if ($t -contains 'integer' -and $t -contains 'number') { $t = @($t | Where-Object { $_ -ne 'integer' }) }
      $t = $t | Sort-Object { if ($rank.ContainsKey($_)) { $rank[$_] } else { 6 } }
      return ($t -join ' | ')
    }
    $outLines = New-Object System.Collections.ArrayList
    function Emit([string]$p, [int]$indent, [string]$prefix) {
      $st = $stats[$p]; $first = $byPath[$p][0]
      $isFree = $first.Key -eq '<*>'
      $key = if ($isFree) { '<ROLLE: string>' } else { $first.Key }
      $tt = TypeText $st.Types
      $hasObj = $st.Types -contains 'object'
      $isObjList = @($st.Types | Where-Object { ($_.StartsWith('list[') -and $_.Contains('object')) }).Count -gt 0
      if ($isFree -and $tt -eq 'object') { $line = "${key}:" }
      else {
        $line = "${key}: $tt"
        if (-not $isFree -and $st.With -lt $st.Parents) { $line += ', optional' }
      }
      [void]$outLines.Add((' ' * $indent) + $prefix + $line)
      $ci = $indent + $prefix.Length + 2
      if ($hasObj -and $kidsOf.ContainsKey($p)) { foreach ($c in $kidsOf[$p]) { if (-not $c.EndsWith('[]')) { Emit $c $ci '' } } }
      if ($isObjList -and $kidsOf.ContainsKey("$p[]")) {
        $i = 0
        foreach ($c in $kidsOf["$p[]"]) { if ($i -eq 0) { Emit $c ($indent + $prefix.Length + 2) '- ' } else { Emit $c ($indent + $prefix.Length + 4) '' }; $i++ }
      }
    }
    foreach ($c in $kidsOf['']) { Emit $c 0 '' }
    [IO.File]::WriteAllLines($Draft, [string[]]$outLines, $utf8)
    "`nEntwurf geschrieben: $Draft"
  }
  return
}

# ---------------------------------------------------------------- Pruefung
$tpl = New-Object 'System.Collections.Generic.Dictionary[string,object]'
foreach ($n in $tplNodes) {
  if ($n.Path -eq '' -or $tpl.ContainsKey($n.Path)) { continue }
  $raw = Strip-Comment ([string]$n.Raw)
  $optional = $raw -match ',\s*optional\s*$'
  $text = ($raw -replace ',\s*optional\s*$', '').Trim()
  if ($text -eq '') { if ($n.ChildKind -eq 'list') { $text = 'list[object]' } else { $text = 'object' } }
  $tpl[$n.Path] = [pscustomobject]@{ Optional = $optional; Allowed = (Split-Types $text); Text = $text; ParentPath = $n.ParentPath; Key = $n.Key; Line = $n.Line }
}

$findings = 0
"=== A) Felder der Datei, die in der Vorlage fehlen (Luecke in der Vorlage oder Fehler in der Datei)"
foreach ($p in $order) {
  if ($p -eq '' -or $p.EndsWith('[]') -or $tpl.ContainsKey($p)) { continue }
  $pp = $byPath[$p][0].ParentPath
  if ($pp -ne '' -and -not $tpl.ContainsKey($pp) -and -not ($pp.EndsWith('[]') -and $tpl.ContainsKey($pp.Substring(0, $pp.Length - 2)))) { continue }
  $sub = @($order | Where-Object { $_.StartsWith("$p.") -or $_.StartsWith("$p[]") }).Count
  $types = @($byPath[$p] | ForEach-Object { $_.Type } | Sort-Object -Unique) -join ' | '
  $parents = Parents-Of $p
  $wc = @($parents | Where-Object { $childIdx.Contains("$($_.Id)|$p") }).Count
  $extra = if ($sub -gt 0) { " (+$sub Unterpfade)" } else { '' }
  "  $p$extra`n    Typ: $types | in $wc von $($parents.Count) Eltern | $(Refs $byPath[$p])"
  $findings++
}

"`n=== B) Pflichtfelder, die fehlen"
foreach ($p in $tpl.Keys) {
  $t = $tpl[$p]
  if ($t.Optional -or $p.EndsWith('[]') -or $t.Key -eq '<*>') { continue }
  $pp = $t.ParentPath
  if (-not $byPath.ContainsKey($pp)) { continue }
  $parents = @($byPath[$pp] | Where-Object { $_.Type -eq 'object' })
  $missing = @($parents | Where-Object { -not $childIdx.Contains("$($_.Id)|$p") })
  if ($missing.Count -gt 0) {
    $where = if ($pp -eq '') { '(Wurzel)' } else { $pp }
    "  $p (Vorlage Z. $($t.Line))`n    fehlt in $($missing.Count) von $($parents.Count) x $where | $(Refs $missing)"
    $findings++
  }
}

"`n=== C) Typ passt nicht zur Vorlage"
foreach ($p in $order) {
  if ($p -eq '' -or $p.EndsWith('[]') -or -not $tpl.ContainsKey($p)) { continue }
  $t = $tpl[$p]
  $bad = @($byPath[$p] | Where-Object { -not (Test-Type $_.Type $t.Allowed) })
  foreach ($g in ($bad | Group-Object Type)) {
    "  $p`n    erwartet: $($t.Text) | gefunden: $($g.Name) ($($g.Count) x) | $(Refs $g.Group)"
    $findings++
  }
}

"`n=== D) Felder der Vorlage, die in keiner Datei vorkommen (nur Info)"
foreach ($p in $tpl.Keys) {
  if ($p.EndsWith('[]') -or $byPath.ContainsKey($p)) { continue }
  $pp = $tpl[$p].ParentPath
  if ($pp -ne '' -and -not $byPath.ContainsKey($pp)) { continue }
  $opt = if ($tpl[$p].Optional) { 'optional' } else { 'PFLICHT' }
  "  $p ($opt, Vorlage Z. $($tpl[$p].Line))"
}

"`n=== E) Nutzung optionaler Felder (nur Info)"
foreach ($p in $tpl.Keys) {
  $t = $tpl[$p]
  if (-not $t.Optional -or -not $byPath.ContainsKey($t.ParentPath)) { continue }
  $parents = @($byPath[$t.ParentPath] | Where-Object { $_.Type -eq 'object' })
  $wc = @($parents | Where-Object { $childIdx.Contains("$($_.Id)|$p") }).Count
  "  $p : in $wc von $($parents.Count)"
}

"`n=== Ergebnis: " + $(if ($findings -eq 0) { 'Datei(en) passen zur Vorlage (A-C leer).' } else { "$findings Befund(e) in A-C." })

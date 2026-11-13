# Strukturvorlage – Skill für Claude Code

Der Skill `/strukturvorlage` erstellt zu YAML-Dateien eine **Strukturvorlage**. Das ist die gewohnte YAML-Struktur, aber mit Datentypen statt konkreter Werte, gedacht für fachliche Abstimmung und Dokumentation. Er prüft außerdem YAML-Dateien gegen eine bestehende Vorlage und erweitert die Vorlage bei Lücken.

## Inhalt

| Pfad | Zweck |
|---|---|
| `skill/SKILL.md` | Anleitung für Claude: Notation, Regeln zum Erstellen, Abläufe *Erstellen* und *Prüfen und erweitern* |
| `skill/scripts/strukturvorlage.ps1` | Hilfsskript (PowerShell 5.1, ohne Python): Inventar, Entwurf, Prüfung, Ausrichtung der Kommentare |

## Verwendung in Claude Code

```
/strukturvorlage datei.yaml [weitere.yaml]
```
Erstellt `datei-strukturvorlage.yaml` neben der Datei.

```
/strukturvorlage vorlage.yaml datei.yaml [weitere.yaml]
```
Prüft die Dateien gegen die Vorlage und ergänzt die Vorlage, wo etwas fehlt. Die YAML-Dateien selbst werden nicht verändert.

## Skript direkt aufrufen

```
powershell -NoProfile -ExecutionPolicy Bypass -File skill\scripts\strukturvorlage.ps1 <Parameter>
```

| Parameter | Wirkung |
|---|---|
| `-Data a.yaml,b.yaml` | Inventar aller Feldpfade mit Vorkommen, Typen, Pflicht-Vorschlag und Kandidaten für frei wählbare Schlüssel |
| `-Free pfad1,pfad2` | Abschnitte mit frei wählbaren Schlüsseln, z. B. `knoten,knoten.<*>.quell_tabellen` |
| `-Draft entwurf.yaml` | schreibt zusätzlich einen Vorlagen-Entwurf |
| `-Template vorlage.yaml -Data a.yaml` | Prüfung: fehlende Felder (A), fehlende Pflichtfelder (B), falsche Typen (C), mit `datei:zeile` |
| `-Template vorlage.yaml -Align` | setzt die Kommentare auf eine gemeinsame Spalte |

Grenzen: keine Anker/Aliase, keine mehrzeiligen Plain-Scalars, keine komplexen Schlüssel. Fachliche Querbezüge prüft das Skript nicht.

## Installation

Claude Code lädt den Skill aus `%USERPROFILE%\.claude\skills\strukturvorlage\`. Dorthin entweder `skill\` kopieren oder eine Verknüpfung auf dieses Repository anlegen (Eingabeaufforderung):

```
mklink /J "%USERPROFILE%\.claude\skills\strukturvorlage" "D:\strukturvorlage\skill"
```

### Automatisch nach jedem Commit

`hooks/post-commit` kopiert nach jedem erfolgreichen Commit den Inhalt von `skill/` im Stand dieses Commits nach `%USERPROFILE%\.claude\skills\strukturvorlage\`. Nicht committete Änderungen werden nicht übernommen. Der Hook ersetzt den Inhalt des Zielordners vollständig. Aktivieren (einmal je Klon):

```
git config core.hooksPath hooks
```

`SKILL.md` ruft das Skript mit festem Pfad unter `%USERPROFILE%\.claude\skills\strukturvorlage\scripts\` auf. Bei anderem Installationsort diesen Pfad anpassen.

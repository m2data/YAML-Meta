# Strukturvorlage – Skill für Claude Code

Der Skill `/strukturvorlage` erstellt zu YAML-Dateien eine **Strukturvorlage**. Das ist die gewohnte YAML-Struktur, aber mit Datentypen statt konkreter Werte, gedacht für fachliche Abstimmung und Dokumentation. Er prüft außerdem YAML-Dateien gegen eine bestehende Vorlage und erweitert die Vorlage bei Lücken. Aus einer Vorlage erzeugt er ein Mermaid-ER-Diagramm.

## Inhalt

| Pfad | Zweck |
|---|---|
| `skill/SKILL.md` | Anleitung für Claude: Notation, Regeln zum Erstellen, Abläufe *Erstellen*, *Prüfen und erweitern*, *ER-Diagramm* |
| `skill/er-diagramm-regeln.md` | Regeln für die Abbildung Vorlage → ER-Diagramm, mit Testmatrix |
| `skill/scripts/strukturvorlage.ps1` | Hilfsskript (PowerShell 5.1, ohne Python): Inventar, Entwurf, Prüfung, Ausrichtung der Kommentare, ER-Diagramm |
| `tests/run-tests.ps1` | Testlauf: ER-Regeln (Vollständigkeit, Negativfälle) und Prüfmodus am Beispiel |
| `tests/er/` | Testvorlagen und erwartetes Diagramm |
| `tests/beispiel/gemuese-mapping/` | vollständiger Vorhabenordner als Beispiel. Er ist aus einem echten Connector-Mapping anonymisiert: Lebensmittel als Tabellen- und Spaltennamen, bekannte Berichte als Funktionsnamen, schema.org statt der ursprünglichen Ontologie. Die Struktur entspricht 1:1 dem Original. |
| `hooks/post-commit` | installiert den Skill nach jedem Commit |

## Verwendung in Claude Code

Übergeben wird der volle Pfad eines **Vorhabenordners**. Er kann überall liegen, wo er thematisch hingehört, und ist innen immer gleich aufgebaut:

```
<vorhaben>\
├── eingang\       YAML-Dateien (Input, wird nie verändert)
├── vorlage\       <vorhaben>-strukturvorlage.yaml (wird gepflegt und erweitert)
└── ergebnisse\    <vorhaben>-er.md und pruefbericht.md (bei jedem Lauf neu)
```

```
/strukturvorlage D:\projekte\lebensmittel\gemuese-mapping
```

- **Ohne Vorlage:** Der Skill erstellt sie aus allen Dateien in `eingang\`.
- **Mit Vorlage:** Er prüft alle Dateien in `eingang\` dagegen und erweitert die Vorlage bei Lücken. Dateifehler meldet er nur.
- **Danach immer:** Er schreibt das ER-Diagramm und den Prüfbericht neu.
- Fehlende Unterordner legt er an.

Die Regeln für das ER-Diagramm stehen in [skill/er-diagramm-regeln.md](skill/er-diagramm-regeln.md).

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
| `-Template vorlage.yaml -Mermaid er.md [-Root Name]` | ER-Diagramm. Meldet nicht abbildbare Elemente und endet dann mit Exit-Code 2 |

Tests:
```
powershell -NoProfile -ExecutionPolicy Bypass -File tests\run-tests.ps1
```

Die Tests MMD-* rendern die erzeugten Diagramme mit [mermaid-cli](https://github.com/mermaid-js/mermaid-cli). So ist sichergestellt, dass Mermaid sie fehlerfrei darstellt. Dafür einmalig im Repository installieren (Node.js nötig, lädt einen eigenen Chromium):
```
npm install
```
Fehlt mermaid-cli, werden diese Tests mit Hinweis übersprungen.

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

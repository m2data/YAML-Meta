# Regeln: Strukturvorlage → Mermaid-ER-Diagramm

Aus einer Strukturvorlage (siehe `skill/SKILL.md`, Abschnitt Notation) entsteht ein Mermaid-`erDiagram`. Grundlage ist die Vorlage, nicht die Datendatei: Nur die Vorlage kennt Pflicht/optional und frei wählbare Schlüssel.

```
powershell -NoProfile -ExecutionPolicy Bypass -File skill\scripts\strukturvorlage.ps1 -Template vorlage.yaml -Mermaid diagramm.md [-Root Name]
```

## Grundregeln (vorgegeben)

| Nr. | Element der Vorlage | Ergebnis im Diagramm |
|---|---|---|
| G1 | Objekt | Entität |
| G2 | Einzelwert eines Objekts (`string`, `boolean`, `integer`, `number`) | Attribut der Entität |
| G3 | Feld vom Typ `object` | neue Entität, Beziehung 1:1 `\|\|--\|\|` |
| G4 | Feld vom Typ `list[object]` | neue Entität aus dem Musterelement, Beziehung 1:n `\|\|--\|{` |
| G5 | Liste, deren Elemente nur ein Attribut haben (`list[string]` usw. oder Musterelement mit einem Feld) | abhängige Entität mit genau einem Attribut, bei einfachen Werten `wert` |
| G6 | Objekt optional | Beziehung 0..1 `\|\|--o\|` |
| G7 | Liste optional | Beziehung 0..n `\|\|--o{` |

## Ergänzende Regeln (aus dem Vollständigkeitstest)

Die Grundregeln lassen Teile der Notation offen. Die folgenden Regeln schließen diese Lücken.

| Nr. | Lücke | Regel |
|---|---|---|
| E1 | Woran hängen die obersten Felder? | Die Datei selbst ist die Wurzelentität. Name aus `-Root`, sonst Dateiname ohne `-strukturvorlage`. |
| E2 | Optionaler Einzelwert | Das Attribut bekommt den Kommentar `optional`. Mermaid kennt kein Optional-Kennzeichen für Attribute. |
| E3 | `null` und Mischtypen aus Einzelwert und Liste (`string \| null`, `string \| list[string]`) | ein Attribut mit dem ersten Einzelwerttyp. Der vollständige Typ steht im Kommentar (`Typ: …`). |
| E4 | Frei wählbarer Schlüssel `<Rolle: Typ>` mit Objekt | jeder Eintrag ist ein Datensatz: Entität mit dem Namen der Rolle, Beziehung 1:n. Der Schlüssel wird Attribut `Rolle` mit Kennzeichen `PK` und dem Schlüsseltyp. |
| E5 | Abschnitt, der nur aus frei wählbaren Schlüsseln besteht (z. B. `knoten: object`) | keine eigene, leere Entität. Die Einträge (E4) hängen direkt am Elternteil, die Beziehung trägt den Abschnittsnamen. Ist der Abschnitt optional, gilt 0..n. |
| E6 | Frei wählbarer Schlüssel mit Einzelwert (`<Spalte: string>: string \| null`) | Entität nach Rolle mit Schlüsselattribut (`PK`) und Attribut `wert`, Beziehung 1:n. |
| E7 | Abschnitt mit festen und frei wählbaren Schlüsseln | Die festen Felder bilden die Entität nach G3. Die Einträge hängen an dieser Entität (E4/E6). |
| E8 | Gleicher Feldname an mehreren Stellen (z. B. `kanten`, `verweist_auf`) | Entitätsname = Feld- bzw. Rollenname. Ist er mehrfach vergeben, erhalten alle Betroffenen den Namen der Elternentität als Präfix (`Link_Tabelle_kanten`), bis die Namen eindeutig sind. |
| E9 | Zeichen, die Mermaid nicht erlaubt | Umlaute werden umschrieben (ä → ae, ß → ss), andere Zeichen werden `_`. Aus `<Schema-Typ: string>` wird `Schema_Typ`. |
| E10 | Kommentar `rekursiv` an einem Objekt oder einer Liste | zusätzliche Beziehung der Entität auf sich selbst, `\|\|--o\|` bzw. `\|\|--o{`, beschriftet mit `rekursiv` |
| E11 | Beschriftung der Beziehungen | Name des Feldes, bei E5 der Name des Abschnitts |
| E12 | Kommentare der Vorlage | Ein Kommentar an einem Einzelwert oder frei wählbaren Schlüssel wird Attributkommentar. Kommentare an Listen und Objekten sowie reine Kommentarzeilen erscheinen nicht, weil Mermaid Entitäten nicht kommentieren kann. |
| E13 | Notation, die keine Regel abbildet: Mischtyp mit Objekt (`string \| object`), `object` ohne Felder, Liste von Listen, Feld ohne Typ, Typ außerhalb der Notation (z. B. `date`) | Das Skript bricht nicht ab und erzeugt das Diagramm ohne diese Felder. Es meldet sie als `NICHT ABBILDBAR` und endet mit Exit-Code 2. |
| E14 | Leserichtung | Jedes Diagramm beginnt mit `direction LR` direkt nach `erDiagram`. Es wird also von links nach rechts aufgebaut. |

Kardinalitäten in Mermaid (linke Seite immer genau ein Elternteil):

| Fall | Pflicht | optional |
|---|---|---|
| Objekt | `\|\|--\|\|` 1:1 | `\|\|--o\|` 0..1 |
| Liste, frei wählbare Einträge | `\|\|--\|{` 1:n | `\|\|--o{` 0..n |

## Vollständigkeitstest

`tests/run-tests.ps1` prüft die Regeln:

- **ER-1:** `tests/er/alle-konstrukte-strukturvorlage.yaml` enthält jedes Konstrukt der Notation einmal (Kennungen T01–T22 in den Kommentaren). Geprüft wird:
  - Jedes Element der Vorlage wird von einer Regel erfasst (Abdeckung 100 %, Exit 0).
  - Das Diagramm stimmt Zeichen für Zeichen mit `tests/er/alle-konstrukte.erwartet.mmd` überein. Die Erwartung wurde von Hand gegen die Regeln geprüft.
- **ER-2:** `tests/er/nicht-abbildbar-strukturvorlage.yaml` enthält die fünf nicht abbildbaren Fälle aus E13 (N1–N5). Sie müssen alle gemeldet werden, mit Exit-Code 2.

| Konstrukt der Notation | Regel | Testfall |
|---|---|---|
| `integer`, `string`, `boolean`, `number` | G2 | T01, T03, T04 |
| `, optional` am Einzelwert | E2 | T02, T04 |
| `string \| null` | E3 | T05 |
| `string \| list[string]` | E3 | T06 |
| `list[string]` optional, `list[integer]` Pflicht | G5, G7, G4 | T07, T08 |
| `object` Pflicht, verschachtelt optional | G3, G6 | T09, T10 |
| `list[object]` Pflicht | G4 | T11 |
| Liste im Listenelement, optional | G4, G7 | T12 |
| Musterelement mit genau einem Feld | G5 | T13 |
| Abschnitt nur aus frei wählbaren Schlüsseln, optional / Pflicht | E5 | T14, T16 |
| `<Rolle: string>` mit Objekt | E4 | T15 |
| `<Rolle: string>` mit Einzelwert | E6 | T17 |
| gleicher Feldname zweimal | E8 | T18 |
| feste und frei wählbare Schlüssel gemischt | E7 | T19 |
| Schlüsseltyp `integer` | E4 | T20 |
| `# rekursiv gleich aufgebaut` | E10 | T21 |
| reine Kommentarzeile | E12 | T22 |
| Mischtyp mit Objekt, `object` ohne Felder, `list[list[…]]`, ohne Typ, `date` | E13 | N1–N5 |

Testlauf:
```
powershell -NoProfile -ExecutionPolicy Bypass -File tests\run-tests.ps1
```

Nicht automatisch geprüft wird, ob Mermaid das Diagramm fehlerfrei darstellt. Dafür das Ergebnis in einem Mermaid-Viewer öffnen (z. B. VS Code mit Mermaid-Vorschau oder mermaid.live).

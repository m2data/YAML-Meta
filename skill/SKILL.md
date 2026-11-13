---
name: strukturvorlage
description: Arbeitet mit einem Vorhabenordner (eingang/, vorlage/, ergebnisse/). Erstellt aus YAML-Dateien eine Strukturvorlage (YAML-ähnliche Notation mit Datentypen statt Werten), prüft YAML-Dateien gegen die Vorlage und erweitert sie bei Lücken, und erzeugt daraus einen Prüfbericht und ein Mermaid-ER-Diagramm. Verwenden, wenn der Nutzer eine Strukturvorlage, Typvorlage oder Strukturdokumentation für YAML möchte, YAML gegen eine Vorlage testen will oder ein ER-Diagramm einer YAML-Struktur möchte.
argument-hint: "<voller Pfad zum Vorhabenordner>"
---

# Strukturvorlagen für YAML-Dateien

## Übergabe: der Vorhabenordner

Der Nutzer übergibt den **vollen Pfad eines Vorhabenordners**, z. B. `/strukturvorlage D:\projekte\lebensmittel\gemuese-mapping`. Der Ordner kann überall liegen, wo er thematisch hingehört. Innen ist er immer gleich aufgebaut:

```
<vorhaben>\
├── eingang\       Input: eine oder mehrere YAML-Dateien (*.yaml, *.yml). Wird nie verändert.
├── vorlage\       <vorhaben>-strukturvorlage.yaml – die gepflegte Vorlage, wächst mit
└── ergebnisse\    wird bei jedem Lauf neu geschrieben
    ├── <vorhaben>-er.md     Mermaid-ER-Diagramm
    └── pruefbericht.md      Bericht des letzten Laufs
```

`<vorhaben>` ist der Name des Ordners.

Ablauf bei jedem Aufruf:

1. **Ordner prüfen.**
   - Pfad fehlt oder ist relativ: nach dem vollen Pfad fragen.
   - Ordner gibt es nicht: fragen, ob er angelegt werden soll.
   - Unterordner fehlen: anlegen.
   - `eingang\` ist leer: den Nutzer bitten, die YAML-Dateien dort abzulegen, und hier aufhören.
   - Liegen YAML-Dateien direkt im Vorhabenordner statt in `eingang\`: fragen, ob sie nach `eingang\` verschoben werden sollen.
2. **Vorlage bestimmen.**
   - Genau eine `*.yaml` in `vorlage\`: Das ist die Vorlage.
   - Mehrere: nachfragen.
   - Keine: Die Vorlage wird erstellt.
3. **Erstellen oder prüfen.**
   - Ohne Vorlage: **Ablauf Erstellen** mit allen Dateien aus `eingang\`. Speichern als `vorlage\<vorhaben>-strukturvorlage.yaml`.
   - Mit Vorlage: **Ablauf Prüfen und erweitern** mit allen Dateien aus `eingang\`.
4. **ER-Diagramm erzeugen**, immer: **Ablauf ER-Diagramm**, Ausgabe `ergebnisse\<vorhaben>-er.md`.
5. **Prüfbericht schreiben**, immer: `ergebnisse\pruefbericht.md` (Aufbau siehe unten), ältere Fassung überschreiben.
6. **Ergebnis melden:**
   - Links auf Vorlage, ER-Diagramm und Prüfbericht.
   - Kurzfassung: neu erstellt oder geprüft, Zahl der Vorlagenänderungen, Zahl der Dateifehler, Abdeckung des Diagramms.

Werden statt eines Ordners einzelne Dateien übergeben, die Abläufe unten direkt anwenden. Ergebnisse dann neben die erste Datei legen und den Nutzer auf den Vorhabenordner hinweisen.

### Aufbau von `pruefbericht.md`

```
# Prüfbericht <vorhaben>

Stand: <JJJJ-MM-TT HH:MM> · Lauf: Vorlage erstellt | Vorlage geprüft
Eingang: <Dateien mit Zeilenzahl>
Vorlage: vorlage/<datei>
Ergebnis: <passt zur Vorlage | n Dateifehler offen>

## Änderungen an der Vorlage
| Feld | Änderung | Grund |                       (oder: keine)

## Fehler in den Eingangsdateien
| Datei:Zeile | Befund | Einordnung |              (oder: keine)

## Hinweise
- Vorlagenfelder ohne Vorkommen (D), Auffälligkeiten, Annahmen

## ER-Diagramm
<n> Entitäten, <m> Beziehungen, Abdeckung <x> von <y>; nicht abbildbar: <Liste oder keine>
<angewandte ergänzende Regeln>

<Inhalt von ergebnisse/<vorhaben>-er.md, also der komplette ```mermaid-Block>
```

Das Diagramm steht doppelt, damit es auch einzeln weitergegeben werden kann: im Bericht und in `ergebnisse\<vorhaben>-er.md`. Den Block im Bericht immer aus der frisch erzeugten Datei übernehmen, nicht von Hand schreiben.

Dateien nennen die Pfade relativ zum Vorhabenordner.

Hinweis zur Notation: Eine Datei ist eine Strukturvorlage, wenn sie Schlüssel der Form `<Rolle: string>` oder Typwerte wie `string, optional`, `list[object]` enthält. Gehört eine solche Datei in `eingang\`, nachfragen.

Hilfsskript (PowerShell 5.1, kein Python nötig):
`C:\Users\der-m\.claude\skills\strukturvorlage\scripts\strukturvorlage.ps1`

Aufruf immer so (mehrere Dateien mit Komma, Pfade in Anführungszeichen):
```
powershell -NoProfile -ExecutionPolicy Bypass -File "<skript>" <Parameter>
```

Die Datendateien werden nie verändert.

## Notation

Die Vorlage zeigt die gewohnte YAML-Struktur, aber mit Datentypen statt konkreter Werte. Auch frei wählbare Schlüssel (Objekt-, System-, Tabellennamen) tragen einen Typ. Sie dient der fachlichen Abstimmung und Dokumentation, nicht der maschinellen Prüfung.

| Schreibweise | Bedeutung |
|---|---|
| `string` | Zeichenkette |
| `boolean` | Wahrheitswert (true oder false) |
| `integer` | Ganzzahl |
| `number` | Zahl |
| `null` | Feld steht da, Wert bewusst leer (`~`) |
| `object` | Abschnitt mit eingerückten Feldern darunter |
| `list[string]` | Liste von Zeichenketten |
| `list[object]` | Liste von Abschnitten, die Elemente stehen eingerückt darunter |
| `string, optional` | optionale Zeichenkette |
| `string \| list[string]` | Zeichenkette oder Liste von Zeichenketten |
| `<Quellsystem: string>` | frei wählbarer Schlüsselname vom Typ String |
| `- name: string` | Element einer Liste von Objekten |
| `# Kommentar` | Erläuterung oder fachliche Regel |

Ohne den Zusatz `optional` ist ein Feld verpflichtend.

Hauskonventionen:
- **`null` vs. `optional`:** `null` heißt „Feld vorhanden, Wert leer“, `optional` heißt „Feld darf fehlen“.
- **Feste Abschnitte** tragen `object` (bzw. `object, optional`).
- **Frei wählbare Schlüssel** stehen ohne Typ dahinter (`<Quelltabelle: string>:`). Haben sie direkt einen Wert, steht der Typ dahinter (`<Quellspalte: string>: string | null`).
- **Strukturierte Kommentare** der Datendatei (z. B. Kommentarblöcke mit fester Form) werden als Kommentarzeile an der passenden Stelle beschrieben.
- **Kopfzeile** der Vorlage: `# Strukturvorlage: <Gegenstand> (beschreibende Notation, nicht einlesbar)`.

Beispiel. Aus
```
SourceTables:
  Webshop:
    Kunde:
      business_object: Kunde
      attributes:
      - name: KundeID
        primary_key: true
      - name: Name
    Bestellung:
      business_object: Bestellung
```
wird
```
SourceTables: object
  <Quellsystem: string>:
    <Tabelle: string>:
      business_object: string, optional  # fachlicher Objektname

      attributes: list[object], optional
        - name: string
          primary_key: boolean, optional  # nie zugleich ...
```

## Regeln zum Erstellen

1. **Von echten Dateien ausgehen.** Möglichst alle übergebenen Dateien nutzen. Was erlaubt ist, aber in keiner Datei steht (z. B. nur im Dateikopf beschrieben), gleich mit aufnehmen, meist als optional.
2. **Feste Schlüssel wörtlich übernehmen**, mit derselben Einrückung.
3. **Frei wählbare Schlüssel ersetzen** durch `<Rolle: Typ>`. Die Rolle sagt fachlich, wofür der Name steht (`<Quellsystem: string>`, nicht `<Name: string>`). Von mehreren gleichartigen Einträgen bleibt einer stehen.
4. **Werte durch Typen ersetzen.**
   - Text → `string`, true/false → `boolean`, ganze Zahl → `integer`, sonst → `number`.
   - Eingerückte Felder → `object`, die Felder darunter ebenso beschreiben.
   - Liste einfacher Werte → `list[string]` usw., ohne Elemente darunter.
   - Liste von Abschnitten → `list[object]` mit Musterelement (`- name: string`).
   - Zweierlei möglich → mit `|` verbinden.
   - Bei rekursivem Aufbau genügt eine Ebene mit `# rekursiv gleich aufgebaut`.
5. **Pflicht oder optional.** Was fehlen darf, erhält `, optional`. Im Zweifel optional, die Regel in den Kommentar.
6. **Kommentieren, was der Typ nicht sagt.** Der Kommentar nennt Format, Wertevorrat, Abhängigkeiten, Alias-Namen oder Herkunft. Er wiederholt nicht Typ oder Feldnamen. Fachliche Regeln aus Kopf- und Inline-Kommentaren der Datei übernehmen.
7. **Ordnen.** Einzelwerte zuerst, Listen und Unterabschnitte danach, vor großen Listen eine Leerzeile. Kommentare auf eine gemeinsame Spalte (Skript mit `-Align`).
8. **Gegenprüfen.** Jedes Feld der Datei muss in der Vorlage vorkommen, jedes Pflichtfeld der Vorlage in jeder Datei. Was nicht passt, ist ein Fehler in der Datei oder eine Lücke in der Vorlage.

## Ablauf: Erstellen

1. YAML-Datei(en) lesen, auch die Kommentare (Kopfblock = Quelle für fachliche Regeln).
2. Inventar ziehen: `-Data "<a.yaml>"`. Der Abschnitt „Kandidaten für frei wählbare Schlüssel“ zeigt Abschnitte mit vielen gleichartigen Unterschlüsseln.
3. Entscheiden, welche Abschnitte frei wählbare Schlüssel haben. Dann erneut aufrufen mit `-Free "pfad1,pfad2" -Draft "<scratchpad>\entwurf.yaml"`.
   - Pfade sind normalisiert, z. B. `knoten,knoten.<*>.quell_tabellen,knoten.<*>.quell_tabellen.<*>.spalten`.
   - Listenelemente tragen `[]`, z. B. `x.liste[].spalten`.
   - Ein Pfad wird erst nach seinem Elternabschnitt erkannt, also von oben nach unten aufführen.
4. Den Entwurf zur fertigen Vorlage ausarbeiten:
   - `<ROLLE: string>` durch fachliche Rollen ersetzen.
   - Nach Regel 7 ordnen.
   - Kommentare nach Regel 6 ergänzen.
   - Pflicht/optional fachlich prüfen: Der Entwurf leitet es nur aus dem Vorkommen ab, und bei nur einer Beispieldatei gilt „im Zweifel optional“ (z. B. für Abschnitte auf oberster Ebene).
   - Nur dokumentierte Felder ergänzen (Regel 1).
5. Speichern als `vorlage\<vorhaben>-strukturvorlage.yaml`. Dann ausrichten: `-Template "<vorlage>" -Align`.
6. Gegenprüfen: `-Template "<vorlage>" -Data "<a.yaml>"`. A bis C müssen leer sein.
7. Für den Prüfbericht festhalten:
   - Bewusste Abweichungen und Annahmen.
   - Auffälligkeiten in der Datei mit `datei:zeile` (z. B. Tippfehler, unplausible Zuordnungen, Verweise auf nicht übertragene Spalten).

   Die Vorlage zusätzlich als Codeblock zeigen.

## Ablauf: Prüfen und erweitern

1. Prüfen: `-Template "<vorlage>" -Data "<a.yaml>,<b.yaml>"`. Der Bericht hat diese Abschnitte:
   - **A** Felder der Datei, die in der Vorlage fehlen
   - **B** Pflichtfelder, die fehlen
   - **C** Typ passt nicht
   - **D** Vorlagenfelder ohne Vorkommen (Info)
   - **E** Nutzung optionaler Felder (Info)
2. Jeden Befund in A bis C einordnen: **Lücke in der Vorlage** oder **Fehler in der Datei**. Dazu die Stellen in der Datei ansehen.

   | Befund | Lücke in der Vorlage → Vorlage anpassen | Fehler in der Datei → nur melden |
   |---|---|---|
   | **A** neues Feld | Feld plausibel, Name sauber: an der richtigen Stelle aufnehmen. Typ aus dem Bericht, Pflicht nur, wenn in allen Eltern vorhanden und fachlich zwingend, sonst `, optional`. Kommentar mit fachlicher Regel. | sieht nach Tippfehler eines bestehenden Feldes aus (z. B. `primaerschlussel`) |
   | **B** Pflichtfeld fehlt | mehrere Dateien oder Einträge lassen es legitim weg: `, optional` setzen, Regel in den Kommentar | einzelner Ausreißer |
   | **C** falscher Typ | legitimer zweiter Typ: mit `\|` ergänzen (z. B. `\| null`) | Ausreißer, z. B. `ja` statt `true` |

   Bleibt die Einordnung unklar, den Nutzer fragen (AskUserQuestion) und dabei die konkreten Stellen nennen. Nicht raten.
3. Vorlage bearbeiten (Edit), ausrichten (`-Align`), erneut prüfen, bis A bis C nur noch gemeldete Dateifehler enthalten.
4. Bestehende Vorlagenfelder nie löschen, auch wenn D sie meldet. Nur nennen.
5. Für den Prüfbericht festhalten:
   - Vorlagenänderungen (Feld, Änderung, Grund).
   - Dateifehler mit `datei:zeile`.
   - Hinweise aus D.
   - Ob die Dateien jetzt zur Vorlage passen.

## Ablauf: ER-Diagramm

Die Regeln stehen in `C:\Users\der-m\.claude\skills\strukturvorlage\er-diagramm-regeln.md`. Vor dem ersten Diagramm einer Sitzung lesen.

1. Erzeugen: `-Template "<vorlage>" -Mermaid "ergebnisse\<vorhaben>-er.md" -Root <Name>`.
   - `-Root` ist der fachliche Name des Dokuments (z. B. `Connector_Mapping`). Steht er nicht fest, den Vorhabennamen nehmen.
   - Den gewählten Namen im Prüfbericht nennen, damit er bei späteren Läufen gleich bleibt.
   - Bei `.md` steht das Diagramm in einem ```` ```mermaid ````-Block, sonst als reines Mermaid.
2. Ausgabe prüfen:
   - Die Abdeckung muss „N von N“ sein.
   - Meldungen `NICHT ABBILDBAR` (Exit-Code 2) dem Nutzer nennen. Entweder die Vorlage anpassen (z. B. Mischtyp auflösen) oder die Lücke in den Regeln ansprechen. Die Regeln nicht still umgehen.
3. Für den Prüfbericht festhalten: Anzahl der Entitäten und Beziehungen, Abdeckung und Meldungen. Ergänzende Regeln, die gegriffen haben, kurz nennen, z. B. umbenannte Entitäten nach E8.

## Grenzen des Skripts

- Nicht unterstützt: Anker/Aliase, mehrzeilige Plain-Scalars, komplexe Schlüssel (`? ...`).
- Block-Scalars (`|`, `>`) werden als `string` erkannt.
- Datumswerte gelten als `string`.
- Fachliche Querbezüge (z. B. „verweist auf einen Eintrag in X“) prüft es nicht. Wo leicht möglich, stichprobenartig selbst prüfen.

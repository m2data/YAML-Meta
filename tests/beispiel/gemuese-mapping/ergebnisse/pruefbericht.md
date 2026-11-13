# Prüfbericht gemuese-mapping

Stand: 2026-11-13 17:05 · Lauf: Vorlage geprüft

Eingang: `eingang/gemuese-mapping.yaml` (2345 Zeilen)

Vorlage: `vorlage/gemuese-mapping-strukturvorlage.yaml`

Ergebnis: **passt zur Vorlage**

> Anonymisiertes Beispiel: Tabellen- und Spaltennamen sind Lebensmittel, Funktionen sind nach bekannten Berichten benannt, schema.org ersetzt die ursprüngliche Ontologie. Die Struktur entspricht 1:1 einem echten Connector-Mapping.

## Änderungen an der Vorlage

keine

## Fehler in den Eingangsdateien

keine

## Hinweise

- `link_tabellen.<Link-Tabelle>.aktiv` (Vorlage Z. 65) kommt in keiner Datei vor. Das Feld ist nur im Dateikopf beschrieben und deshalb optional.
- `gemuese-mapping.yaml:2336`: Die Link-Tabelle verweist auf `MANGOLD_GEHACKT_ID`. Diese Spalte wird am Knoten nicht übertragen (`~`, Z. 1609), die Kante hat damit kein Zielattribut.

## ER-Diagramm

`ergebnisse/gemuese-mapping-er.md`, Wurzelentität `Gemuese_Mapping`, Leserichtung `direction LR`

19 Entitäten, 18 Beziehungen, Abdeckung 78 von 78; nicht abbildbar: keine

Angewandte ergänzende Regeln:
- E5: `knoten`, `quell_tabellen`, `spalten`, `lookup_tabellen` und `link_tabellen` bilden keine eigene Entität.
- E8: Gleiche Namen sind mit Präfix eindeutig gemacht: `Quelltabelle_Quellspalte`, `ergaenzt_aus_Quellspalte`, `Schema_Typ_kanten`, `Link_Tabelle_kanten` sowie die drei `…_verweist_auf`.

```mermaid
erDiagram
    direction LR
    Gemuese_Mapping {
        string connector "Name des Connectors"
    }
    Lookup_Tabelle {
        string Lookup_Tabelle PK
        string schluessel "Schlüsselspalte"
        string wert "Typ: string | null; Wertspalte; ~ = mehrere Spalten, siehe Mapper"
        integer leer_bei "optional; Schlüsselwert, der als 'kein Wert' gilt, z. B. -1"
    }
    Schema_Typ {
        string Schema_Typ PK "Knotentyp im Graph, z. B. schema:Person"
    }
    Quelltabelle {
        string Quelltabelle PK
        string primaerschluessel "Spalte aus spalten"
    }
    Quelltabelle_Quellspalte {
        string Quellspalte PK
        string wert "Typ: string | list[string] | null; schema:... Schema-Eigenschaft, /... freies Attribut, Liste = mehrere Attribute, ~ = nicht übertragen"
    }
    ergaenzt_aus {
        string tabelle
        string primaerschluessel
        string connect_filter "welche Zeile verwendet wird; Bedingung im SQL-Stil"
    }
    ergaenzt_aus_Quellspalte {
        string Quellspalte PK
        string wert "Typ: string | list[string] | null; wie spalten der Quelltabelle"
    }
    kopiert_von_knoten {
        string spalte "Schlüsselspalte in dieser Tabelle"
        string tabelle "Quelltabelle des anderen Knotens"
        string schluessel "Schlüsselspalte der anderen Tabelle"
        string wert "Wertspalte der anderen Tabelle"
        string knoten "der andere Knoten"
        string attribut "Attribut des anderen Knotens, das aus wert befüllt wird"
        string ziel "Attribut an diesem Knoten, in das der Wert kopiert wird"
    }
    lookups {
        string spalte "Schlüsselspalte"
        string tabelle "Eintrag aus lookup_tabellen"
        string ziel "Attribut am Knoten"
        string ueber "optional; Zwischenschritt(e) vor der Suche in der Lookup-Tabelle"
        boolean mehrfach "optional; true = liefert eine Liste, mehrere Zeilen je Schlüssel"
        boolean zusammengesetzt "optional; true = Wert wird im Code mit anderen Werten kombiniert"
    }
    Schema_Typ_kanten {
        string von "Startknoten"
        string verb "Schema-Beziehung, z. B. schema:memberOf"
        string nach "Zielknoten"
        string bedingung "optional; Kante wird nur gebildet, wenn die Bedingung gilt"
        string ueber "optional; ID wird erst über diesen Lookup ermittelt"
    }
    fremdschluessel {
        string tabelle "Quelltabelle dieses Knotens"
        string spalte
        string attribut
    }
    Schema_Typ_kanten_verweist_auf {
        string tabelle
        string spalte
        string attribut
    }
    Link_Tabelle {
        string Link_Tabelle PK
        string primaerschluessel
        string verarbeitet_in "Funktion im Connector, die die Kanten anlegt"
        boolean aktiv "optional; false = Funktion wird nirgends aufgerufen, Tabelle zieht derzeit keine Kante"
    }
    Link_Tabelle_kanten {
        string von "Startknoten"
        string verb "Schema-Beziehung"
        string nach "Zielknoten"
        string bedingung "optional; Kante wird nur gebildet, wenn die Bedingung gilt"
    }
    von_schluessel {
        string spalte
    }
    von_schluessel_verweist_auf {
        string tabelle
        string spalte
        string attribut "Typ: string | null; ~ = Spalte wird am Knoten nicht übertragen"
    }
    nach_schluessel {
        string spalte
    }
    nach_schluessel_verweist_auf {
        string tabelle
        string spalte
        string attribut "Typ: string | null; ~ = Spalte wird am Knoten nicht übertragen"
    }
    gueltigkeit {
        string von "Spalte mit dem Beginn"
        string bis "Spalte mit dem Ende"
    }
    Gemuese_Mapping ||--o{ Lookup_Tabelle : "lookup_tabellen"
    Gemuese_Mapping ||--|{ Schema_Typ : "knoten"
    Schema_Typ ||--|{ Quelltabelle : "quell_tabellen"
    Quelltabelle ||--|{ Quelltabelle_Quellspalte : "spalten"
    Quelltabelle ||--o{ ergaenzt_aus : "ergaenzt_aus"
    ergaenzt_aus ||--|{ ergaenzt_aus_Quellspalte : "spalten"
    Quelltabelle ||--o{ kopiert_von_knoten : "kopiert_von_knoten"
    Quelltabelle ||--o{ lookups : "lookups"
    Schema_Typ ||--o{ Schema_Typ_kanten : "kanten"
    Schema_Typ_kanten ||--|| fremdschluessel : "fremdschluessel"
    Schema_Typ_kanten ||--|| Schema_Typ_kanten_verweist_auf : "verweist_auf"
    Gemuese_Mapping ||--o{ Link_Tabelle : "link_tabellen"
    Link_Tabelle ||--|{ Link_Tabelle_kanten : "kanten"
    Link_Tabelle_kanten ||--|| von_schluessel : "von_schluessel"
    von_schluessel ||--|| von_schluessel_verweist_auf : "verweist_auf"
    Link_Tabelle_kanten ||--|| nach_schluessel : "nach_schluessel"
    nach_schluessel ||--|| nach_schluessel_verweist_auf : "verweist_auf"
    Link_Tabelle_kanten ||--o| gueltigkeit : "gueltigkeit"
```

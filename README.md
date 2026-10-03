# SailLog

Ein Segel-Logbuch für Garmin-Uhren. Die App zeichnet den Törn als
normale Segelaktivität auf, hält Manöver, Wind und Wetter als Einträge fest
und bringt eine Ankerwache mit. Das fertige Protokoll lässt sich aufs Handy
schicken.

Alles auf der Uhr ist englisch beschriftet — diese Anleitung nennt die
Einträge so, wie sie auf dem Display stehen.

| | |
|---|---|
| Geräte | Forerunner 955, fēnix 8 43 mm, Forerunner 970 |
| Aktivität | Sailing (erscheint so in Garmin Connect) |
| Einheiten | Knoten, Seemeilen, Grad |
| Koordinaten | Grad und Dezimalminuten, z. B. `47°12.345' N` |
| Version | v0.9.0 |

---

## Die Tasten

Keine dieser Uhren hat eine **eigene Lap-Taste** — Lap *ist* die
Back-Taste unten rechts. Das prägt die ganze Bedienung. Die Tasten sitzen
auf allen drei Uhren gleich:

| Taste | Was sie tut |
|---|---|
| **Start** (oben rechts) | Ereignismenü öffnen; in Menüs: auswählen |
| **Back / Lap** (unten rechts) | **Wegpunkt setzen**; in Menüs: zurück |
| **Up** (oben links) | Hauptmenü öffnen |
| **Down** (unten links) | Seite wechseln: Daten → Protokoll → Ankerwache |

> **Wichtig:** Während einer laufenden Aufzeichnung beendet Back die App
> **nicht**. Das ist Absicht — sonst wäre der Törn bei einem Fehlgriff weg.
> Beendet wird über *Hauptmenü → Stop and save* oder *Discard*.

Ein **Wischen nach rechts** setzt ebenfalls einen Wegpunkt. Die Uhr meldet
Wischer und Back-Taste als dasselbe Ereignis, die App kann sie nicht
unterscheiden. Wer das an Bord stört, sperrt den Touchscreen in den
Uhreinstellungen.

---

## Die Hauptanzeige

```
        GPS                 12:45
                             ☀↓ 20:31

     SOG            COG
     5.2            091
                   ∠ +42

          2.10 nm

   LEG   5.4   088
    -1   4.9   134
    -2   5.1   090

    1013 hPa ↘   🌓   ☀↓ 20:31
```

- **GPS** oben links — grün bei Empfang, sonst grau und durchgestrichen.
  Ein eigenes „REC" gibt es nicht: dass aufgezeichnet wird, sieht man
  daran, dass die Werte laufen.
- **Pausiert** legt sich ein gelb-oranger Balken quer über die Anzeige und
  streicht SOG und COG durch, mit *paused* in der Mitte. Beide Zahlen
  bleiben lesbar — der Balken sagt nur, dass sie gerade nicht gelten. Eine
  Pause sieht sonst aus wie eine Flaute: die Zahlen stehen einfach still.
- **SOG** Fahrt über Grund in Knoten, **COG** Kurs über Grund in Grad.
  Beide gleich gross — beim Segeln ist keiner von beiden die Hauptzahl.
- **∠** darunter ist der **Wende- oder Halsenwinkel**: der aktuelle Kurs
  gegen den Durchschnittskurs des vorherigen Schlags. Grün und Plus heisst
  Steuerbord, rot und Minus Backbord.
- **Distance** ist die Gesamtstrecke des Törns in Seemeilen.
- **LEG / -1 / -2** sind die Durchschnittswerte des laufenden Schlags und
  der beiden davor: Fahrt und Kurs.
- Unten **Luftdruck mit Tendenzpfeil** (über drei Stunden, wie im
  Seewetterbericht — fallender Druck ist rot), die **Mondphase** und das
  **nächste Sonnenereignis** mit Pfeil hoch oder runter.

Bei unter 0.5 Knoten zeigt COG `---°`. Das GPS-Heading ist bei dieser
Geschwindigkeit nur noch Rauschen.

---

## Abläufe

### 1. Einen Törn aufzeichnen

1. SailLog aus der Aktivitätsliste starten.
2. Warten, bis **GPS** oben links grün ist.
3. **Up** → *Start recording*. Ein grünes Symbol bestätigt den Start.
4. Segeln. Die Anzeige läuft mit.
5. Am Ende **Up** → *Stop and save*.

Die Aktivität liegt danach wie jede andere in Garmin Connect, mit Track
und Segel-Sportart. Pausieren geht über *Up → Pause*, weiter mit *Resume*.

Wer die Aufzeichnung verwerfen will: *Up → Discard*. Die App fragt vorher
nach — verwerfen lässt sich nicht rückgängig machen.

### 2. Einen Wegpunkt setzen

1. **Back / Lap** drücken.
2. Die Uhr vibriert kurz und zeigt `Waypoint 3`.

Der Eintrag steht sofort im Protokoll, mit Position, Uhrzeit und den
Durchschnittswerten des gerade beendeten Schlags.

### 3. Ein Manöver nachreichen

An Deck drückt man die Lap-Taste mitten im Manöver und hat dann die Hände
frei. Deshalb lässt sich das Manöver **nachträglich** benennen:

1. **Back / Lap** drücken — der Wegpunkt ist gesetzt.
2. Am unteren Rand erscheint ein gelber Hinweis mit Pfeil nach unten.
   Er steht **60 Sekunden** lang.
3. **Down** drücken → die Auswahlliste öffnet sich.
4. Mit **Down** und **Up** blättern: Tack, Jibe, Reef in, Reef out,
   Sails up, Sails down, Engine on, Engine off, Anchor down, Anchor up,
   Note.
5. **Start** übernimmt, **Back** bricht ab.

Der bestehende Wegpunkt wird dabei **umbenannt**, es entsteht kein zweiter
Eintrag. Drückt man kein Down, bleibt es schlicht ein Wegpunkt.

*Mann über Bord* fehlt in dieser Liste mit Absicht — ein versehentliches
Down soll keinen MOB auslösen.

### 4. Ein Manöver ohne Lap eintragen

1. **Start** drücken. Das volle Ereignismenü öffnet sich.
2. Eintrag wählen. Ganz oben steht **MOB**.

### 5. Wind eintragen

1. **Up** → *Log wind*.
2. **Wind from**: mit Up/Down die Richtung in 10°-Schritten einstellen
   (die Richtung, aus der es weht). **Start** weiter.
3. **Wind force**: mit Up/Down die Stärke in Beaufort wählen.
   **Start** speichert.

Wind ist eine **Beobachtung, kein Wegpunkt** — der Eintrag beendet keinen
Schlag und taucht in der Leg-Rechnung nicht auf.

### 6. Wetter eintragen

1. **Up** → *Log weather*.
2. Eine der sechs Lagen wählen: Clear, Partly cloudy, Overcast, Rain,
   Fog, Thunderstorm.

Ebenfalls eine Beobachtung, kein Wegpunkt.

### 7. Mann über Bord

1. **Up** → **MOB** steht ganz oben im Hauptmenü.
2. Die Position wird sofort festgehalten, und die Positionsansicht öffnet
   sich von selbst.
3. Sie zeigt die Koordinaten gross in Gelb, dazu **Peilung und Entfernung
   zurück** und einen Pfeil, der laufend nachgeführt wird.

Der Pfeil zeigt die Richtung **relativ zum eigenen Kurs** — oben heisst
„geradeaus weiter". Steht das Boot und es gibt keinen Kurs über Grund, ist
der Kreis nordorientiert; ein `N` sagt das dann auch.

MOB funktioniert **auch ohne laufende Aufzeichnung**. Im Notfall darf die
Uhr nicht erst nach dem Aufnahmestatus fragen.

Unter 5 Metern Abstand zeigt die Ansicht `---°` statt einer Peilung. Aus
zwei fast gleichen Koordinaten ist die Richtung reines Rauschen — und das
ist direkt nach dem Auslösen der Normalfall.

### 8. Ankern und die Ankerwache setzen

1. Wenn der Anker fällt: **Back / Lap**, dann **Down** → *Anchor down*.
   (Oder **Start** → *Anchor down*.)
2. Die Positionsansicht öffnet sich mit dem Ankerplatz. Am rechten Rand
   markiert ein Bogen die **Start**-Taste.
3. **Start**, dann entscheiden, was mit der Aufzeichnung passiert:
   - *Start anchor watch* / **& pause recording** — der Mittagsstopp.
     Die Aktivität bleibt offen, morgen geht derselbe Törn weiter.
   - *Start anchor watch* / **& save recording** — der Hafen am Abend.
     Die Aktivität wird abgeschlossen und liegt in Garmin Connect.
4. **Swing radius** einstellen: Up/Down in 10-m-Schritten, 20 bis 200 m.
   Der Kreis darunter zeigt die Weite im Verhältnis zum Maximum.
5. **Start** bestätigt. Die Anzeige springt auf die Ankerseite.

Beide Einträge heissen gleich — der Unterschied steht in der zweiten
Zeile. Die Wache ist in beiden Fällen dieselbe.

Weiterlaufen lassen kann man die Aufzeichnung nicht: sie würde das
Schwojen die ganze Nacht als gefahrene Strecke eintragen. **Pausieren** ist
der kurze Stopp, **Speichern** die Nacht — eine pausierte Aufzeichnung
müsste sonst durchhalten, bis der Anker wieder hochkommt, und der Akku
hält nicht immer so lange.

Erst das **Bestätigen des Radius** macht es wahr. Mit Back kommt man bis
dahin ohne Folgen heraus.

Die Ankerseite zeigt Norden oben: den Ankerplatz als gelbes Kreuz in der
Mitte, den Schwojkreis, das Boot als weissen Punkt und den zurückgelegten
Weg als blaue Linie. Unten stehen Abstand und Radius in Metern, oben der
**Akkustand** — die Wache läuft über Nacht und taugt nur so lange wie der
Akku.

Die Wache läuft **unabhängig von der Aufzeichnung**. Man ankert oft, wenn
die Aktivität längst gespeichert ist; auch dann lässt sie sich aus dem
Protokoll heraus starten (siehe 12.).

**Ankerplatz und Radius überleben einen Neustart der App.** Der
Schwojverlauf nicht — der ist Anschauung, keine Aufzeichnung.

### 9. Wenn der Anker slippt

1. Verlässt das Boot den Kreis, **vibriert die Uhr**. Kreis und Bootspunkt
   werden rot.
2. Nach einer halben Minute kommt zusätzlich ein **Alarmton**. Ein kurzer
   GPS-Ausreisser soll niemanden aus der Koje holen; wer die Uhr trägt,
   merkt vorher schon das Rütteln.
3. Der Alarm wiederholt sich alle paar Sekunden, solange das Boot draussen
   ist.
4. **Start** → *Acknowledge alarm* stellt ihn still.

Quittiert bleibt er still, **bis das Boot in den Kreis zurückkehrt und ihn
erneut verlässt**. Der Alarm ist also nicht für immer weg.

Den Kreis nachträglich ändern: **Start** → *Change swing radius*.
Ankerplatz und bisheriger Verlauf bleiben dabei erhalten.

### 10. Anker auf

1. **Start** → *Anchor up*. Das schreibt den Eintrag *Anchor up* ins
   Protokoll und beendet die Wache.
2. Die zweite Zeile sagt, was sonst noch passiert:
   - **& stop watch, resume** — die pausierte Aufzeichnung läuft wieder
     an. Wer den Anker aufnimmt, fährt weiter.
   - **& stop anchor watch** — sonst. Es gibt nichts fortzusetzen, etwa
     weil die Aktivität beim Setzen der Wache gespeichert wurde.

Der Eintrag *Anchor up* kommt ins Protokoll, auch wenn keine Aufzeichnung
mehr läuft — sonst hätte der Törn ein *Anchor down* ohne Gegenstück. In der
FIT-Datei steht er dann nicht mehr, die ist ja schon geschrieben.

Nur wer die Wache **ohne jede Aufzeichnung** gesetzt hat, findet hier
*Stop anchor watch*: es gibt dann keinen Törn, zu dem der Eintrag
gehören würde.

### 11. Das Protokoll ansehen

1. **Down** auf der Datenseite → die letzten Einträge erscheinen.
2. Weiter **Down** blättert nach unten; am Listenende geht es zurück zu
   den Daten.
3. **Start** auf einem Eintrag öffnet die Detailansicht mit Position,
   Uhrzeit und den Werten des Schlags.

Das Protokoll fasst **300 Einträge**. Ist es voll, fällt der älteste weg.

### 12. Die Ankerwache aus dem Protokoll starten

Auch nachträglich — etwa wenn die Aktivität schon gespeichert ist:

1. **Up** → *Watch log book* (oder *Previous trips / logs* für einen
   früheren Törn).
2. Den Eintrag **Anchor down** auswählen.
3. **Start** → *Start anchor watch*.
4. Radius bestätigen. Die Anzeige springt auf die Ankerseite.

### 13. Das Protokoll aufs Handy schicken

1. Einmalig: **Up** → *Log address*. Die Uhr zeigt einen **QR-Code** und
   darunter die Adresse im Klartext.
2. Den Code mit dem Handy scannen — oder die Adresse in der
   [ntfy](https://ntfy.sh)-App als Thema eintragen.
3. **Up** → *Send log*. Nach ein paar Sekunden meldet die Uhr *Sent*.

Das Protokoll kommt als Tabelle an:

```
      SOG       COG       Dist
────────────────────────────────
21:12 ▸ Sails up
  1   5.2 kn    091°      2.10 nm
22:30 ▸ Tack
  2   5.9 kn    043°      0.87 nm
22:40 ▸ Wind     270° 4 Bft
──────────── 22.09. ────────────
```

Die Werte unter einem Manöver gehören zu dem Schlag, den es **eröffnet**.

Der Versand läuft über die Internetverbindung des Handys. Ohne
Handyverbindung geht es nicht — das ist ein „wieder-im-Hafen"-Feature,
keine Live-Übertragung.

### 14. Frühere Törns

1. **Up** → *Previous trips / logs*.
2. Einen Törn wählen: *Show log* zeigt ihn, *Send log* schickt ihn nach.

Beim Start einer neuen Aufzeichnung wandert das bisherige Protokoll
automatisch ins Archiv. Aufbewahrt werden die **letzten acht Törns**.

---

## Einstellungen

In Garmin Connect unter den App-Einstellungen:

| Einstellung | Bedeutung |
|---|---|
| **ntfy topic** | Eigener Themenname. Leer lassen — dann leitet die App einen aus der Geräte-Kennung ab, der pro Uhr gleich bleibt und sich von anderen Uhren unterscheidet. |
| **ntfy token** | Zugriffstoken (`tk_…`). Ohne Token muss das Thema offen sein. |

> **Zum Mitlesen:** Ohne Token kann jeder das Protokoll lesen, der den
> Themennamen kennt — und darin stehen Positionen. Der abgeleitete Name ist
> acht Zeichen lang und damit nicht zu erraten, aber ein Token ist der
> sicherere Weg.

---

## Akku

Die Ankerwache läuft über Nacht, deshalb:

- Der **Akkustand steht oben auf der Ankerseite**, mit Symbol.
- Bei **10 %** warnt die Uhr **einmalig** mit Vibration und Ton. Einmalig,
  weil sich am leeren Akku nachts vor Anker nichts mehr ändern lässt.
- Unterwegs läuft das GPS in Garmins Sparbetriebsart (SatIQ). **Während der
  Ankerwache schaltet es auf Mehrband um** — dort entscheiden ein paar
  Meter Streuung darüber, ob der Alarm zu Recht losgeht.

Der **Pulssensor** wird von der App nicht angefordert. Dass die Uhr ihn
während einer Aktivität aufzeichnet, lässt sich nur in den
Geräteeinstellungen abschalten.

---

## Installation

Die App ist nicht im Connect IQ Store, sie wird von Hand aufgespielt:

1. Uhr per USB anschliessen — sie meldet sich als Massenspeicher.
2. Die Datei zur eigenen Uhr — `SailLog-fr955.prg`,
   `SailLog-fenix843mm.prg` oder `SailLog-fr970.prg` — nach `GARMIN/APPS/`
   kopieren.
3. Auswerfen, Kabel ziehen. Die App steht dann in der Aktivitätsliste.

Selbst bauen (Connect IQ SDK und ein Developer Key nötig):

```bash
SDK=~/Library/Application\ Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-9.2.0-2026-06-09-92a1605b2

for d in fr955 fenix843mm fr970; do
  "$SDK/bin/monkeyc" -o bin/SailLog-$d.prg -f monkey.jungle \
      -y ~/developer_key -d $d -r -O 2 -w
done
```

Technische Hintergründe stehen in [CLAUDE.md](SailLog/CLAUDE.md).

---

## Was man wissen sollte

- **Die Werte im Protokoll sind Durchschnittswerte des Schlags**, nicht die
  Momentanwerte beim Tastendruck. Man drückt die Lap-Taste meist mitten im
  Manöver — der Momentanwert wäre dann der Kurs *während* der Wende.
- **Der Durchschnittskurs wird über Vektoren gemittelt**, nicht
  arithmetisch. Sonst ergäben 350° und 10° zusammen 180°, also die
  Gegenrichtung.
- **Die Entfernung** steht unter einer Kabellänge (185 m) in Metern,
  darüber in Seemeilen.
- **Der QR-Code** wird auf der fēnix 8 und der Forerunner 970 vom System
  erzeugt, auf der Forerunner 955 von der App selbst — die hat die nötige
  Funktion noch nicht.

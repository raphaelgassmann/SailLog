# SailLog

Connect IQ Watch-App in Monkey C: Segelaktivität aufzeichnen, Wegpunkte per
Lap-Taste setzen und Segelmanöver als Events protokollieren.

## Zielgeräte

**Garmin Forerunner 955** (`fr955`) ist das Hauptgerät: darauf ist die
Anzeige entworfen und ausgemessen, und ihre Masse stehen überall im Code
als „auf der fr955 gemessen". **Alle drei Geräte sind auf der Uhr selbst
geprüft**, nicht nur im Simulator.

| | fr955 | fenix843mm | fr970 |
|---|---|---|---|
| Gerät | Forerunner 955 | fēnix 8 43 mm | Forerunner 970 |
| Display | 260×260 | 416×416 | 454×454 |
| | MIP, 8 bit (64 Farben) | AMOLED, 16 bit | AMOLED, 16 bit |
| Connect IQ | 5.2.0 | 6.0.2 | 6.0.2 |
| `ScanCode` (QR) | nein | ja | ja |

Gemeinsam haben alle drei, was die App braucht: rundes Display, dieselben
fünf Eingaben, Touch mit `SWIPE_RIGHT` als `onBack`, Barometer in der
`SensorHistory`, SatIQ und Mehrband beim GPS, 768 KB RAM und 10 MB
`Application.Storage`. `minApiLevel` im Manifest bleibt bei 5.0.0 — nach
der höchsten Version zu greifen würde die fr955 ausschliessen.

Die Anzeige rechnet in Anteilen von `dc.getHeight()` und skaliert dadurch
mit; feste Masse laufen durch `Scale.px`. Wie ein weiteres Gerät dazukommt,
steht unter [Drei Zielgeräte](#drei-zielgeräte).

## Tastenbelegung

Die Forerunner 955 hat **keine eigene Lap-Taste** — Lap *ist* die Back-Taste.
Connect IQ sieht diese fünf Eingaben:

| Taste | Behavior |
|---|---|
| Start/Stop (oben rechts) | `onSelect()` |
| Back/Lap (unten rechts) | `onBack()` |
| Up | `onPreviousPage()` |
| Up **lang** | `onMenu()` |
| Down | `onNextPage()` |

### Reihenfolge der Callbacks — hier ist schon einmal Zeit draufgegangen

Bei einem `BehaviorDelegate` läuft **zuerst die Behavior-Funktion**
(`onBack`, `onMenu`, `onSelect` …). Nur wenn die `false` zurückgibt, wird
danach noch `onKey()` mit dem rohen Tastendruck aufgerufen. Aus der SDK-Doku
zu `BehaviorDelegate`:

> If a BehaviorDelegate returns true for a function (indicating the input was
> used) then the InputDelegate function that corresponds to the behavior will
> not be called.

Tastenlogik gehört deshalb in die Behavior-Funktionen. `onKey()` taugt nur als
Auffangnetz für Fälle, die keine Behavior-Funktion beansprucht hat.

Belegung pro Zustand:

| Zustand | Select | Back/Lap | Up | Down |
|---|---|---|---|---|
| Datenseite, keine Aufnahme | Aufnahme starten | **App verlassen** | Hauptmenü | Protokoll zeigen |
| Datenseite, Aufnahme läuft | volles Ereignismenü | **Wegpunkt** | Hauptmenü | Protokoll zeigen |
| Datenseite, pausiert | volles Ereignismenü | **Wegpunkt** | Hauptmenü | Protokoll zeigen |
| **Bis 60 s nach einem Lap** | volles Ereignismenü | Wegpunkt | Hauptmenü | **Ereignisauswahl** |
| Protokollseite | volles Ereignismenü | zurück zu den Daten | Hauptmenü | weiterblättern |
| Menüs / Ansichten | Auswählen | Zurück | Scrollen | Scrollen |

**Up öffnet das Hauptmenü direkt**, kein langes Halten. `onMenu()` (langes
Up) bleibt als Auffangnetz bestehen, ist aber nicht mehr der Hauptweg.

**Down führt im Kreis:** Daten → Protokoll → weiterblättern → am Listenende
zurück zu den Daten. `SailLogModel.scrollLog()` liefert `false`, wenn das
Ende erreicht ist. Auf der Protokollseite setzt Back keinen Wegpunkt,
sondern geht zurück zu den Daten.

### Mann über Bord

MOB steht **ganz oben im Hauptmenü** und ist damit in jedem Zustand mit
einem langen Druck auf Up erreichbar — auch **ohne laufende Aufzeichnung**.
Im Notfall darf die Uhr nicht erst nach dem Aufnahmestatus fragen.
`SailLogModel.addEvent()` lässt MOB als einzigen Typ auch im Leerlauf durch;
ohne Session entstehen dann kein Lap und keine FIT-Einträge, aber die
Position steht im Protokoll und die Peilung funktioniert.

MOB steht zusätzlich oben im vollen Ereignismenü (Start-Taste während der
Aufzeichnung). In der Schnellauswahl nach dem Lap fehlt es bewusst, damit
kein versehentlicher Down-Druck einen MOB auslöst.

### Schnellauswahl nach dem Lap

Der Ablauf an Deck: Lap drücken, dann optional das Manöver nachreichen.

1. Lap-Taste → Wegpunkt wird **sofort** angelegt, `session.addLap()` läuft
2. **60 Sekunden** lang steht am unteren Rand ein gelber Kasten mit einem
   gezeichneten Pfeil nach unten und dem Wort `Ereignis`
3. **Down** in dieser Zeit → [QuickEventView](source/Views/QuickEventView.mc)
   öffnet sich. Down/Up blättern, **Start** übernimmt, **Back** bricht ab.
4. Kein Down → Hinweis verschwindet, der Eintrag bleibt ein Wegpunkt

Sobald ein Ereignis **gewählt** ist, endet das Fenster: der Hinweis
verschwindet und Down schaltet wieder die Seite um. Die Minute ist die Frist
zum Nachreichen, nicht zum beliebig langen Herumkorrigieren.

Nichts bestätigt sich von selbst. Der `QuickEventView` schliesst sich nur
nach 60 s **ohne jeden Tastendruck**, damit er nicht unbemerkt die
Hauptanzeige verdeckt; jeder Druck setzt diese Frist zurück.

Warum die Auswahl **kein `Menu2`** ist: `Menu2` verrät nicht, welcher Eintrag
markiert ist, und lässt kein eigenes Zeichnen zu. Das volle Ereignismenü
(Start-Taste) ist dagegen ein normales `Menu2`.

**Solange das Fenster läuft, schaltet Down nicht die Seite um.** Zum
Blättern zur Protokollseite dient in dieser Zeit die Up-Taste.

Die Auswahl **etikettiert den bestehenden Eintrag um** (`LogBook.retypeLast`),
sie legt keinen zweiten an. Deshalb geht nichts verloren, wenn der Akku
mitten in der Auswahl leer wird — der Wegpunkt steht schon im Protokoll.
Wird ein Wegpunkt zu einem Manöver umetikettiert, gibt er seine laufende
Nummer wieder her, sonst entstünden Lücken in der Zählung.

**„Mann über Bord" fehlt in der Schnellauswahl** — ein versehentlicher
Down-Druck soll keinen MOB auslösen. MOB steht im vollen Ereignismenü
(Start-Taste während der Aufzeichnung) ganz oben.

**Wichtig:** Während einer laufenden Aufzeichnung darf Back die App nicht
beenden. Deshalb setzt `MainDelegate.onBack()` den Wegpunkt und gibt `true`
zurück. Beenden geht dann nur über Menü → Stoppen und speichern / Verwerfen.

**Wischen nach rechts setzt ebenfalls einen Wegpunkt.** Das ist nicht
vermeidbar: die Uhr liefert `SWIPE_RIGHT` als `KEY_ESC` aus, Wischer und
Tastendruck landen beide in `onBack()` und sind dort nicht unterscheidbar.
Die SDK-Doku zu `onBack()` sagt dazu:

> Some devices interpret SWIPE_RIGHT SwipeEvents as KEY_ESC events. On these
> devices, returning false will cause `onKey()` to be called rather than
> `onSwipe()`.

Sollte das an Bord stören, bliebe nur, den Touchscreen während der Aktivität
zu sperren (das macht die Uhr systemseitig) oder Wegpunkte auf eine andere
Taste zu legen.

## Dateistruktur

```
source/
  SailLogApp.mc            App-Einstieg, hält das Model
  Model/SailLogModel.mc    Zustand: Session, GPS, Seiten, Meldungen
  Views/MainView.mc        Live-Anzeige und Protokollseite
  Delegates/MainDelegate.mc      Tastenlogik der Hauptansicht
  Delegates/MainMenuDelegate.mc  Hauptmenü + Verwerfen-Abfrage
  Util/Formatter.mc        Knoten, Seemeilen, Grad, Koordinaten, Zeiten
resources/
  strings/strings.xml      alle sichtbaren Texte, englisch
  settings/                App-Einstellungen (ntfy-Thema und Token)
resources-fr955/drawables/       Launcher-Icon, 40×40
resources-fenix843mm/drawables/  Launcher-Icon, 60×60
resources-fr970/drawables/       Launcher-Icon, 65×65
```

Das Model ist die einzige Stelle, an der sich Zustand ändert. Views lesen nur,
Delegates rufen Model-Methoden auf.

## Protokoll aufs Handy schicken

Menü → *Send log* schickt den laufenden Törn als lesbaren Text an
[ntfy.sh](https://ntfy.sh), wo er als Benachrichtigung auf dem Handy landet
([LogSender](source/Model/LogSender.mc)).

Der Weg führt über `Communications.makeWebRequest`: die Uhr nutzt die
Internetverbindung des Handys, eine eigene Begleit-App braucht es nicht.
Ohne Handyverbindung und Netz geht es nicht — das ist ein
„wieder-im-Hafen"-Feature, keine Live-Übertragung.

**Themenname und Zugriffstoken stehen in den App-Einstellungen** (in Garmin
Connect zu setzen), nicht im Quelltext. Der Token ist ein Passwort: im Code
läge er in jeder Kopie des Repositories und in jedem Build. Ohne Token muss
das Thema offen sein — dann kann jeder mitlesen, der den Namen kennt, und im
Protokoll stehen Positionen.

`makeWebRequest` nimmt als Parameter **nur ein Dictionary**, keinen rohen
Textkörper. Deshalb geht der Text als JSON-Feld `message` an ntfy statt als
`text/plain`.

Der Text ist auf 3000 Zeichen gedeckelt und wird von hinten aufgebaut: passt
nicht alles hinein, fallen die ältesten Zeilen weg, nicht die neuesten.

### QR-Code der Adresse

Menü → *Log address* zeigt die Adresse als QR-Code, damit man sie nicht
abtippen muss ([LogAddressView](source/Views/LogAddressView.mc)). Kodiert
wird `https://ntfy.sh/<Thema>` — mit dem abgeleiteten Namen 31 Zeichen.

**Zwei Wege, je nach Gerät:**

| Gerät | Weg |
|---|---|
| fr970, fenix843mm | `Toybox.ScanCode.createQrCodeImage()`, Fehlerkorrektur M |
| fr955 | eigener Encoder in [Qr](source/Util/QrCode.mc), Stufe L |

`ScanCode` kam erst mit Connect IQ **6.0.0**; die fr955 hat 5.2.0 und steht
auch nicht in der Geräteliste der SDK-Doku. `if (Toybox has :ScanCode)`
fängt das ab — ein `import Toybox.ScanCode` gibt es bewusst **nicht**, das
Modul existiert auf der fr955 gar nicht. Wo es Garmins Erzeuger gibt, hat er
Vorrang: er beherrscht alle Versionen und Stufen.

Klappt beides nicht — etwa weil ein eigener Themenname zu lang ist —, zeigt
die Ansicht die Adresse als Text. Der Code ist die Bequemlichkeit, nicht der
Inhalt.

Gebaut wird er in `onLayout()`, nicht in `onUpdate()`: er hängt nur am
Themennamen, und der ändert sich während der Ansicht nicht.

#### Warum diese Seite weiss ist

Als einzige Ansicht der App. Ein QR-Code braucht rundherum eine helle
Ruhezone von vier Modulen, sonst findet der Scanner seine Kanten nicht. Eine
weisse Karte auf schwarzem Grund ginge auf dem runden Display nicht auf:
ihre Ecken fielen über den Displayrand. So ist die Ruhezone die ganze
übrige Fläche.

Die Masse sind auf der fr955 ausgemessen, nicht geschätzt: `CODE_FRACTION`
= 0.50 ergibt 260 · 0.50 = 130, geteilt durch 25 Module **genau 5 Pixel je
Modul**. Mit 0.48 wären es 124 und nach dem Abrunden nur noch 4 — ein
Fünftel kleiner, ohne einen Pixel zu gewinnen. Die Modulbreite muss
ganzzahlig sein, sonst wird das Raster ungleichmässig und Scanner
verschlucken sich daran.

Unter dem Code steht die **vollständige Adresse** als Text. Damit sie
hinpasst, sitzt der Code nicht mittig: `codeTop()` schiebt ihn so weit nach
oben, dass die Zeile darunter ganz aufs runde Display passt — aber nur so
weit, wie die oberen Ecken des Codes ihre Ruhezone behalten. Auf der fr955
ergibt das 55 statt 67, zwölf Pixel höher; die Adresse braucht 177 Pixel und
findet dann 185 vor statt 158. Der Titel darüber passt weiterhin.

Beide Grenzen kommen aus derselben Rechnung: auf einem runden Display ist
die halbe nutzbare Breite auf der Höhe y gleich `sqrt(r² - (y - r)²)`. Eine
feste Prozentzahl der Breite taugt dafür nicht — am unteren Rand liegt sie
um mehr als das Doppelte daneben.

Reicht auch das nicht, etwa bei einem sehr langen eigenen Themennamen,
fällt der Host weg und nur der Name bleibt stehen. Kein grosser Verlust: in
der ntfy-App trägt man ohnehin nur ihn ein.

#### Der eigene Encoder

[Qr](source/Util/QrCode.mc) kann **Byte-Modus, Fehlerkorrektur L,
Versionen 1 bis 3**. Das ist bewusst schmal:

- Bis Version 5 besteht der Datenteil bei Stufe L aus **einem einzigen
  Block**. Ab Version 6 werden es mehrere, die verschränkt werden müssen,
  ab Version 7 kommt ein eigenes Versionsfeld dazu. Beides fällt weg.
- Stufe L statt M hält den Code klein: dieselbe Adresse braucht bei L
  Version 2 (25×25), bei M schon Version 3 (29×29). Auf 260 Pixeln
  entscheidet das über 5 statt 4 Pixel je Modul.

**Zwei Fallen, die beide erst zur Laufzeit auffielen:**

1. **Die Formatinformation muss vor den Daten gezeichnet werden.** Sie
   belegt 31 Module rund um die Suchmuster, und erst `drawFormat()`
   markiert sie als Funktionsmodule. Steht der Aufruf später, hält
   `drawCodewords()` sie für freie Datenplätze — der ganze Datenstrom
   sitzt um 31 Stellen verschoben. Der Code sieht dabei völlig normal aus:
   Suchmuster, Taktmuster, Ausrichtungsmuster und sogar die Formatbits
   stimmen, nur lesen lässt er sich nicht.

2. **Der Watchdog der Uhr bricht bei rund 50 ms durchgehender Rechnung
   ab.** Gemessen auf der fr955: V1 19 ms, V2 29 ms, V3 48 ms, V4 bricht
   ab — der Aufwand wächst mit dem Quadrat der Kantenlänge. Deshalb
   `MAX_VERSION = 3`. Und deshalb **keine Maskensuche**: eine einzige
   Maskenbewertung kostet 26 ms, alle acht über 200 ms. Die Maske ist
   fest (`MASK = 0`, Schachbrett). Das ist normgerecht — welche Maske
   verwendet wurde, steht in der Formatinformation, jeder Scanner rechnet
   sie heraus; die Bewertung dient allein dazu, ungünstige Muster zu
   meiden.

Modulkonstanten gehören in Monkey C **nicht in innere Schleifen** — jeder
Zugriff ist eine Symbolsuche. Ein `FINDER_WINDOW` in der innersten Schleife
hat für sich allein schon den Watchdog ausgelöst.

#### Wie der Encoder geprüft wurde

Ohne Gegenprobe ist ein QR-Code nicht zu beurteilen — man sieht ihm nicht
an, ob er stimmt. macOS liefert beides, was dafür nötig ist:

```bash
# Referenz erzeugen (CoreImage) und Decoder pruefen
swift qrgen.swift "https://ntfy.sh/SailLogxxxxxxxx" L ref.png
swift qrdecode.swift ref.png

# Eigene Matrix: im Simulator zeilenweise ausgeben lassen,
# mit PIL rendern, decodieren
swift qrdecode.swift mine.png
```

Geprüft wurden alle drei Versionen (17, 31 und 52 Zeichen → 21×21, 25×25,
29×29) sowie die Ablehnung zu langer Adressen. Zusätzlich wurde das
**gerenderte Display** nachgebaut — 260×260, Module zu 5 Pixeln ab (67,67),
runde Lünette — und ebenfalls decodiert.

Die Ausgabe der Matrix muss **zeilenweise über einen Timer** laufen: 625
Zeichen in einem Rutsch zusammenzusetzen löst selbst den Watchdog aus.

### Format des Protokolls

Als Tabelle in einem Markdown-Codeblock, mit `X-Markdown: true` gesendet.
Der Codeblock ist nötig, weil nur dort monospace gesetzt wird und die
Spalten stehen — **innerhalb eines Codeblocks wird kein Markdown
gerendert**, Fettung ist dort also nicht möglich. Die Tabelle erscheint nur
im ntfy-**Web-App**; die Handy-Apps zeigen weiterhin reinen Text samt
Backticks.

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

Spaltenraster: Zeitangaben auf 0, Leg-Zeilen auf 2, Werte auf 6/16/26,
Koordinaten auf 8, Tabellenbreite 32. Monkey C kann Strings nicht auf eine
Breite auffüllen (`format()` gilt nur für Zahlen), dafür gibt es `pad()`
und `repeat()` in `LogSender`.

**Der Versatz um eins ist Absicht und die fehleranfälligste Stelle:** ein
Protokolleintrag *schliesst* den Schlag ab, der gerade lief — seine Werte
gehören zum Zeitraum davor. In der Tabelle steht die Leg-Zeile aber unter
dem Manöver, das den Schlag *eröffnet*. Die Werte kommen deshalb aus dem
**nächsten** Manövereintrag (`nextManoeuvre`), nicht aus dem aktuellen. Der
letzte, noch laufende Schlag hat keinen Nachfolger und nimmt seine Werte
aus `LegStats`.

## Konventionen

- **Alle sichtbaren Texte sind englisch** und stehen in
  `resources/strings/strings.xml`. Kommentare im Code bleiben deutsch.
  Manöver mit den seemännischen Begriffen: Tack, Jibe, Reef in, Reef out.
- **Einheiten:** Knoten (SOG), Seemeilen (Distanz), Grad (COG).
  Koordinaten als Grad + Dezimalminuten: `47°12.345' N`.
- **COG** kommt aus dem GPS-Heading (Kurs über Grund), **nicht** aus dem
  Kompass — beim Segeln unterscheiden sich die beiden durch Strom und Abdrift.
  Unter 0.5 kn ist das GPS-Heading Rauschen und wird als `---°` angezeigt.
- **Texte** gehören nach `resources/strings/strings.xml`, nicht in den Code.
  Umlaute dort als `ae`/`oe`/`ue` geschrieben, damit die MIP-Schrift sie
  sicher darstellt.
- **Anzeige** wird mit `dc.drawText` gezeichnet, nicht über XML-Layouts —
  auf dem runden Display besser kontrollierbar.
- **Vorsicht mit y-Positionen unterhalb von ~0.80 der Höhe.** Das Display ist
  260 px hoch und rund: bei y = 0.86·h bleiben nur noch gut 30 px, eine
  Textzeile darunter wird zur Pixelreihe. Positionen immer gegen
  `dc.getHeight()` gegenrechnen und die Rundung mitdenken — je weiter oben
  oder unten, desto schmaler die nutzbare Breite.
- Lokale Variablen dürfen in Monkey C **keine** expliziten Typen haben
  (`var x as Number` ist ein Fehler), Klassenfelder und Parameter schon.
- Ein **`const` in einer Klasse ist von aussen nicht lesbar** — weder
  `Klasse.CONST` noch aus einer `static`-Methode derselben Klasse. Nur
  Instanzmethoden kommen daran. Deshalb sind die Feld-Helfer in `LogBook`
  Instanzmethoden, und `buildSummary()` kennt seine Grenze selbst.
- Monkey C kennt **keine Standardwerte für Parameter und kein
  Überladen**. Varianten brauchen eigene Namen, siehe `showMessage` und
  `showMessageDetail`.
- `dc.fillPolygon` erwartet `Array<[Numeric, Numeric]>`, nicht
  `Array<Array<Number>>` — sonst meckert der Typprüfer.
- **`Graphics.getVectorFont({:font => …})` braucht zwingend `:scale`.**
  Ohne den Wert liest die Laufzeit dort null und wirft
  *„Expected Float, given null"* — die App stürzt beim ersten Zeichnen ab,
  ohne Stacktrace. Gedrehte Schrift (`drawAngledText`) geht nur mit einem
  Vektor-Font, Bitmap-Fonts lehnt sie ab.
- **Font-Grössen der Zahlen aufsteigend:** `NUMBER_MILD` (17) <
  `NUMBER_MEDIUM` (23) < `NUMBER_HOT` (26) < `NUMBER_THAI_HOT` (32).
  Eine Fallback-Kette muss absteigend sortiert sein, sonst wird nie die
  grösste passende Schrift gewählt.
- **Nie `popView()` direkt gefolgt von `pushView()`.** Die beiden kommen
  sich in die Quere und die neue Ansicht erscheint gar nicht. Wenn eine
  Ansicht eine andere ersetzen soll, ist `WatchUi.switchToView()` der
  richtige Weg — Back führt von dort auch korrekt eine Ebene tiefer.
  Dieser Fehler hat MOB und die Protokollansicht lahmgelegt.

## Build

Developer Key: `/Users/raphael/Documents/developer_key`
(in VS Code gesetzt unter `monkeyC.developerKeyPath`)

```bash
SDK=~/Library/Application\ Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-9.2.0-2026-06-09-92a1605b2

# Bauen
"$SDK/bin/monkeyc" -o bin/SailLog.prg -f monkey.jungle \
    -y /Users/raphael/Documents/developer_key -d fr955 -w

# Simulator starten, dann App laden
open -a "$SDK/bin/ConnectIQ.app"
"$SDK/bin/monkeydo" bin/SailLog.prg fr955
```

`monkeydo` bleibt im Vordergrund und zeigt `System.println`-Ausgaben und
Stacktraces. In VS Code geht stattdessen F5.

Der Build ist warnungsfrei. Kommt eine Warnung, ist sie neu.

### Build für die Uhr (Sideload)

```bash
"$SDK/bin/monkeyc" -o bin/SailLog.prg -f monkey.jungle \
    -y /Users/raphael/Documents/developer_key -d fr955 -r -O 2 -w
```

`-r` streift Debug-Information ab, `-O 2` optimiert — zusammen rund 28 KB
statt 139 KB. Die Datei `bin/SailLog.prg.debug.xml` entsteht **trotzdem** und
wird gebraucht, um Abstürze auf der Uhr auszuwerten. Nicht löschen.

Installieren: Uhr per USB anschliessen, sie meldet sich als
Massenspeicher. `bin/SailLog.prg` nach `GARMIN/APPS/` kopieren, auswerfen,
Kabel ziehen. Die App steht dann in der Aktivitätsliste.

Stürzt sie auf der Uhr ab, liegt hinterher `GARMIN/APPS/LOGS/CIQ_LOG.YML`
auf dem Gerät. Damit und mit der `debug.xml` lässt sich der Stacktrace
auflösen:

```bash
"$SDK/bin/era" CIQ_LOG.YML bin/SailLog.prg.debug.xml
```

## Stand

- [x] **Etappe 1** — GPS, Session mit `SPORT_SAILING`, Live-Anzeige, Hauptmenü
      mit Starten/Pausieren/Speichern/Verwerfen
- [x] **Etappe 2** — Wegpunkte per Lap-Taste, Vibration, `Application.Storage`
- [x] **Etappe 3** — Schnellauswahl nach dem Lap, volles Ereignismenü,
      Leg-Durchschnittswerte
- [x] **Etappe 4** — scrollbares Protokoll mit Detailansicht,
      Positionsansicht für MOB und Anker, FIT-Developer-Fields

### Hauptanzeige

SOG und COG stehen gleich gross nebeneinander — beim Segeln ist keiner der
beiden die Hauptzahl. Darunter die Gesamtdistanz, dann zwei Zeilen mit
Durchschnittswerten: `LEG` für den laufenden Schlag, `PRV` für den davor.
Die Werte des vorherigen Legs kommen aus dem jüngsten Protokolleintrag —
jeder Eintrag schliesst ein Leg ab, es braucht also keine zweite Ablage.

Die Zahlenschrift wird zur Laufzeit gewählt (`bigValueFont`), gemessen am
**breitestmöglichen** Wert (`88.8` / `888`) und dann behalten.

**`NUMBER_MEDIUM` ist hier das Maximum, und das ist keine Einstellungsfrage.**
Auf der fr955 gemessen: `88.8` braucht 159 px in `NUMBER_THAI_HOT`, 137 px in
`NUMBER_HOT` und 82 px in `NUMBER_MEDIUM`. Zwei Zahlen nebeneinander in HOT
wären 274 px — das Display ist 260 px breit. Grösser ginge nur, wenn SOG nie
zweistellig würde (überlappt sonst ab 10.0 kn) oder die beiden untereinander
stünden. Beides wurde bewusst verworfen. Würde sie am
aktuellen Text gemessen, bekäme `---` eine andere Grösse als `010` — und mit
der Schrift änderte sich die Höhe, wodurch die Beschriftung darunter je nach
Wert verdeckt wird. Die Labelzeile sitzt aus demselben Grund auf
`valueY + getFontHeight(bigFont)` statt auf einem festen Anteil der Höhe.

Rechts unter COG steht der **Wende- oder Halsenwinkel**: der aktuelle COG
gegen den Durchschnittskurs des vorherigen Schlags, als kürzeste
Winkeldifferenz (350° → 010° ergibt +20, nicht −340). Plus und grün heisst
Steuerbord, minus und rot Backbord. Bewusst der Momentanwert und nicht der
Schnitt des laufenden Schlags — nach einer Wende soll sofort stehen, wie
weit gedreht wurde, und ein Durchschnitt zieht den alten Kurs minutenlang mit.

Das Winkelzeichen davor ist **gezeichnet**, nicht gesetzt: U+2220 liegt in
den mathematischen Operatoren, und Garmin beschneidet die Gerätefonts stark.

#### Der Pausenbalken

Pausiert legt sich ein gelb-oranger Streifen quer über die Anzeige und
**durchstreicht SOG und COG** (`MainView.drawPauseBar`). Er sagt beides auf
einmal: es ist Pause, und diese Werte gelten gerade nicht. Vorher stand ein
kleines `PAUSED` über den Zahlen — im Gegenlicht leicht zu übersehen.

Er durchstreicht, er verdeckt nicht. Drei Masse halten das zusammen, alle
drei an der **Oberlänge** der Zahlenschrift (`Graphics.getFontAscent`) und
nicht an `getFontHeight`: die Höhe enthält die Unterlänge, die bei reinen
Ziffern leer bleibt, und mit ihr läge der Streifen *unter* den Zahlen.

| | Wert | auf der fr955 |
|---|---|---|
| Höhe des Streifens | 0.20 der Oberlänge | 8 px von 42 |
| Mitte | `valueY` + 0.55 der Oberlänge | 72, Grundlinie 91 |

Der Schriftzug `paused` steht **hellgrau und kursiv** in einer Lücke in der
Streifenmitte — dort, wo zwischen SOG und COG ohnehin Platz ist. Klein
geschrieben, weil er die Beschriftung des Balkens ist und nicht der Alarm;
die Aufmerksamkeit holt der Streifen.

**Kursiv gibt es nur als Vektor-Font.** Die Bitmap-Fonts des Geräts haben
keine schräge Variante. Die Schnitte heissen je Gerät anders — fr955
`RobotoCondensedRegularItalic`, fenix 8 und fr970 `RobotoItalic` —, deshalb
nimmt `:face` eine **Liste** und wählt den ersten vorhandenen. Hier geht
kein `:font` mit `:scale` wie bei `drawAvgLabel`: abgeleitet würde daraus
der vorhandene Bitmap-Schnitt, und der ist gerade.

**Die Lücke ist die fehleranfälligste Stelle.** Sie wird mit der
Hintergrundfarbe gefüllt, also radiert sie alles weg, was dort schon
gezeichnet ist. Deshalb zwei Grenzen:

- Der freie Streifen wird am **breitestmöglichen** Wert gemessen (`88.8`
  und `888`), nicht am aktuellen — sonst frisst die Lücke Ziffern, sobald
  die Fahrt zweistellig wird, und sie wackelte im Sekundentakt mit.
- Die Lücke wird auf diesen freien Streifen **geklemmt**. Die Luft um den
  Schriftzug ist der Wunsch, die Klemme die Zusage.

Die Schriftgrösse wird gemessen gewählt, absteigend aus vier Stufen:

| Gerät | frei | erlaubt | Schnitt | `paused` |
|---|---|---|---|---|
| fr955 | 44 | 38 | 15 px | 37 |
| fenix843mm | 61 | 53 | 20 px | 56 |
| fr970 | 66 | 56 | 22 px | 62 |

Auf den beiden AMOLED-Uhren passt **keine** Stufe ins Budget: die
Zahlenschrift wächst dort schneller als das Display und lässt anteilig
weniger Lücke. Dann bleibt die kleinste Stufe stehen und die Klemme fängt
den Rest — es bleibt trotzdem Luft. Eine noch kleinere Stufe wäre nicht
besser, sondern nur kleiner.

Nur vier Stufen, keine feine Reihe: jeder Durchlauf legt einen Vektor-Font
an, und das passiert beim ersten Zeichnen der Pause — da ist der Watchdog
nicht weit.

Die Farbe ist **`0xFFAA00`** als Zahl, nicht `COLOR_ORANGE` (0xFF5500, das
ist schon fast rot, und rot heisst in dieser App Backbord oder fallender
Druck) und nicht `COLOR_YELLOW` (0xFFFF00, grell und die Farbe der
Hinweise). `0xFFAA00` liegt **genau auf der 64-Farben-Palette der fr955**:
die kennt je Kanal nur 00, 55, AA und FF, jeder andere Ton bekommt dort ein
Rastermuster. Durchsichtig geht nicht — die fr955 kann kein
Alpha-Blending (`alphaBlendingSupport` false), die beiden AMOLED-Uhren
schon.

Oben links `GPS` — grün bei Empfang, sonst grau und **durchgestrichen**.
Ein durchgestrichenes Wort bleibt auch dann eindeutig, wenn die Sonne den
Farbunterschied schluckt. Ein `REC` gibt es nicht mehr: dass aufgezeichnet
wird, sieht man daran, dass die Werte laufen. Nur die Pause wird gemeldet,
weil sie sonst aussieht wie eine Flaute — siehe
[Der Pausenbalken](#der-pausenbalken).

Rechts die Uhrzeit, darunter das nächste Sonnenereignis mit Symbol —
Sonne plus Pfeil hoch oder runter, statt zweier Symbole, die man erst
auseinanderhalten muss.

Die Fusszeile trägt Luftdruck, Mondphase und das nächste Sonnenereignis.

Für die **Mondphase** gibt es in Connect IQ nichts, sie wird in
`Environment.getMoonPhase()` aus einem bekannten Neumond (6.1.2000 18:14 UTC)
und dem synodischen Monat gerechnet. Gegen die echten Phasen im September
2026 geprüft. Gezeichnet wird sie als dunkle Scheibe, beleuchtete Hälfte und
eine Ellipse als Lichtgrenze, deren Breite dem Kosinus der Phase folgt —
Sichel und Dreiviertelmond ergeben sich daraus von selbst, statt acht Fälle
einzeln zu malen. Ausrichtung für die Nordhalbkugel: zunehmend rechts hell.

Unten Luftdruck mit Tendenzpfeil ([Environment](source/Model/Environment.mc)).
Tendenz über 3 h wie im Seewetterbericht, Schwelle 1 hPa — darunter ist es
Rauschen. **Fallender Druck ist rot**: das ist die Richtung, die auf Wind
hinausläuft. Kein Graf, bewusst.

### Ankerwache

Nach *Anchor down* öffnet **Start** in der Positionsansicht das Ankermenü.
Dort wählt man, was mit der laufenden Aufzeichnung passieren soll; danach
kommt die Einstellung des Schwojkreises (20–200 m in 10-m-Schritten).
Start setzt die Wache, und die Anzeige springt auf die Ankerseite.

#### Zwei Wege in die Wache

Beide starten dieselbe Wache, sie unterscheiden sich nur in der
Aufzeichnung. Im Menü heissen sie gleich, der Unterschied steht in der
zweiten Zeile — genau dort liegt er auch:

| Eintrag | Zweite Zeile | Was mit der Aktivität passiert |
|---|---|---|
| Start anchor watch | `& pause recording` | Session bleibt offen, Timer steht |
| Start anchor watch | `& save recording` | Session wird geschlossen und als FIT-Datei gesichert |

*Pausieren* ist der Mittagsstopp: morgen geht derselbe Törn weiter.
*Speichern* ist der Hafen am Abend — die Aktivität liegt in Garmin Connect,
und eine pausierte Session müsste sonst die Nacht überstehen, in der der
Akku leer werden kann.

Der zweite Eintrag erscheint nur, wenn es etwas zu speichern gibt
(`!model.isIdle()`). Die Wache selbst braucht keine Session, sie läuft
danach unabhängig weiter.

**Beides passiert erst beim Bestätigen des Radius**, nicht beim Anklicken im
Menü: Back bricht die Radiuseingabe ab, und dann darf die Aufzeichnung nicht
schon gespeichert sein. Die Reihenfolge in `confirm()` ist dabei
`saveRecording()` **vor** `startAnchorWatch()` — umgekehrt würde letzteres
die noch laufende Aufzeichnung erst pausieren.

Die Rückmeldung ist danach das Stopp-Symbol und nicht der Hinweis *Anchor
watch on*: beide laufen gleich lang, und das Symbol hat in `MainView`
Vorrang. So soll es sein — dass die Aktivität jetzt gespeichert ist, ist
hier die Nachricht, und den Schwojradius zeigt die Ankerseite dahinter
ohnehin.

[AnchorView](source/Views/AnchorView.mc) zeichnet **Norden oben**: Ankerplatz
als gelbes Kreuz in der Mitte, der Schwojkreis bei 80 % des Displayradius,
das Boot als Punkt und der Schwojverlauf als blaue Linie. Der Kreis liegt
bewusst nicht ganz aussen — treibt das Boot heraus, muss es noch zu sehen
sein; der Ring dazwischen ist die Alarmzone. Positionen jenseits von 97 %
werden geklemmt, sonst läge das Boot ausserhalb des Displays.

**Ankerplatz und Radius überleben einen Neustart** der App (Storage), der
Schwojverlauf nicht — der ist Anschauung, keine Aufzeichnung, und hätte den
Speicher über eine Nacht gefüllt. Er ist ein Ringpuffer: alle 10 s ein
Punkt, höchstens 200, also gut eine halbe Stunde.

**Die Wache läuft unabhängig von der Aufzeichnung.** Man ankert oft, nachdem
die Aktivität beendet ist.

Alarm beim **Verlassen** des Kreises, danach alle 20 s erneut, solange das
Boot draussen steht — nicht bei jeder Messung, sonst vibriert die Uhr im
Sekundentakt. `AnchorWatch.onPosition()` liefert dafür `true` nur im Moment
des Übertritts.

**Eskalation:** die erste halbe Minute nur Vibration, danach zusätzlich
`Attention.playTone(TONE_ALARM)`. Ein kurzer Ausreisser durch GPS-Rauschen
soll niemanden aus der Koje holen; wer die Uhr trägt, merkt das Rütteln,
der Ton weckt auch den Rest der Crew.

**Quittieren** stellt den Alarm still, bis das Boot wieder in den Kreis
zurückkehrt und ihn erneut verlässt. Ohne dieses Zurücksetzen bliebe er nach
dem ersten Mal für immer stumm.

Die Start-Taste öffnet auf der Ankerseite das **Ankermenü** (Quittieren nur
bei laufendem Alarm, Schwojkreis ändern, Anker auf, Wache beenden). Solange
die Wache läuft, steht der Schwojkreis zusätzlich direkt unter MOB im
Hauptmenü.

#### Anker auf

Der Eintrag nennt in der zweiten Zeile, was ausser dem Protokolleintrag
noch passiert. Die Wache endet in jedem Fall; eine **pausierte**
Aufzeichnung läuft dazu wieder an, denn wer den Anker aufnimmt, fährt
weiter:

| Zustand | Zweite Zeile |
|---|---|
| Aufzeichnung pausiert | `& stop watch, resume` |
| sonst | `& stop anchor watch` |

Die Zeile ist kurz, weil sie kurz sein muss: in `FONT_XTINY` braucht ein
Zeichen auf der fr955 rund 7 Pixel, und eine Menü-Unterzeile hat keine 200
zu vergeben. *„& stop anchor watch, resume recording"* wären 37 Zeichen und
damit abgeschnitten. `resume` ohne Objekt genügt — im Hauptmenü ist
*Resume* schon das Wort für das Fortsetzen der Aufzeichnung.

**`Anchor up` braucht keine laufende Aufzeichnung mehr.** Sonst wäre der
Weg *„& save recording"* eine Falle: am Morgen gäbe es keine Session, und
der Törn hätte ein *Anchor down* ohne Gegenstück. `addEvent()` lässt den
Typ deshalb wie MOB auch im Leerlauf durch — ohne Session entstehen kein
Lap und keine FIT-Einträge, der Eintrag steht aber im Protokoll.

Was es dafür braucht, ist ein Törn, zu dem der Eintrag gehört: das Menü
zeigt `Anchor up` nur bei `getLogBook().size() > 0`. Wer die Wache ohne je
gestartete Aufzeichnung setzt, hat keinen — dort bleibt es bei *Stop anchor
watch*.

Beim Ändern des Radius bleibt der **Ankerplatz** stehen und der
Schwojverlauf erhalten — `AnchorSetupView` bekommt dafür den Modus
`:radius` statt `:start` oder `:startAndSave`. Ein erneutes Starten würde
beides verwerfen.

Der Modus steht bewusst als Angabe im Konstruktor und wird **nicht** aus
`isActive()` abgeleitet: läuft noch eine alte Wache von gestern und man
ankert neu, müsste der Platz wechseln — eine Ableitung würde dann
stillschweigend den alten behalten.

### Akku

Die Ankerwache laeuft ueber Nacht, und sie taugt nur so lange wie der Akku.
Drei Dinge daraus:

**Ladestand auf der Ankerseite**, oben am Rand, mit Symbol. Die Zahl allein
waere mehrdeutig — unten stehen Abstand und Schwojradius in Metern, eine
zweite Zahl liesse sich ebenso gut als Laenge lesen. Der Fuellstand im
Symbol sagt dasselbe noch einmal ohne Zahl. Hinter der Anzeige liegt ein
Rechteck in der Hintergrundfarbe: der Schwojkreis reicht bis auf 26 Pixel
an den oberen Rand und liefe sonst als graue Linie durch die Schrift.

**Einmalige Warnung bei 10 %** (`SailLogModel.checkBattery`), mit Vibration
und Ton. Einmalig, nicht wiederholt: am leeren Akku laesst sich nachts vor
Anker nichts mehr aendern, und ein Wecker im Minutentakt kostet nur den
Schlaf, den es bis zum Hellwerden noch gibt. Der Ankeralarm wiederholt sich
aus dem umgekehrten Grund — dort kann und muss man sofort etwas tun.
Zurueckgesetzt wird erst ueber 15 %, sonst ginge die Warnung bei einem Wert,
der um die Schwelle pendelt, immer wieder los. Geprueft wird einmal pro
Minute, nicht pro Sekunde: `getSystemStats()` legt jedes Mal ein Objekt an.

**Die GPS-Empfangsart wechselt mit der Ankerwache**
(`SailLogModel.applyGpsSetting`). Das sind zwei verschiedene Aufgaben:

| Zustand | Empfangsart | warum |
|---|---|---|
| unterwegs | `CONFIGURATION_SAT_IQ` | Es zählt der Verlauf. Ob eine Wende zwei Meter weiter links steht, sieht hinterher niemand — und der Törn dauert Stunden. |
| Ankerwache | `CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1_L5` | Es zählt der einzelne Messpunkt. Bei 20 bis 30 Metern Schwojkreis entscheiden ein paar Meter Streuung darüber, ob der Alarm um drei Uhr nachts zu Recht losgeht. |

SatIQ ist Garmins Sparbetriebsart: bei freiem Himmel ein System und ein
Band, hochgeschaltet nur bei schlechtem Empfang. Auf See ist der Himmel
frei. Mehrband (L1+L5) rechnet über das zweite Frequenzband den Fehler
heraus, den die Ionosphäre in die Laufzeit bringt — der grösste
Einzelposten in der Streuung.

Gewechselt wird an drei Stellen: beim Start der App (die Ankerwache
**überlebt einen Neustart**, dann muss das GPS sofort genau anfangen), beim
Starten und beim Stoppen der Wache.

Ohne Angabe gälte die Geräteeinstellung. Auf der fr955 nachgefragt, was das
Gerät beherrscht:

| Konfiguration | unterstützt |
|---|---|
| `CONFIGURATION_GPS` | ja |
| `CONFIGURATION_GPS_GLONASS` / `_GALILEO` / `_BEIDOU` | nein |
| `CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1` | ja |
| `CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1_L5` | ja |
| `CONFIGURATION_SAT_IQ` | ja |

Beide Helfer prüfen mit `hasConfigurationSupport()` und fallen sonst auf die
Geräteeinstellung zurück — lieber die Vorgabe als gar kein GPS.

**Die Ankerseite zeichnet nur alle 5 Sekunden** (`ANCHOR_REDRAW_S`). Sie ist
die einzige Seite, die stundenlang unbeaufsichtigt steht, und die teuerste:
der Schwojverlauf wächst auf 720 Punkte, und jedes Bild zeichnet sie alle
neu. Auf der fr955 gemessen:

| Verlaufspunkte | Zeichendauer |
|---|---|
| 40 | 6 ms |
| 320 | 18 ms |
| 720 (eine volle Nacht) | ~25 ms |

Im Sekundentakt wären das 25 ms Rechenzeit je Sekunde, eine ganze Nacht
lang, damit sich ein Punkt um Zentimeter verschiebt.

**Der Alarm ist davon nicht betroffen.** Er hängt an `onPosition` und läuft
weiter bei jeder Messung — gedrosselt wird ausschliesslich das Zeichnen.
Sobald das Boot aus dem Kreis ist, fällt die Drosselung weg: dann schaut
jemand hin. Meldungen und Seitenwechsel rufen `WatchUi.requestUpdate()`
weiterhin direkt auf und erscheinen sofort.

**Sonne und Luftdruck werden auf der Ankerseite nicht nachgerechnet.** Dort
kommt beides nicht vor, und das Nachrechnen liest den Druckverlauf aus
`SensorHistory` — über eine Nacht stündlich für eine Anzeige, die niemand
sieht.

**Der Pulssensor wird von der App nicht angefordert.** Es gibt in `source/`
keinerlei `Sensor`-Nutzung ausser `SensorHistory` fuer den Luftdruck. Dass
die Uhr waehrend einer Aktivitaet trotzdem den Puls aufzeichnet, entscheidet
die Uhr selbst — abschalten laesst sich das nur in den Geraeteeinstellungen,
nicht aus Connect IQ heraus.

### Positionsansicht

[PositionView](source/Views/PositionView.mc) zeigt eine gemerkte Position
gross, dazu Peilung, Richtungspfeil und Entfernung — alles sekündlich
nachgerechnet. Sie öffnet sich automatisch bei **Mann über Bord** und
**Anker ab** (`EventTypes.needsPositionView`) und ist aus dem Protokoll über
die Start-Taste jederzeit wieder erreichbar.

Der Pfeil zeigt die Peilung **relativ zum eigenen Kurs** — oben heisst
„geradeaus weiter". Fehlt der Kurs über Grund (Boot steht), wäre das sinnlos;
dann ist der Kreis nordorientiert und ein `N` sagt das auch.

Entfernung unter einer Kabellänge (185 m) in Metern, darüber in Seemeilen.
Bei der Ankerwache sind Meter die einzig brauchbare Einheit.

**Unter 5 m Abstand wird keine Peilung angezeigt**, sondern `---°`. Aus zwei
fast gleichen Koordinaten ist die Peilung reines Rauschen — und das ist
direkt nach dem Auslösen von MOB der Normalfall, weil die gemerkte Position
dann die eigene ist. Lieber nichts zeigen als eine Richtung, der jemand folgt.

Die Koordinatenschrift wird zur Laufzeit gewählt: `coordinateFont()` misst
und nimmt die grösste, in der beide Zeilen noch ganz aufs Display passen
(MEDIUM → SMALL → TINY → XTINY). Der **Zeilenabstand kommt aus
`getFontHeight()`**, nicht aus einem Anteil der Displayhöhe — welche
Schrift es wird, steht erst zur Laufzeit fest, und mit festen Anteilen
überlappten die beiden Zeilen um 11 Pixel, sobald MEDIUM gewählt wurde.

#### Peilung und Entfernung stehen nebeneinander

Nicht untereinander, und das ist kein Geschmacksurteil. Auf der fr955 ist
`FONT_NUMBER_MILD` **47 Pixel hoch**, die Entfernung 29 — unter dem Kreis
bleiben aber nur 86 Pixel bis zum Displayrand. Untereinander lief die
Peilung in die Entfernung, die Entfernung in den Hinweis darunter, und der
Hinweis zwei Pixel über den unteren Rand hinaus. Dazu kam, dass die
Entfernung in Seemeilen 96 Pixel braucht und dort unten nur noch 84 zur
Verfügung standen.

Ausgerichtet sind die beiden an der **gemeinsamen Unterkante**, sonst hinge
die kleinere Schrift oben in der Luft.

Die Schrift der Peilung wählt `pickBearingFont()` nach Platz, gemessen am
breitestmöglichen Inhalt (`888°` und `88.88 nm`) — nicht am aktuellen. Sonst
bekäme `---°` eine andere Schrift als `088°`, und mit der Schrift änderte
sich die Zeilenhöhe, während man draufschaut. Dieselbe Falle steckt hinter
`bigValueFont()` in der Hauptanzeige.

Das Ergebnis unterscheidet sich je Gerät, weil die Geräteschriften stärker
wachsen als das Display (47 → 91 Pixel Höhe bei 1.75-facher Displaygrösse):

| | Schrift | Zeile | braucht | hat |
|---|---|---|---|---|
| fr955 | `NUMBER_MILD` | 170…217 | 182 px | 193 px |
| fr970 | `MEDIUM` | 296…357 | 289 px | 372 px |

#### Die Markierung der Start-Taste ist ein Bogen

`drawButtonHint()` zeichnet einen Bogen **entlang des Displayrandes** (12°
bis 30° ab drei Uhr gegen den Uhrzeigersinn), keinen geraden Balken. Auf
einem runden Display müsste ein senkrechtes Rechteck weit nach innen
rutschen, um nicht über die Kante zu laufen, und sässe dann sichtbar neben
der Taste statt an ihr.

Der Hinweistext darunter (`AnchorSetHint`) wird **nur gezeichnet, wenn er
hinpasst** — geprüft gegen `Scale.chordWidth()`. Er hiess einmal
„Start = anchor watch", war damit 148 Pixel breit und stand auf einer Höhe,
wo das Display noch gut 100 Pixel misst. Jetzt heisst er „Anchor watch";
welche Taste gemeint ist, sagt der Bogen.

Längengrade immer **dreistellig** (`008°33.210' E`), Breitengrade
zweistellig — so steht es auf Seekarten und in jedem Funkspruch.

Koordinaten werden bei **jedem** Eintrag gespeichert, nicht nur bei diesen
beiden — `needsPositionView` steuert nur, wann sie von sich aus in den
Vordergrund treten.

### FIT-Developer-Fields

[FitFields](source/Model/FitFields.mc), drei Ebenen, weil bei
`MESG_TYPE_RECORD` kein `DATA_TYPE_STRING` erlaubt ist:

| Feld | Message | Inhalt |
|---|---|---|
| `sail_event` | Record | Ereigniscode als Spitze, sonst 0 |
| `wpt_no`, `wpt_sog`, `wpt_cog` | Lap | Nummer, Fahrt, Kurs je Wegpunkt |
| `sail_log` | Session | kompakte Zusammenfassung, max. 200 Byte |

Zwei Fallen, die dort stecken:

- Im Record-Feld steht **`typ + 1`**, nicht der Typ. `EventTypes.WAYPOINT`
  ist 0, und 0 heisst in diesem Feld „gerade nichts" — ohne den Versatz
  wären Wegpunkte im Graphen unsichtbar.
- Die Lap-Felder müssen **vor** `session.addLap()` gesetzt werden. Die
  Lap-Message wird in dem Moment geschrieben; alles danach landet erst im
  nächsten Lap.

Die Feld-IDs stehen so in der FIT-Datei und dürfen sich nicht mehr ändern.
Schlägt das Anlegen fehl (kein Platz für FIT-Felder), läuft die Aufzeichnung
ohne sie weiter — der Track ist wichtiger als die Zusatzfelder.

### Protokoll

Ein Eintrag ist ein flaches Array aus sechs Zahlen, kein Dictionary — das
spart auf der Uhr deutlich Speicher, weil keine Schlüssel mitgeschleppt
werden:

```
[typ, zeitstempel, lat_e5, lon_e5, sog_x10, cog, leg_meter]
```

Koordinaten ×100000 als Integer (~1 m Auflösung), Geschwindigkeit ×10
(0.1 kn), `cog = -1` heisst unbekannt, `leg_meter` ist die Länge des Legs
in ganzen Metern. Die Typnummern in
`EventTypes` landen unverändert im Speicher und ab Etappe 4 in der
FIT-Datei — sie dürfen nachträglich **nicht** geändert werden.

**`sog` und `cog` sind die Durchschnittswerte des Legs**, nicht die
Momentanwerte beim Tastendruck. Ein Leg ist die Strecke zwischen zwei
Protokolleinträgen. Grund: man drückt die Lap-Taste meist erst mitten im
Manöver, der Momentanwert wäre dann der Kurs *während* der Wende.

Die **Leg-Länge** kommt aus `Activity.Info.elapsedDistance` als Differenz
zum Stand beim letzten Eintrag, nicht aus eigener Rechnung — die Uhr misst
sie ohnehin und berücksichtigt dabei mehr als den Abstand zweier Positionen.

Wird das Feldformat erweitert, muss `LogBook.load()` alte Einträge auffüllen
(`ENTRY_FIELDS`). Sonst stürzt die App beim Start ab, sobald sie ein
gespeichertes Protokoll aus einer älteren Version liest.

Der Durchschnittskurs wird in [LegStats](source/Model/LegStats.mc) als
**Vektormittel** über Sinus und Kosinus gerechnet, nicht arithmetisch.
Das arithmetische Mittel aus 350° und 10° wäre 180° — die Gegenrichtung.
Heben sich die Vektoren weitgehend auf (Resultierende < 0.1), gilt der Kurs
als unbestimmt und es wird `null` geliefert statt einer Zufallszahl.

Grenze: **300 Einträge**. Ist sie erreicht, fällt der älteste weg.

Beim **Start einer neuen Aufzeichnung** wandert das bisherige Protokoll ins
Archiv ([TripArchive](source/Model/TripArchive.mc)), statt gelöscht zu
werden. Wegpunktnummern beginnen damit pro Törn bei 1 und passen zu den Laps
der Aktivität, der Törn von gestern bleibt trotzdem nachlesbar unter
Menü → *Previous trips*. Aufbewahrt werden die letzten 8 Törns.

**Jeder Törn liegt unter einem eigenen Speicherschlüssel** (`trip_<epoch>`),
der Index hält nur Schlüssel, Startzeit und Anzahl. So muss zum Blättern in
der Liste nie mehr als ein Törn gleichzeitig in den Arbeitsspeicher — davon
hat die Uhr nur 786 KB.

Der Aufbau eines Eintrags und der Zugriff auf seine Felder stehen im Modul
[LogEntry](source/Model/LogEntry.mc), nicht auf `LogBook`. Archivierte Törns
liegen als blosses Array vor, ohne `LogBook`-Instanz — als Modul sind die
Zugriffe für beide Fälle dieselben.

### Geplant für Etappe 4

Für die FIT-Developer-Fields gilt eine Einschränkung aus der SDK-Doku:
bei `MESG_TYPE_RECORD` ist `DATA_TYPE_STRING` **nicht** erlaubt. Deshalb:

- Record-Feld `sail_event` (UINT8) — Event-Code im Moment des Events, danach
  wieder 0. Ergibt in Garmin Connect einen Graphen mit Spitzen.
- Lap-Felder `wpt_no`, `wpt_sog`, `wpt_cog` — pro Wegpunkt.
- Session-Feld `sail_log` (STRING, auf ~200 Byte gedeckelt) — Kurzfassung.

Das vollständige lesbare Protokoll lebt in `Application.Storage`; die
FIT-Felder sind die Ergänzung für den Export, kein Ersatz.

## Drei Zielgeräte

Das Manifest führt `fr955` (Hauptgerät), `fenix843mm` und `fr970`. Gebaut
wird je Gerät einzeln, die Dateien liegen getrennt:

```bash
for d in fr955 fenix843mm fr970; do
  "$SDK/bin/monkeyc" -o bin/SailLog-$d.prg -f monkey.jungle \
      -y /Users/raphael/Documents/developer_key -d $d -r -O 2 -w
done
```

Geladen wird mit dem passenden Paar:
`monkeydo bin/SailLog-fenix843mm.prg fenix843mm`.

### Das Launcher-Icon liegt je Gerät getrennt

Jedes Gerät verlangt eine andere Grösse: fr955 40×40, fenix843mm 60×60,
fr970 65×65. Darum gibt es `resources-<Gerät>/drawables/` — Ordner dieser
Form nimmt der Compiler von sich aus zum Ressourcenpfad des Geräts dazu, in
`monkey.jungle` steht dafür nichts.

Die Zeichnung ist in allen drei SVG-Dateien dieselbe und steht in
`viewBox`-Einheiten; unterschiedlich sind nur `width` und `height` im
`svg`-Kopf. Beides weglassen hilft nicht — der Compiler liest die Grösse
dann aus der `viewBox` und warnt genauso.

Ein Bild für alle drei wäre einfacher, aber der Compiler skaliert es dann
und sagt das auch:

```
WARNING: fenix843mm: The launcher icon (40x40) isn't compatible with the
specified launcher icon size of the device 'fenix843mm' (60x60).
```

Von 40 auf 60 Pixel hochskaliert sieht es auf den AMOLED-Uhren weich aus,
und die Geräteliste ist das Erste, was man von der App sieht.

### Ein weiteres Gerät dazunehmen

1. `<iq:product id="…"/>` ins `manifest.xml`. Die Kennungen stehen unter
   `~/Library/Application Support/Garmin/ConnectIQ/Devices/`.
2. `compiler.json` des Geräts durchsehen: `resolution`, `displayType`,
   `launcherIcon`, `connectIQVersion`. In `simulator.json` stehen
   `keys`, `display.isTouch` und `sensorHistory` — stimmt dort etwas nicht
   (eckiges Display, kein Barometer, andere Tasten), reicht das Eintragen
   nicht.
3. `resources-<Gerät>/drawables/` anlegen, mit einer Kopie von
   `launcher.xml` und dem Icon in der Grösse aus `launcherIcon`.
4. Bauen mit `-w`. Der Build muss warnungsfrei bleiben.
5. Im Simulator nachsehen, und zwar die Seiten mit gemessenen Massen:
   Hauptanzeige, Positionsansicht, Ankerseite, QR-Code.
6. Und dann **auf der Uhr**. Der Simulator kennt den Watchdog nicht so,
   wie das Gerät ihn kennt: der QR-Encoder und die Ankerseite sind beide
   erst auf der fr955 an ihre Grenze gestossen, nicht hier.

### Skalierung

Die Anzeige ist auf **260 px Höhe** entworfen (fr955). Zwei Mechanismen
halten sie auf anderen Grössen zusammen:

- **Positionen** stehen als Anteil von `dc.getHeight()` bzw. `getWidth()`
  und skalieren von selbst.
- **Feste Masse** — Strichstärken, Symbolgrössen, kleine Abstände — laufen
  durch [`Scale.px(dc, wert)`](source/Util/Scale.mc). Im Quelltext steht
  weiterhin die Zahl für 260 px, das Gerät bekommt den umgerechneten Wert.
  Auf 454 px wird aus 2 px also 3, aus 7 px 12.

`Scale.px` gibt nie weniger als 1 zurück: eine Linie der Stärke 0 wäre
unsichtbar.

**Neue feste Pixelwerte gehören durch `Scale.px`.** Ohne das fallen sie auf
grossen Displays als zu dünn oder zu klein auf, und zwar erst dort — auf der
fr955 sieht alles richtig aus.

Nicht skaliert sind **Schriftgrössen**: die kommen aus den Gerätefonts und
sind auf jedem Gerät anders gross. Die Messung, dass `NUMBER_MEDIUM` für
SOG/COG das Maximum ist, gilt deshalb nur für die fr955 — auf der fr970
wählt `bigValueFont` automatisch eine grössere.

Die Version steht in `resources/strings/strings.xml` als `AppVersion` und
wird unter Menü → *Info* angezeigt. Manifest Version 3 hat kein
Versionsfeld; beim Sideload vergibt sie sonst niemand.

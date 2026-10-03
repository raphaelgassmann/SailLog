import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Attention;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

//! Haelt den kompletten Zustand der App: die Aufzeichnungs-Session, die
//! letzten GPS-Daten und die kurze Rueckmeldung, die eingeblendet wird.
//!
//! Views und Delegates lesen hier, entscheiden aber nichts selbst. So gibt es
//! nur eine Stelle, an der sich der Zustand aendern kann.
class SailLogModel {

    // Zustaende der Aufzeichnung
    enum RecState {
        STATE_IDLE = 0,      // keine Session vorhanden
        STATE_RECORDING = 1, // Session laeuft
        STATE_PAUSED = 2     // Session existiert, Timer steht
    }

    // Seiten der Hauptansicht, umschaltbar mit der Down-Taste
    enum Page {
        PAGE_DATA = 0,  // Live-Daten
        PAGE_LOG = 1,   // die letzten Protokolleintraege
        PAGE_ANCHOR = 2 // Ankerwache, nur waehrend sie laeuft
    }

    // Wie lange eine eingeblendete Meldung stehen bleibt (Millisekunden)
    const MESSAGE_DURATION_MS = 2500;

    // Unter dieser Geschwindigkeit ist das GPS-Heading Rauschen und wird
    // nicht angezeigt. 0.5 kn in m/s.
    const COG_MIN_SPEED_MS = 0.26;

    private var _state as RecState = STATE_IDLE;
    private var _session as ActivityRecording.Session or Null = null;
    private var _page as Page = PAGE_DATA;

    // Letzte bekannte GPS-Daten
    private var _lat as Double or Null = null;
    private var _lon as Double or Null = null;
    private var _sogMs as Float or Null = null;      // Meter pro Sekunde
    private var _cog as Number or Null = null;       // Grad, 0..359
    private var _gpsQuality as Position.Quality = Position.QUALITY_NOT_AVAILABLE;

    // Kurze Rueckmeldung, z.B. "Gespeichert", mit optionaler zweiter Zeile
    private var _message as String or Null = null;
    private var _messageSub as String or Null = null;
    private var _messageUntil as Number = 0;

    // Grosses Symbol statt Text, z.B. beim Starten und Stoppen
    private var _icon as Symbol or Null = null;
    private var _iconUntil as Number = 0;

    // Sekundentakt fuer die Anzeige
    private var _timer as Timer.Timer or Null = null;

    // Das Protokoll mit allen Wegpunkten und Events
    private var _logBook as LogBook;

    // Durchschnittswerte des laufenden Legs
    private var _legStats as LegStats;

    // Bis wann die Schnellauswahl nach einem Lap offensteht (System.getTimer())
    private var _quickSelectUntil as Number = 0;

    // Gesamtdistanz der Aktivitaet beim letzten Protokolleintrag. Die
    // Differenz dazu ergibt die Laenge des aktuellen Legs.
    private var _distanceAtLastEntry as Float = 0.0;

    // Eigene Felder in der FIT-Datei. Existieren nur waehrend einer Session.
    private var _fitFields as FitFields or Null = null;

    // Sonne und Luftdruck
    private var _environment as Environment;

    // Die Rohposition, wie Position.Info sie liefert. Wird fuer die
    // Sonnenzeiten gebraucht, die eine Location statt zweier Gradzahlen
    // erwarten.
    private var _location as Position.Location or Null = null;

    // Protokolle abgeschlossener Toerns
    private var _archive as TripArchive;

    // Versand des Protokolls aufs Handy. Erst bei Bedarf angelegt, damit
    // die App ohne Versand keinen Speicher dafuer belegt.
    private var _sender as LogSender or Null = null;

    function initialize() {
        _logBook = new LogBook();
        _legStats = new LegStats();
        _environment = new Environment();
        _archive = new TripArchive();
    }

    function getArchive() as TripArchive {
        return _archive;
    }

    // ---------------------------------------------------------------
    // Ankerwache
    // ---------------------------------------------------------------

    private var _anchor as AnchorWatch = new AnchorWatch();

    //! Wann zuletzt Alarm geschlagen wurde, damit er sich wiederholt,
    //! solange das Boot draussen ist, aber nicht im Sekundentakt.
    private var _lastAnchorAlarmS as Number = 0;

    //! Abstand zwischen zwei Alarmstoessen in Sekunden.
    //!
    //! Kurz genug, dass Ton und Vibration als Dauerzustand ankommen --
    //! Connect IQ kann keinen echten Dauerton, playTone spielt immer nur
    //! einen kurzen Systemton. Zusammen mit der Vibration ergibt der
    //! enge Takt den gewuenschten Eindruck.
    const ANCHOR_ALARM_REPEAT_S = 3;

    //! Ladestand, ab dem einmalig gewarnt wird.
    const LOW_BATTERY_PERCENT = 10;

    //! Erst oberhalb dieses Werts gilt die Warnung als erledigt und kann
    //! erneut kommen. Ohne den Abstand zur Schwelle ginge sie bei einem
    //! Wert, der um zehn Prozent pendelt, immer wieder los.
    const LOW_BATTERY_CLEAR_PERCENT = 15;

    //! Wie oft der Ladestand geprueft wird. Jede Sekunde waere Verschwendung
    //! -- getSystemStats() legt jedes Mal ein Objekt an, und ein Akku faellt
    //! nicht im Sekundentakt.
    const BATTERY_CHECK_S = 60;

    private var _lowBatteryWarned as Boolean = false;
    private var _lastBatteryCheckS as Number = 0;

    //! Abstand zwischen zwei Bildern auf der Ankerseite, solange alles
    //! ruhig ist.
    //!
    //! Die Ankerseite ist die einzige, die stundenlang unbeaufsichtigt
    //! steht, und die teuerste: der Schwojverlauf waechst auf 720 Punkte,
    //! und jedes Bild zeichnet sie alle neu. Auf der fr955 gemessen --
    //! 40 Punkte 6 ms, 320 Punkte 18 ms, 720 Punkte rund 25 ms. Im
    //! Sekundentakt waeren das 25 Millisekunden Rechenzeit je Sekunde,
    //! eine ganze Nacht lang, damit sich ein Punkt um Zentimeter
    //! verschiebt.
    //!
    //! **Der Alarm ist davon nicht betroffen.** Er haengt an onPosition
    //! und laeuft weiter bei jeder Messung; gedrosselt wird nur das
    //! Zeichnen. Und sobald das Boot draussen ist, faellt die Drosselung
    //! weg -- dann schaut jemand hin.
    const ANCHOR_REDRAW_S = 5;

    private var _lastAnchorDrawS as Number = 0;

    function getAnchorWatch() as AnchorWatch {
        return _anchor;
    }

    // ---------------------------------------------------------------
    // Rueckkehr zur Hauptansicht
    // ---------------------------------------------------------------

    //! Gesetzt, wenn alle Ansichten oberhalb der Hauptansicht schliessen
    //! sollen.
    //!
    //! Eine feste Zahl von popView-Aufrufen reicht dafuer nicht: die
    //! Ankerwache laesst sich aus der Schnellauswahl (zwei Ebenen), aus
    //! dem Protokoll (drei) oder aus einem archivierten Toern (vier)
    //! starten. Stattdessen setzt der Ausloeser diese Fahne, und jede
    //! Ansicht schliesst sich selbst, sobald sie wieder sichtbar wird.
    //! Die Hauptansicht loescht sie am Ende.
    private var _returnToMain as Boolean = false;

    function requestReturnToMain() as Void {
        _returnToMain = true;
    }

    function shouldReturnToMain() as Boolean {
        return _returnToMain;
    }

    function clearReturnToMain() as Void {
        _returnToMain = false;
    }

    function startAnchorWatch(lat as Double, lon as Double, radiusM as Number) as Void {
        _anchor.start(lat, lon, radiusM);
        _lastAnchorAlarmS = 0;

        // Wer ankert, faehrt nicht mehr. Die Aufzeichnung laeuft sonst
        // ueber Nacht weiter und traegt das Schwojen als Strecke ein --
        // pausiert bleibt sie erhalten und kann morgen weitergehen.
        if (isRecording()) {
            pauseRecording();
        }

        // Ab jetzt zaehlt der einzelne Messpunkt, nicht der Verlauf.
        applyGpsSetting();

        vibrate(50, 200);
        showMessageDetail(
            WatchUi.loadResource(Rez.Strings.AnchorWatchOn) as String,
            radiusM.format("%d") + " m");

        // Die Ankeransicht ist ab jetzt das, was man sehen will.
        _page = PAGE_ANCHOR;
        WatchUi.requestUpdate();
    }

    function stopAnchorWatch() as Void {
        _anchor.stop();

        // Gegenstueck zum Start: dort wurde die Aufzeichnung pausiert, hier
        // laeuft sie wieder an. Wer den Anker aufnimmt, faehrt weiter.
        if (isPaused()) {
            resumeRecording();
        }

        // Zurueck auf die sparsame Betriebsart -- unterwegs braucht es
        // die Mehrbandgenauigkeit nicht.
        applyGpsSetting();

        showMessage(WatchUi.loadResource(Rez.Strings.AnchorWatchOff) as String);
        _page = PAGE_DATA;
        WatchUi.requestUpdate();
    }

    //! Ab dieser Zeit ausserhalb des Kreises kommt zum Ruetteln der Ton
    //! dazu. Die ersten Sekunden bleiben still, damit ein einzelner
    //! GPS-Ausreisser nicht gleich das ganze Schiff weckt -- lang genug
    //! zum Abfangen, kurz genug, dass echtes Vertreiben nicht unbemerkt
    //! bleibt.
    const ANCHOR_TONE_AFTER_S = 5;

    //! Alarm schlagen, solange das Boot ausserhalb des Kreises steht.
    private function checkAnchorAlarm(justLeft as Boolean, nowSeconds as Number) as Void {
        if (!_anchor.isOutside() || _anchor.isAcknowledged()) {
            return;
        }

        if (!justLeft && nowSeconds - _lastAnchorAlarmS < ANCHOR_ALARM_REPEAT_S) {
            return;
        }
        _lastAnchorAlarmS = nowSeconds;

        // Volle Staerke, laenger als die Dauer zwischen zwei Stoessen --
        // damit ruettelt die Uhr praktisch durchgehend.
        vibrate(100, 2500);

        // Nach wenigen Sekunden draussen kommt der Ton dazu. Die
        // Eskalation ist Absicht: Ruetteln weckt den, der die Uhr traegt,
        // der Ton auch den Rest der Crew.
        if (_anchor.getOutsideSeconds(nowSeconds) >= ANCHOR_TONE_AFTER_S) {
            playAlarmTone();
        }

        showMessageDetail(
            WatchUi.loadResource(Rez.Strings.AnchorAlarm) as String,
            _anchor.getDistance().format("%.0f") + " m");

        // Nur im Moment des Uebertritts nach vorn holen, nicht bei jedem
        // Alarmstoss: sonst liesse sich waehrend des Alarms keine andere
        // Seite mehr ansehen, die Anzeige spraenge alle drei Sekunden
        // zurueck.
        if (justLeft) {
            _page = PAGE_ANCHOR;
        }
    }

    //! Alarmton, sofern das Geraet Toene kann und sie nicht abgeschaltet
    //! sind. Ohne die Pruefung wirft der Aufruf auf stummen Geraeten.
    private function playAlarmTone() as Void {
        if (Attention has :playTone) {
            Attention.playTone(Attention.TONE_ALARM);
        }
    }

    //! Laufenden Ankeralarm bestaetigen.
    function acknowledgeAnchorAlarm() as Void {
        _anchor.acknowledge();
        showMessage(WatchUi.loadResource(Rez.Strings.AnchorAcknowledged) as String);
    }

    //! Schwojkreis aendern, ohne den Ankerplatz zu verlegen.
    function setAnchorRadius(radiusM as Number) as Void {
        _anchor.setRadius(radiusM);
        showMessageDetail(
            WatchUi.loadResource(Rez.Strings.AnchorRadius) as String,
            radiusM.format("%d") + " m");
    }

    //! Das Protokoll des laufenden Toerns aufs Handy schicken.
    function sendLog() as Void {
        sendEntries(_logBook.getEntries());
    }

    //! Beliebige Eintraege schicken -- so laesst sich auch ein Toern aus
    //! dem Archiv nachreichen, nicht nur der laufende.
    function sendEntries(entries as Array<Array<Number>>) as Void {
        var sender = _sender;
        if (sender == null) {
            sender = new LogSender(self);
            _sender = sender;
        }
        sender.send(entries);
    }

    function getEnvironment() as Environment {
        return _environment;
    }

    function getLogBook() as LogBook {
        return _logBook;
    }

    function getLegStats() as LegStats {
        return _legStats;
    }

    // ---------------------------------------------------------------
    // Lebenszyklus
    // ---------------------------------------------------------------

    //! Beim Start der App: GPS einschalten und die Anzeige takten.
    function onAppStart() as Void {
        // Die Ankerwache ueberlebt einen Neustart der App -- laeuft sie
        // noch, muss das GPS gleich in der genauen Betriebsart anfangen.
        applyGpsSetting();

        _timer = new Timer.Timer();
        (_timer as Timer.Timer).start(method(:onTick), 1000, true);
    }

    //! GPS einschalten oder die Empfangsart wechseln.
    //!
    //! LOCATION_CONTINUOUS liefert fortlaufend Positionen, solange die App
    //! im Vordergrund ist. Genau das brauchen wir zum Segeln.
    //!
    //! **Die Empfangsart haengt daran, ob die Ankerwache laeuft.** Das sind
    //! zwei verschiedene Aufgaben:
    //!
    //!   Unterwegs zaehlt der Verlauf. Ob eine Wende zwei Meter weiter
    //!   links steht, sieht hinterher niemand, und der Toern dauert
    //!   Stunden. Hier laeuft **SatIQ**, Garmins Sparbetriebsart: bei
    //!   freiem Himmel ein System und ein Band, hochgeschaltet nur bei
    //!   schlechtem Empfang. Auf See ist der Himmel frei.
    //!
    //!   Vor Anker zaehlt der einzelne Messpunkt. Der Schwojkreis ist oft
    //!   nur 20 bis 30 Meter gross -- da entscheiden ein paar Meter
    //!   Streuung darueber, ob der Alarm um drei Uhr nachts zu Recht
    //!   losgeht. Hier laeuft **Mehrband (L1+L5)**, das Genaueste, was das
    //!   Geraet kann.
    //!
    //! Der Strom, den das kostet, ist die Sache wert: ein Fehlalarm holt
    //! die ganze Crew aus der Koje, ein verschlafener Ankerdrift kostet
    //! mehr als eine Akkuladung.
    //!
    //! Ohne Angabe gaelte die Geraeteeinstellung. Kann das Geraet die
    //! gewuenschte Art nicht, bleibt es bei der Vorgabe -- lieber die als
    //! gar kein GPS.
    function applyGpsSetting() as Void {
        var configuration = _anchor.isActive()
            ? preciseConfiguration()
            : savingConfiguration();

        if (configuration == null) {
            Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, method(:onPosition));
            return;
        }

        Position.enableLocationEvents({
            :acquisitionType => Position.LOCATION_CONTINUOUS,
            :configuration => configuration
        }, method(:onPosition));
    }

    //! Die genaueste Empfangsart, die das Geraet beherrscht.
    private function preciseConfiguration() as Position.Configuration or Null {
        if (!(Position has :hasConfigurationSupport)) {
            return null;
        }

        // Mehrband zuerst: das zweite Frequenzband rechnet den Fehler
        // heraus, den die Ionosphaere in die Laufzeit bringt, und das ist
        // der groesste Einzelposten in der Streuung.
        if ((Position has :CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1_L5)
                && Position.hasConfigurationSupport(
                    Position.CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1_L5)) {
            return Position.CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1_L5;
        }

        if ((Position has :CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1)
                && Position.hasConfigurationSupport(
                    Position.CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1)) {
            return Position.CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1;
        }

        return null;
    }

    //! Die sparsame Empfangsart fuer unterwegs.
    private function savingConfiguration() as Position.Configuration or Null {
        if ((Position has :hasConfigurationSupport)
                && (Position has :CONFIGURATION_SAT_IQ)
                && Position.hasConfigurationSupport(Position.CONFIGURATION_SAT_IQ)) {
            return Position.CONFIGURATION_SAT_IQ;
        }

        return null;
    }

    //! Beim Beenden der App: eine laufende Aufzeichnung nicht verlieren.
    function onAppStop() as Void {
        var timer = _timer;
        if (timer != null) {
            timer.stop();
            _timer = null;
        }

        // Lieber speichern als wegwerfen: wer die App im Notfall abwuergt,
        // will die Aktivitaet trotzdem in Garmin Connect sehen.
        var session = _session;
        if (session != null && session.isRecording()) {
            session.stop();

            var fit = _fitFields;
            if (fit != null) {
                fit.writeSummary(_logBook.buildSummary());
            }
            session.save();
        }
        _fitFields = null;
        _session = null;

        Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosition));
    }

    //! Sekuendlicher Tick: Anzeige neu zeichnen und das Ereignisfeld der
    //! FIT-Datei zuruecksetzen, damit im Graphen Spitzen entstehen.
    function onTick() as Void {
        var fit = _fitFields;
        if (fit != null) {
            fit.onTick();
        }

        var nowSeconds = Time.now().value();

        // Sonne und Druck haben eigene Intervalle, der Aufruf hier ist
        // billig -- sie entscheiden selbst, ob sie wirklich nachrechnen.
        //
        // Auf der Ankerseite bleiben sie ganz aus: dort kommen weder
        // Sonnenzeit noch Luftdruck vor. Das Nachrechnen liest den
        // Druckverlauf aus SensorHistory, und das ueber eine Nacht
        // stuendlich fuer eine Anzeige, die niemand sieht.
        if (_page != PAGE_ANCHOR) {
            _environment.updateSun(_location, nowSeconds);
            _environment.updatePressure(nowSeconds);
        }

        checkBattery(nowSeconds);

        requestDisplayUpdate(nowSeconds);
    }

    //! Ein neues Bild anfordern -- auf der Ankerseite nur alle paar
    //! Sekunden.
    //!
    //! Meldungen und Seitenwechsel rufen WatchUi.requestUpdate() weiterhin
    //! direkt auf: die sollen sofort zu sehen sein.
    private function requestDisplayUpdate(nowSeconds as Number) as Void {
        if (_page == PAGE_ANCHOR && !_anchor.isOutside()) {
            if (nowSeconds - _lastAnchorDrawS < ANCHOR_REDRAW_S) {
                return;
            }
            _lastAnchorDrawS = nowSeconds;
        }

        WatchUi.requestUpdate();
    }

    //! Einmalige Warnung, wenn der Akku unter die Schwelle faellt.
    //!
    //! **Einmalig, nicht wiederholt.** Am leeren Akku laesst sich nachts
    //! vor Anker nichts mehr aendern; ein Wecker im Minutentakt kostet nur
    //! den Schlaf, den es bis zum Hellwerden noch gibt. Der Ankeralarm
    //! wiederholt sich aus dem umgekehrten Grund: dort kann und muss man
    //! sofort etwas tun.
    //!
    //! Die Warnung haengt bewusst nicht an der laufenden Aufzeichnung. Die
    //! Ankerwache laeuft oft, wenn die Aktivitaet laengst gespeichert ist
    //! -- und genau dann zaehlt der Ladestand am meisten.
    private function checkBattery(nowSeconds as Number) as Void {
        if (nowSeconds - _lastBatteryCheckS < BATTERY_CHECK_S) {
            return;
        }
        _lastBatteryCheckS = nowSeconds;

        var percent = System.getSystemStats().battery;

        if (percent > LOW_BATTERY_CLEAR_PERCENT) {
            _lowBatteryWarned = false;
            return;
        }

        if (_lowBatteryWarned || percent > LOW_BATTERY_PERCENT) {
            return;
        }

        _lowBatteryWarned = true;
        vibrate(75, 600);
        playAlarmTone();
        showMessageDetail(WatchUi.loadResource(Rez.Strings.LowBattery) as String,
            percent.format("%d") + " %");
    }

    // ---------------------------------------------------------------
    // GPS
    // ---------------------------------------------------------------

    //! Callback von Position.enableLocationEvents.
    function onPosition(info as Position.Info) as Void {
        _gpsQuality = info.accuracy;

        var loc = info.position;
        if (loc != null) {
            _location = loc;
            var degrees = loc.toDegrees();
            _lat = degrees[0];
            _lon = degrees[1];
        }

        _sogMs = info.speed;

        // COG kommt bewusst aus dem GPS-Heading (Kurs ueber Grund) und nicht
        // aus dem Kompass: beim Segeln unterscheiden sich die beiden durch
        // Strom und Abdrift. Steht das Boot fast still, ist der Wert Rauschen.
        var heading = info.heading;
        var speed = info.speed;
        if (heading != null && speed != null && speed >= COG_MIN_SPEED_MS) {
            // heading kommt in Radiant, 0 = Norden, im Uhrzeigersinn.
            var deg = (heading * 180.0 / Math.PI).toNumber();
            // Negative Werte und Ueberlauf auf 0..359 bringen.
            deg = ((deg % 360) + 360) % 360;
            _cog = deg;
        } else {
            _cog = null;
        }

        // Nur waehrend laufender Aufzeichnung mitteln. In der Pause liegt das
        // Boot meist vor Anker oder an der Boje, das wuerde den Schnitt des
        // Legs verfaelschen.
        if (_state == STATE_RECORDING) {
            _legStats.addSample(_sogMs, _cog);
        }

        var nowSeconds = Time.now().value();

        // Die Ankerwache laeuft unabhaengig von der Aufzeichnung: man
        // ankert oft, nachdem man die Aktivitaet beendet hat.
        //
        // Das hier laeuft bei **jeder** Messung, auch wenn das Bild
        // gedrosselt ist: der Alarm darf keine Sekunde spaeter kommen,
        // nur weil gerade nicht gezeichnet wird.
        if (_anchor.isActive() && _lat != null && _lon != null) {
            var justLeft = _anchor.onPosition(_lat as Double, _lon as Double, nowSeconds);
            checkAnchorAlarm(justLeft, nowSeconds);
        }

        requestDisplayUpdate(nowSeconds);
    }

    //! true, sobald die Position brauchbar ist.
    function hasGpsFix() as Boolean {
        return _gpsQuality >= Position.QUALITY_USABLE;
    }

    function getLatitude() as Double or Null { return _lat; }
    function getLongitude() as Double or Null { return _lon; }
    function getSpeedMs() as Float or Null { return _sogMs; }
    function getCog() as Number or Null { return _cog; }

    // ---------------------------------------------------------------
    // Aufzeichnung
    // ---------------------------------------------------------------

    function getState() as RecState { return _state; }
    function isIdle() as Boolean { return _state == STATE_IDLE; }
    function isRecording() as Boolean { return _state == STATE_RECORDING; }
    function isPaused() as Boolean { return _state == STATE_PAUSED; }

    //! Neue Segelaktivitaet anlegen und starten.
    function startRecording() as Boolean {
        if (_session != null) {
            return false;
        }

        // SPORT_SAILING sorgt dafuer, dass die Aktivitaet in Garmin Connect
        // als Segeln mit Track erscheint. SUB_SPORT_GENERIC = kein Regattamodus.
        var session = ActivityRecording.createSession({
            :name => WatchUi.loadResource(Rez.Strings.ActivityName) as String,
            :sport => Activity.SPORT_SAILING,
            :subSport => Activity.SUB_SPORT_GENERIC
        });

        // Die eigenen FIT-Felder muessen an der Session haengen, bevor
        // aufgezeichnet wird.
        _fitFields = new FitFields(session);

        if (!session.start()) {
            showMessage(WatchUi.loadResource(Rez.Strings.MsgStartFailed) as String);
            _fitFields = null;
            return false;
        }

        // Neuer Toern, neues Protokoll: die Wegpunktnummern sollen bei 1
        // beginnen und zu den Laps der frisch angelegten Aktivitaet passen.
        // Die vorherige Aufzeichnung liegt bereits als FIT-Datei vor.
        // Der bisherige Toern wandert ins Archiv statt geloescht zu werden:
        // die Wegpunktnummern beginnen wieder bei 1, aber das Protokoll von
        // gestern bleibt ueber das Menue nachlesbar.
        _logBook.startNewTrip(_archive);
        _legStats.reset();
        _distanceAtLastEntry = 0.0;

        _session = session;
        _state = STATE_RECORDING;
        vibrate(50, 200);
        showIcon(:play);
        return true;
    }

    //! Timer anhalten, Session bleibt offen.
    function pauseRecording() as Void {
        var session = _session;
        if (session == null || _state != STATE_RECORDING) {
            return;
        }
        session.stop();
        _state = STATE_PAUSED;
        vibrate(50, 150);
        showMessage(WatchUi.loadResource(Rez.Strings.MsgPaused) as String);
    }

    //! Pausierte Session weiterlaufen lassen.
    function resumeRecording() as Void {
        var session = _session;
        if (session == null || _state != STATE_PAUSED) {
            return;
        }
        session.start();
        _state = STATE_RECORDING;
        vibrate(50, 150);
        showMessage(WatchUi.loadResource(Rez.Strings.MsgResumed) as String);
    }

    //! Aufzeichnung beenden und als FIT-Datei sichern.
    function saveRecording() as Void {
        var session = _session;
        if (session == null) {
            return;
        }
        session.stop();

        // Zusammenfassung muss vor save() stehen, danach nimmt die Session
        // nichts mehr an.
        var fit = _fitFields;
        if (fit != null) {
            fit.writeSummary(_logBook.buildSummary());
        }

        session.save();
        _fitFields = null;
        _session = null;
        _state = STATE_IDLE;
        vibrate(75, 400);
        showIcon(:stop);
    }

    //! Aufzeichnung wegwerfen, es entsteht keine Aktivitaet.
    function discardRecording() as Void {
        var session = _session;
        if (session == null) {
            return;
        }
        session.stop();
        session.discard();
        _fitFields = null;
        _session = null;
        _state = STATE_IDLE;
        showMessage(WatchUi.loadResource(Rez.Strings.MsgDiscarded) as String);
    }

    // ---------------------------------------------------------------
    // Protokolleintraege
    // ---------------------------------------------------------------

    //! Wegpunkt setzen: Lap in der Aktivitaet und Eintrag im Protokoll.
    //!
    //! Wird von der Lap-Taste gerufen. Ohne laufende Aufzeichnung passiert
    //! nichts ausser einem Hinweis, damit klar ist, warum nichts geschah.
    function addWaypoint() as Void {
        if (isIdle()) {
            showMessage(WatchUi.loadResource(Rez.Strings.MsgNoRecording) as String);
            return;
        }

        // Bewusst kein session.addLap(): die Aktivitaet soll nicht bei
        // jedem Wegpunkt eine Runde bekommen. Der Wegpunkt steht im
        // Protokoll und als Spitze im FIT-Ereignisfeld, das genuegt.
        var number = addEntry(EventTypes.WAYPOINT);

        // Kurzer Doppelimpuls: an Deck spuerbar, ohne den Blick zu verlangen.
        vibrate(75, 250);

        // Neben der Nummer die Bilanz des gerade beendeten Schlags: Kurs,
        // Laenge und Durchschnittsfahrt. Genau das will man in dem Moment
        // wissen, in dem man die Taste drueckt.
        var text = WatchUi.loadResource(Rez.Strings.MsgWaypoint) as String
            + " " + number.format("%d");

        var entry = _logBook.getLast();
        var summary = null;
        if (entry != null) {
            summary = Formatter.degrees(LogEntry.cogOf(entry)) + "°  "
                + Formatter.nauticalMilesFine(LogEntry.legMetersOf(entry)) + "nm  "
                + Formatter.knotsValue(LogEntry.knotsOf(entry)) + "kn";
        }
        showMessageDetail(text, summary);

        if (_logBook.hasDroppedOldest()) {
            showMessage(WatchUi.loadResource(Rez.Strings.MsgLogFull) as String);
        }

        // Ab jetzt drei Sekunden Zeit, mit der Down-Taste ein Manoever
        // nachzureichen.
        armQuickSelect();
    }

    //! Segelmanoever als neuen Eintrag protokollieren. Wird vom vollen
    //! Ereignismenue gerufen (Start-Taste waehrend der Aufzeichnung).
    function addEvent(type as Number) as Void {
        // Zwei Typen gehen auch ohne laufende Aufzeichnung. Ohne Session
        // entstehen dabei kein Lap und keine FIT-Eintraege, aber der
        // Eintrag steht im Protokoll und die Position stimmt.
        //
        // "Mann ueber Bord": im Notfall darf die Uhr nicht erst nach dem
        // Aufnahmestatus fragen.
        //
        // "Anker auf": die Ankerwache laeuft unabhaengig von der
        // Aufzeichnung, und sie darf mit gespeicherter Aktivitaet gesetzt
        // werden. Am Morgen ist dann keine Session mehr offen -- der
        // Eintrag gehoert aber trotzdem zum Toern und schliesst das
        // "Anchor down" ab, das im Protokoll steht.
        if (isIdle() && type != EventTypes.MOB && type != EventTypes.ANCHOR_UP) {
            showMessage(WatchUi.loadResource(Rez.Strings.MsgNoRecording) as String);
            return;
        }

        addEntry(type);

        // MOB bekommt ein laengeres, deutlich spuerbares Muster.
        if (type == EventTypes.MOB) {
            vibrate(100, 1500);
        } else {
            vibrate(50, 200);
        }

        showMessage(EventTypes.label(type));
    }

    //! Windbeobachtung ins Protokoll: Richtung rechtweisend, Staerke in
    //! Beaufort.
    //!
    //! Anders als ein Manoever erzeugt das keinen Lap und beendet den
    //! laufenden Schlag nicht -- ein Blick auf den Wind aendert den Kurs
    //! nicht. Auch ohne laufende Aufzeichnung erlaubt, damit sich die Lage
    //! schon vor dem Ablegen festhalten laesst.
    function addWind(direction as Number, force as Number) as Void {
        _logBook.addObservation(EventTypes.WIND, _lat, _lon, direction, force, 0);
        vibrate(50, 200);
        showMessageDetail(EventTypes.label(EventTypes.WIND),
            Formatter.degrees(direction) + "°   " + force.format("%d") + " "
                + (WatchUi.loadResource(Rez.Strings.WindBft) as String));
    }

    //! Wetterbeobachtung ins Protokoll.
    function addWeather(code as Number) as Void {
        _logBook.addObservation(EventTypes.WEATHER, _lat, _lon, 0, 0, code);
        vibrate(50, 200);
        showMessageDetail(EventTypes.label(EventTypes.WEATHER),
            EventTypes.weatherLabel(code));
    }

    //! Den gerade gesetzten Wegpunkt zu einem Manoever umetikettieren.
    //! Das ist der Abschluss der Schnellauswahl.
    function retypeLastEntry(type as Number) as Void {
        if (_logBook.retypeLast(type)) {
            vibrate(50, 200);
            showMessage(EventTypes.label(type));

            // Auch in der FIT-Datei vermerken. Die Spitze liegt dann am
            // Zeitpunkt der Auswahl, nicht am Lap -- in der Aufzeichnung
            // also bis zu eine Minute spaeter.
            var fit = _fitFields;
            if (fit != null) {
                fit.markEvent(type);
            }

            // Der Eintrag hat jetzt seinen Namen, damit ist das
            // Bearbeitungsfenster erledigt und der Hinweis unten verschwindet.
            // Down schaltet ab sofort wieder die Seite um.
            cancelQuickSelect();
        }
    }

    //! Gemeinsamer Weg fuer alle Protokolleintraege.
    //!
    //! Gespeichert werden Kurs und Geschwindigkeit des gerade beendeten
    //! Legs, nicht die Momentanwerte: beim Segeln drueckt man die Taste
    //! meist erst mitten im Manoever. Liegen noch keine Leg-Werte vor
    //! (etwa direkt nach dem Start), dienen die Momentanwerte als Rueckfall.
    private function addEntry(type as Number) as Number {
        var legSpeed = _legStats.getAverageSpeedMs();
        var legCog = _legStats.getAverageCog();

        if (legSpeed == null) {
            legSpeed = _sogMs;
        }
        if (legCog == null) {
            legCog = _cog;
        }

        // Die Leg-Laenge kommt aus der Gesamtdistanz der Aktivitaet, nicht
        // aus eigener Rechnung: die Uhr misst sie ohnehin und beruecksichtigt
        // dabei mehr als nur den Abstand zwischen zwei Positionen.
        var legMeters = 0;
        var total = getDistance();
        if (total != null) {
            var delta = total - _distanceAtLastEntry;
            if (delta > 0) {
                legMeters = delta.toNumber();
            }
            _distanceAtLastEntry = total;
        }

        var number = _logBook.add(type, _lat, _lon, legSpeed, legCog, legMeters);

        // Spitze im Ereignis-Graphen der FIT-Datei setzen.
        var fit = _fitFields;
        if (fit != null) {
            fit.markEvent(type);
        }

        // Mit diesem Eintrag beginnt das naechste Leg.
        _legStats.reset();
        return number;
    }

    // ---------------------------------------------------------------
    // Schnellauswahl nach dem Lap
    // ---------------------------------------------------------------

    //! Wie lange sich der zuletzt gesetzte Wegpunkt noch nachtraeglich mit
    //! einem Manoever versehen laesst. Eine Minute reicht, um erst das Boot
    //! zu fahren und die Eingabe danach in Ruhe zu machen.
    const QUICK_SELECT_MS = 60000;

    function armQuickSelect() as Void {
        _quickSelectUntil = System.getTimer() + QUICK_SELECT_MS;
    }

    //! true, solange ein Down-Druck die Ereignisauswahl oeffnen wuerde.
    function isQuickSelectArmed() as Boolean {
        return System.getTimer() < _quickSelectUntil;
    }

    function cancelQuickSelect() as Void {
        _quickSelectUntil = 0;
    }

    // ---------------------------------------------------------------
    // Das Auswahlmenue selbst
    //
    // Es liegt bewusst nicht in einer eigenen View, sondern als Zustand
    // hier: so kann die Hauptansicht es als Overlay in die untere
    // Displayhaelfte zeichnen und SOG und COG bleiben darueber sichtbar.
    // Eine gepushte View wuerde den Hintergrund verdecken.
    // ---------------------------------------------------------------

    private var _quickMenuOpen as Boolean = false;
    private var _quickMenuIndex as Number = 0;

    function isQuickMenuOpen() as Boolean {
        return _quickMenuOpen;
    }

    function openQuickMenu() as Void {
        _quickMenuOpen = true;
        _quickMenuIndex = 0;
        WatchUi.requestUpdate();
    }

    function closeQuickMenu() as Void {
        _quickMenuOpen = false;
        WatchUi.requestUpdate();
    }

    function getQuickMenuIndex() as Number {
        return _quickMenuIndex;
    }

    //! Naechster Eintrag. Am Ende geht es vorne weiter, damit man sich
    //! nicht festblaettern kann.
    function quickMenuNext() as Void {
        var count = EventTypes.quickList().size();
        _quickMenuIndex = (_quickMenuIndex + 1) % count;
        armQuickSelect();
        WatchUi.requestUpdate();
    }

    function quickMenuPrevious() as Void {
        var count = EventTypes.quickList().size();
        _quickMenuIndex = (_quickMenuIndex - 1 + count) % count;
        armQuickSelect();
        WatchUi.requestUpdate();
    }

    //! Den markierten Eintrag uebernehmen.
    //! Gibt den gewaehlten Typ zurueck, damit die Bedienung entscheiden
    //! kann, ob noch eine Ansicht dazugehoert.
    function confirmQuickMenu() as Number {
        var types = EventTypes.quickList();
        var type = types[_quickMenuIndex];

        retypeLastEntry(type);
        _quickMenuOpen = false;
        return type;
    }

    //! Laufzeit der Aktivitaet in Millisekunden.
    //! Ohne laufende Aufzeichnung ist das Feld null, der Formatter faengt das ab.
    function getTimerTime() as Number or Null {
        return Activity.getActivityInfo().timerTime;
    }

    //! Zurueckgelegte Strecke in Metern.
    function getDistance() as Float or Null {
        return Activity.getActivityInfo().elapsedDistance;
    }

    // ---------------------------------------------------------------
    // Werte des laufenden Legs
    //
    // Das vorherige Leg muss nicht extra gespeichert werden: seine Werte
    // stehen im juengsten Protokolleintrag, denn jeder Eintrag schliesst
    // ein Leg ab.
    // ---------------------------------------------------------------

    //! Durchschnittsfahrt des laufenden Legs in Knoten, oder null.
    function getLegKnots() as Float or Null {
        var ms = _legStats.getAverageSpeedMs();
        return (ms == null) ? null : ms * Formatter.MS_TO_KNOTS;
    }

    //! Durchschnittskurs des laufenden Legs in Grad, oder null.
    function getLegCog() as Number or Null {
        return _legStats.getAverageCog();
    }

    //! Bisher im laufenden Leg zurueckgelegte Strecke in Metern.
    function getLegMeters() as Number {
        var total = getDistance();
        if (total == null) {
            return 0;
        }
        var delta = total - _distanceAtLastEntry;
        return (delta > 0) ? delta.toNumber() : 0;
    }

    // ---------------------------------------------------------------
    // Seiten
    // ---------------------------------------------------------------

    function getPage() as Page { return _page; }

    //! Wie viele Eintraege ein Druck auf Down weiterblaettert.
    const LOG_SCROLL_STEP = 3;

    // Erster sichtbarer Eintrag auf der Protokollseite, vom juengsten
    // gezaehlt.
    private var _logScroll as Number = 0;

    function getLogScroll() as Number { return _logScroll; }

    function showLogPage() as Void {
        _page = PAGE_LOG;
        _logScroll = 0;
        WatchUi.requestUpdate();
    }

    function showDataPage() as Void {
        _page = PAGE_DATA;
        _logScroll = 0;
        WatchUi.requestUpdate();
    }

    function showAnchorPage() as Void {
        _page = PAGE_ANCHOR;
        WatchUi.requestUpdate();
    }

    //! Im Protokoll weiterblaettern.
    //!
    //! Gibt false zurueck, wenn das Ende erreicht ist -- dann schaltet die
    //! Bedienung zurueck auf die Datenseite, statt am Listenende
    //! haengenzubleiben. Ein Druck auf Down fuehrt so im Kreis: Daten,
    //! Protokoll durchblaettern, wieder Daten.
    function scrollLog() as Boolean {
        _logScroll += LOG_SCROLL_STEP;

        if (_logScroll >= _logBook.size()) {
            _logScroll = 0;
            return false;
        }

        WatchUi.requestUpdate();
        return true;
    }

    //! Im Protokoll zurueckblaettern. false, wenn schon oben.
    function scrollLogBack() as Boolean {
        if (_logScroll <= 0) {
            return false;
        }

        _logScroll -= LOG_SCROLL_STEP;
        if (_logScroll < 0) {
            _logScroll = 0;
        }

        WatchUi.requestUpdate();
        return true;
    }

    // ---------------------------------------------------------------
    // Rueckmeldungen
    // ---------------------------------------------------------------

    //! Text fuer einige Sekunden einblenden.
    function showMessage(text as String) as Void {
        showMessageDetail(text, null);
    }

    //! Wie showMessage, aber mit einer zweiten Zeile fuer Details -- etwa
    //! die Werte des gerade beendeten Schlags.
    //! (Monkey C kennt keine Standardwerte fuer Parameter, daher zwei
    //! Funktionen statt einer.)
    function showMessageDetail(text as String, subText as String or Null) as Void {
        _message = text;
        _messageSub = subText;
        _messageUntil = System.getTimer() + MESSAGE_DURATION_MS;
        WatchUi.requestUpdate();
    }

    //! Die aktuelle Meldung, oder null wenn sie abgelaufen ist.
    function getMessage() as String or Null {
        if (_message != null && System.getTimer() > _messageUntil) {
            _message = null;
            _messageSub = null;
        }
        return _message;
    }

    //! Die zweite Zeile der Meldung, oder null.
    function getMessageSub() as String or Null {
        getMessage();  // laesst abgelaufene Meldungen verfallen
        return _messageSub;
    }

    //! Ein grosses Symbol kurz einblenden, statt einer Textmeldung.
    //! Beim Starten und Stoppen sagt ein Zeichen mehr als ein Wort und ist
    //! auch mit Gischt auf dem Glas noch zu erkennen.
    function showIcon(icon as Symbol) as Void {
        _icon = icon;
        _iconUntil = System.getTimer() + MESSAGE_DURATION_MS;
        WatchUi.requestUpdate();
    }

    //! Das aktuelle Symbol (:play oder :stop), oder null.
    function getIcon() as Symbol or Null {
        if (_icon != null && System.getTimer() > _iconUntil) {
            _icon = null;
        }
        return _icon;
    }

    //! Vibration, falls das Geraet sie unterstuetzt.
    function vibrate(intensity as Number, durationMs as Number) as Void {
        if (Attention has :vibrate) {
            Attention.vibrate([new Attention.VibeProfile(intensity, durationMs)] as Array<Attention.VibeProfile>);
        }
    }
}

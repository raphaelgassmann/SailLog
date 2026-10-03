import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Baut das Hauptmenue passend zum aktuellen Zustand auf.
//!
//! Es werden nur Eintraege gezeigt, die gerade sinnvoll sind: ohne laufende
//! Aufzeichnung gibt es nichts zu pausieren, mit laufender Aufzeichnung
//! nichts zu starten. Das haelt die Liste auf der kleinen Uhr kurz.
function buildMainMenu(model as SailLogModel) as WatchUi.Menu2 {
    var menu = new WatchUi.Menu2({
        :title => WatchUi.loadResource(Rez.Strings.MenuTitle) as String
    });

    // Mann ueber Bord steht ganz oben und ist in jedem Zustand da -- auch
    // ohne laufende Aufzeichnung. Das Hauptmenue erreicht man mit langem
    // Druck auf Up aus jeder Ansicht, damit ist es der schnellste Weg, den
    // es ohne eigene Taste gibt.
    menu.addItem(new WatchUi.MenuItem(
        EventTypes.label(EventTypes.MOB), null, :mob, null));

    // Direkt unter MOB, solange die Wache laeuft: wer vor Anker liegt,
    // greift eher zu diesen beiden als zu Aufnahme oder Protokoll.
    if (model.getAnchorWatch().isActive()) {
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuAnchorRadius) as String,
            model.getAnchorWatch().getRadius().format("%d") + " m",
            :anchorRadius, null));
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuAnchorStop) as String,
            resumeHint(model), :anchorStop, null));
    }

    if (model.isIdle()) {
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuStart) as String,
            WatchUi.loadResource(Rez.Strings.SubIdle) as String,
            :start, null));
    } else {
        if (model.isRecording()) {
            menu.addItem(new WatchUi.MenuItem(
                WatchUi.loadResource(Rez.Strings.MenuPause) as String,
                WatchUi.loadResource(Rez.Strings.SubRecording) as String,
                :pause, null));
        } else {
            menu.addItem(new WatchUi.MenuItem(
                WatchUi.loadResource(Rez.Strings.MenuResume) as String,
                WatchUi.loadResource(Rez.Strings.SubPaused) as String,
                :resume, null));
        }

        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuSave) as String, null, :save, null));
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuDiscard) as String, null, :discard, null));
    }

    // Beobachtungen: halten den Zustand fest, keine Wegpunkte. Deshalb
    // stehen sie im Hauptmenue und nicht im Ereignismenue.
    // Mit "Log" davor, damit klar ist, dass hier etwas ins Protokoll
    // geschrieben wird -- "Wind" allein liesse auch eine Anzeige erwarten.
    // Eigene Texte, weil EvtWind und EvtWeather zugleich die Namen der
    // Protokolleintraege sind und dort ohne Verb stehen sollen.
    menu.addItem(new WatchUi.MenuItem(
        WatchUi.loadResource(Rez.Strings.MenuLogWind) as String, null, :wind, null));
    menu.addItem(new WatchUi.MenuItem(
        WatchUi.loadResource(Rez.Strings.MenuLogWeather) as String, null, :weather, null));

    menu.addItem(new WatchUi.MenuItem(
        WatchUi.loadResource(Rez.Strings.MenuLog) as String, null, :log, null));
    // Adresse vor dem Senden: wer das erste Mal verschickt, muss das
    // Thema kennen, bevor er es abonnieren kann.
    menu.addItem(new WatchUi.MenuItem(
        WatchUi.loadResource(Rez.Strings.MenuLogAddress) as String, null, :address, null));
    menu.addItem(new WatchUi.MenuItem(
        WatchUi.loadResource(Rez.Strings.MenuSendLog) as String, null, :send, null));

    // Frueherer Toerns nur anbieten, wenn es welche gibt -- ein Eintrag,
    // der nur "nichts vorhanden" sagt, ist auf der kleinen Uhr verschenkt.
    if (model.getArchive().size() > 0) {
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuTrips) as String, null, :trips, null));
    }

    menu.addItem(new WatchUi.MenuItem(
        WatchUi.loadResource(Rez.Strings.MenuInfo) as String, null, :info, null));

    // Beenden steht nur ohne laufende Aufzeichnung zur Verfuegung. Wer
    // aufzeichnet, soll bewusst speichern oder verwerfen.
    if (model.isIdle()) {
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuExit) as String, null, :exit, null));
    }

    return menu;
}

//! Reagiert auf die Auswahl im Hauptmenue.
class MainMenuDelegate extends WatchUi.Menu2InputDelegate {

    private var _model as SailLogModel;

    function initialize(model as SailLogModel) {
        Menu2InputDelegate.initialize();
        _model = model;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();

        if (id == :mob) {
            _model.addEvent(EventTypes.MOB);
            var mobView = new PositionView(_model, EventTypes.MOB,
                _model.getLatitude(), _model.getLongitude());
            WatchUi.switchToView(mobView, new PositionDelegate(mobView),
                WatchUi.SLIDE_UP);

        } else if (id == :start) {
            _model.startRecording();
            WatchUi.popView(WatchUi.SLIDE_DOWN);

        } else if (id == :pause) {
            _model.pauseRecording();
            WatchUi.popView(WatchUi.SLIDE_DOWN);

        } else if (id == :resume) {
            _model.resumeRecording();
            WatchUi.popView(WatchUi.SLIDE_DOWN);

        } else if (id == :save) {
            _model.saveRecording();
            WatchUi.popView(WatchUi.SLIDE_DOWN);

        } else if (id == :discard) {
            // Verwerfen ist nicht rueckgaengig zu machen, deshalb nachfragen.
            // Die Abfrage legt sich ueber das Menue; bestaetigt der Nutzer,
            // schliesst der Delegate beide Ansichten.
            WatchUi.pushView(
                new WatchUi.Confirmation(WatchUi.loadResource(Rez.Strings.ConfirmDiscard) as String),
                new DiscardConfirmationDelegate(_model),
                WatchUi.SLIDE_UP);

        } else if (id == :wind) {
            var windView = new WindEntryView(_model);
            WatchUi.switchToView(windView, new WindEntryDelegate(windView),
                WatchUi.SLIDE_LEFT);

        } else if (id == :weather) {
            WatchUi.switchToView(buildWeatherMenu(), new WeatherMenuDelegate(_model),
                WatchUi.SLIDE_LEFT);

        } else if (id == :anchorRadius) {
            var watch = _model.getAnchorWatch();
            var radiusView = new AnchorSetupView(_model, watch.getLatitude(),
                watch.getLongitude(), :radius);
            WatchUi.switchToView(radiusView, new AnchorSetupDelegate(radiusView),
                WatchUi.SLIDE_LEFT);

        } else if (id == :anchorStop) {
            _model.stopAnchorWatch();
            WatchUi.popView(WatchUi.SLIDE_DOWN);

        } else if (id == :send) {
            // Menue schliessen, damit die Rueckmeldung auf der Hauptansicht
            // sichtbar wird -- die Antwort kommt erst nach ein paar Sekunden.
            _model.sendLog();
            WatchUi.popView(WatchUi.SLIDE_DOWN);

        } else if (id == :address) {
            WatchUi.switchToView(new LogAddressView(), new LogAddressDelegate(),
                WatchUi.SLIDE_LEFT);

        } else if (id == :log) {
            // switchToView setzt die Protokollansicht an die Stelle des
            // Menues. popView + pushView waere hier falsch: die beiden
            // kommen sich in die Quere und die Ansicht bleibt aus.
            var view = new LogBookView(_model, _model.getLogBook().getEntries(),
                WatchUi.loadResource(Rez.Strings.LogTitle) as String);
            WatchUi.switchToView(view, new LogBookDelegate(view), WatchUi.SLIDE_LEFT);

        } else if (id == :trips) {
            var tripView = new TripListView(_model);
            WatchUi.switchToView(tripView, new TripListDelegate(tripView),
                WatchUi.SLIDE_LEFT);

        } else if (id == :info) {
            WatchUi.switchToView(new InfoView(), new InfoDelegate(),
                WatchUi.SLIDE_LEFT);

        } else if (id == :exit) {
            System.exit();
        }
    }
}

//! Sicherheitsabfrage vor dem Verwerfen der Aufzeichnung.
class DiscardConfirmationDelegate extends WatchUi.ConfirmationDelegate {

    private var _model as SailLogModel;

    function initialize(model as SailLogModel) {
        ConfirmationDelegate.initialize();
        _model = model;
    }

    function onResponse(response as WatchUi.Confirm) as Boolean {
        if (response == WatchUi.CONFIRM_YES) {
            _model.discardRecording();
            // Die Abfrage schliesst sich selbst, das Menue darunter muss
            // ebenfalls weg, damit wieder die Hauptansicht sichtbar wird.
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        }
        return true;
    }
}

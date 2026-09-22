import Toybox.Lang;
import Toybox.WatchUi;

//! Die Wetterlagen zur Auswahl.
//!
//! Ein vollstaendiges Ereignismenue gab es hier einmal, geoeffnet mit der
//! Start-Taste. Es ist entfallen: alle Manoever laufen jetzt ueber die
//! Lap-Taste und die Schnellauswahl danach, und die Start-Taste gehoert
//! dem Hauptmenue. Was blieb, ist das Wetter -- eine Beobachtung, kein
//! Manoever, und deshalb im Hauptmenue zu Hause.
function buildWeatherMenu() as WatchUi.Menu2 {
    var menu = new WatchUi.Menu2({
        :title => WatchUi.loadResource(Rez.Strings.EvtWeather) as String
    });

    var codes = EventTypes.weatherList();
    for (var i = 0; i < codes.size(); i++) {
        menu.addItem(new WatchUi.MenuItem(
            EventTypes.weatherLabel(codes[i]), null, codes[i], null));
    }

    return menu;
}

//! Nimmt die gewaehlte Wetterlage ins Protokoll auf.
class WeatherMenuDelegate extends WatchUi.Menu2InputDelegate {

    private var _model as SailLogModel;

    function initialize(model as SailLogModel) {
        Menu2InputDelegate.initialize();
        _model = model;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        _model.addWeather(item.getId() as Number);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

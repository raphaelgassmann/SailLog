import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

//! Einstiegspunkt der App.
//!
//! Die App haelt das Model als einzige Instanz und reicht es an View und
//! Delegate weiter. So teilen sich alle Ansichten denselben Zustand, ohne
//! ihn ueber globale Variablen zu suchen.
class SailLogApp extends Application.AppBase {

    private var _model as SailLogModel;

    function initialize() {
        AppBase.initialize();
        _model = new SailLogModel();
    }

    //! GPS und Anzeigetakt starten, sobald die App laeuft.
    function onStart(state as Dictionary?) as Void {
        _model.onAppStart();
    }

    //! Beim Beenden eine offene Aufzeichnung sichern und das GPS abschalten.
    function onStop(state as Dictionary?) as Void {
        _model.onAppStop();
    }

    function getModel() as SailLogModel {
        return _model;
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [ new MainView(_model), new MainDelegate(_model) ];
    }
}

function getApp() as SailLogApp {
    return Application.getApp() as SailLogApp;
}

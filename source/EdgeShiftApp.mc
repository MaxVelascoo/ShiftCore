import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class EdgeShiftApp extends Application.AppBase {

    private var mScanner as ShiftBleScanner?;

    function initialize() {
        AppBase.initialize();
        mScanner = new ShiftBleScanner();
    }

    // onStart() is called on application start up
    function onStart(state as Dictionary?) as Void {
        (mScanner as ShiftBleScanner).start();
    }

    // onStop() is called when your application is exiting
    function onStop(state as Dictionary?) as Void {
        if (mScanner != null) {
            (mScanner as ShiftBleScanner).stop();
            mScanner = null;
        }
    }

    //! Return the initial view of your application here
    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [ new EdgeShiftView(mScanner as ShiftBleScanner) ];
    }

}

function getApp() as EdgeShiftApp {
    return Application.getApp() as EdgeShiftApp;
}

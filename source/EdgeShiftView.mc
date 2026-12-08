import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

class EdgeShiftView extends WatchUi.DataField {

    private const BUILD_VERSION = "0.3.0";
    private var mScanner as ShiftBleScanner;
    private var mFirstUpdateLogged as Boolean;

    function initialize(scanner as ShiftBleScanner) {
        DataField.initialize();
        mScanner = scanner;
        mFirstUpdateLogged = false;
    }

    function onLayout(dc as Dc) as Void {
        var obscurityFlags = DataField.getObscurityFlags();

        if (obscurityFlags == (OBSCURE_TOP | OBSCURE_LEFT)) {
            View.setLayout(Rez.Layouts.TopLeftLayout(dc));
        } else if (obscurityFlags == (OBSCURE_TOP | OBSCURE_RIGHT)) {
            View.setLayout(Rez.Layouts.TopRightLayout(dc));
        } else if (obscurityFlags == (OBSCURE_BOTTOM | OBSCURE_LEFT)) {
            View.setLayout(Rez.Layouts.BottomLeftLayout(dc));
        } else if (obscurityFlags == (OBSCURE_BOTTOM | OBSCURE_RIGHT)) {
            View.setLayout(Rez.Layouts.BottomRightLayout(dc));
        } else {
            View.setLayout(Rez.Layouts.MainLayout(dc));
        }
    }

    function compute(info as Activity.Info) as Void {
    }

    function onUpdate(dc as Dc) as Void {
        var backgroundColor = getBackgroundColor();
        var textColor = Graphics.COLOR_WHITE;
        if (backgroundColor == Graphics.COLOR_WHITE) {
            textColor = Graphics.COLOR_BLACK;
        }

        (View.findDrawableById("Background") as Background).setColor(backgroundColor);

        var rightStatus = "RIGHT V2 WAIT";
        if (mScanner.isRightClickV2Found()) {
            rightStatus = "RIGHT V2 FOUND";
        }

        setLabel("title", "SHIFTCORE v" + BUILD_VERSION, textColor);
        setLabel("status", "SCAN " + mScanner.getScanStatus(), textColor);
        setLabel("count", "DEVICES " + mScanner.getDeviceCount(), textColor);
        setLabel("right", rightStatus, textColor);
        setLabel("left", "CONN " + mScanner.getConnectionState(), textColor);
        setLabel("clickV1", "SVC " + mScanner.getServiceState(), textColor);
        setLabel("characteristics", "CH " + mScanner.getCharacteristicSummary(), textColor);
        setLabel("attempts", "TRY " + mScanner.getConnectionAttempts() + "/3", textColor);
        setLabel("error", "ERR " + mScanner.getLastError(), textColor);
        setLabel("memory", getMemoryLabel(), textColor);

        View.onUpdate(dc);
        if (!mFirstUpdateLogged) {
            mFirstUpdateLogged = true;
            System.println("ShiftCore DataField rendered first update");
        }
    }

    private function setLabel(id as String, value as String, color) as Void {
        var label = View.findDrawableById(id) as Text;
        label.setText(value);
        label.setColor(color);
    }

    private function getMemoryLabel() as String {
        try {
            var stats = System.getSystemStats();
            if (stats != null && stats.freeMemory instanceof Lang.Number) {
                return "FREE " + (stats.freeMemory / 1024) + "K";
            }
        } catch (e) {
            System.println("ShiftCore system memory stats unavailable");
        }
        return "FREE ?";
    }
}

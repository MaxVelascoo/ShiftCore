import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

class EdgeShiftView extends WatchUi.DataField {

    private const BUILD_VERSION = "0.2.1";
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

        var title = View.findDrawableById("title") as Text;
        title.setText("SHIFTCORE v" + BUILD_VERSION);
        title.setColor(textColor);

        var status = View.findDrawableById("status") as Text;
        status.setText("BLE " + mScanner.getScanStatus());
        status.setColor(textColor);

        var count = View.findDrawableById("count") as Text;
        count.setText("DEVICES " + mScanner.getDeviceCount());
        count.setColor(textColor);

        var right = View.findDrawableById("right") as Text;
        var rightStatus = "RIGHT V2 WAIT";
        if (mScanner.isRightClickV2Found()) {
            rightStatus = "RIGHT V2 FOUND";
        }
        right.setText(rightStatus);
        right.setColor(textColor);

        var left = View.findDrawableById("left") as Text;
        var leftStatus = "LEFT V2 WAIT";
        if (mScanner.isLeftClickV2Found()) {
            leftStatus = "LEFT V2 FOUND";
        }
        left.setText(leftStatus);
        left.setColor(textColor);

        var clickV1 = View.findDrawableById("clickV1") as Text;
        if (mScanner.isClickV1Found()) {
            clickV1.setText("CLICK V1 ALSO SEEN");
        } else {
            clickV1.setText("");
        }
        clickV1.setColor(textColor);

        View.onUpdate(dc);
        if (!mFirstUpdateLogged) {
            mFirstUpdateLogged = true;
            System.println("ShiftCore DataField rendered first update");
        }
    }
}

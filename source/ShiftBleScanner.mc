import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.System;

class ShiftBleScanner extends BluetoothLowEnergy.BleDelegate {

    private const ZWIFT_COMPANY_ID = 0x094A;
    private const CLICK_V1_DEVICE_ID = 0x09;
    private const CLICK_V2_RIGHT_DEVICE_ID = 0x0A;
    private const CLICK_V2_LEFT_DEVICE_ID = 0x0B;
    private const MAX_TRACKED_NAMES = 32;
    private const MAX_DIAGNOSTIC_COUNT = 999999;
    private const SUMMARY_INTERVAL = 32;

    private var mDeviceNames as Array<String>;
    private var mDeviceCount as Number;
    private var mScanStatus as String;
    private var mClickV1Found as Boolean;
    private var mRightClickV2Found as Boolean;
    private var mLeftClickV2Found as Boolean;
    private var mAnonymousSeen as Boolean;
    private var mTrackingLimitLogged as Boolean;
    private var mAdvertisementsReceived as Number;
    private var mMissingManufacturerData as Number;
    private var mValidZwiftPayloads as Number;
    private var mProcessingErrors as Number;
    private var mAdvertisementsSinceSummary as Number;

    function initialize() {
        BleDelegate.initialize();
        mDeviceNames = [];
        mDeviceCount = 0;
        mScanStatus = "STARTING";
        mClickV1Found = false;
        mRightClickV2Found = false;
        mLeftClickV2Found = false;
        mAnonymousSeen = false;
        mTrackingLimitLogged = false;
        mAdvertisementsReceived = 0;
        mMissingManufacturerData = 0;
        mValidZwiftPayloads = 0;
        mProcessingErrors = 0;
        mAdvertisementsSinceSummary = 0;
    }

    function start() as Void {
        System.println("ShiftCore BLE scan starting");
        mScanStatus = "SCANNING";
        try {
            BluetoothLowEnergy.setDelegate(self);
            BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_SCANNING);
        } catch (e) {
            mScanStatus = "ERROR";
            System.println("ShiftCore BLE start exception: " + e.getErrorMessage());
        }
    }

    function stop() as Void {
        mScanStatus = "STOPPED";
        try {
            BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_OFF);
            System.println("ShiftCore BLE scan stopped");
        } catch (e) {
            System.println("ShiftCore BLE stop exception: " + e.getErrorMessage());
        }
    }

    function getScanStatus() as String {
        return mScanStatus;
    }

    function getDeviceCount() as Number {
        return mDeviceCount;
    }

    function isClickV1Found() as Boolean {
        return mClickV1Found;
    }

    function isRightClickV2Found() as Boolean {
        return mRightClickV2Found;
    }

    function isLeftClickV2Found() as Boolean {
        return mLeftClickV2Found;
    }

    function getDiagnosticSummary() as String {
        return "ADV " + mAdvertisementsReceived + " MISS " + mMissingManufacturerData +
            " ZWIFT " + mValidZwiftPayloads + " ERR " + mProcessingErrors;
    }

    function onScanResults(scanResults as BluetoothLowEnergy.Iterator) as Void {
        try {
            for (var item = scanResults.next(); item != null; item = scanResults.next()) {
                if (item instanceof BluetoothLowEnergy.ScanResult) {
                    // Handle a recoverable failure per advertisement so one malformed result
                    // does not prevent the rest of the batch from being discovered.
                    mAdvertisementsReceived = incrementDiagnosticCounter(mAdvertisementsReceived);
                    mAdvertisementsSinceSummary += 1;
                    try {
                        processScanResult(item as BluetoothLowEnergy.ScanResult);
                    } catch (e) {
                        recordProcessingError(e);
                    }
                    if (mAdvertisementsSinceSummary >= SUMMARY_INTERVAL) {
                        mAdvertisementsSinceSummary = 0;
                        System.println("ShiftCore BLE diagnostics " + getDiagnosticSummary());
                    }
                }
            }
        } catch (e) {
            recordProcessingError(e);
            System.println("ShiftCore BLE result iterator exception; scan remains active");
        }
    }

    function onScanStateChange(scanState as BluetoothLowEnergy.ScanState, status as BluetoothLowEnergy.Status) as Void {
        if (status != BluetoothLowEnergy.STATUS_SUCCESS) {
            mScanStatus = "ERROR";
        } else if (scanState == BluetoothLowEnergy.SCAN_STATE_SCANNING) {
            mScanStatus = "SCANNING";
        } else {
            mScanStatus = "STOPPED";
        }

        System.println("ShiftCore BLE scan state=" + scanState + " status=" + status);
    }

    private function processScanResult(scanResult as BluetoothLowEnergy.ScanResult) as Void {
        var zwiftData = scanResult.getManufacturerSpecificData(ZWIFT_COMPANY_ID);
        if (zwiftData == null || !(zwiftData instanceof Lang.ByteArray)) {
            mMissingManufacturerData = incrementDiagnosticCounter(mMissingManufacturerData);
        } else {
            var payload = zwiftData as Lang.ByteArray;
            var payloadSize = payload.size();
            if (payloadSize == 0) {
                mMissingManufacturerData = incrementDiagnosticCounter(mMissingManufacturerData);
            } else {
                var zwiftDataOffset = 0;
                // Garmin normally returns only the vendor payload. Also accept raw
                // manufacturer bytes with the little-endian company ID (4A 09).
                if (payloadSize >= 3 && payload[0] == 0x4A && payload[1] == 0x09) {
                    zwiftDataOffset = 2;
                }

                if (payloadSize > zwiftDataOffset) {
                    var deviceId = payload[zwiftDataOffset];
                    if (deviceId == CLICK_V2_RIGHT_DEVICE_ID) {
                        mValidZwiftPayloads = incrementDiagnosticCounter(mValidZwiftPayloads);
                        if (!mRightClickV2Found) {
                            mRightClickV2Found = true;
                            System.println("ShiftCore found Zwift Click V2 RIGHT manufacturer ID=0x0A");
                        }
                    } else if (deviceId == CLICK_V2_LEFT_DEVICE_ID) {
                        mValidZwiftPayloads = incrementDiagnosticCounter(mValidZwiftPayloads);
                        if (!mLeftClickV2Found) {
                            mLeftClickV2Found = true;
                            System.println("ShiftCore found Zwift Click V2 LEFT manufacturer ID=0x0B");
                        }
                    } else if (deviceId == CLICK_V1_DEVICE_ID) {
                        mValidZwiftPayloads = incrementDiagnosticCounter(mValidZwiftPayloads);
                        if (!mClickV1Found) {
                            mClickV1Found = true;
                            System.println("ShiftCore found Zwift Click V1 manufacturer ID=0x09");
                        }
                    }
                }
            }
        }

        // Manufacturer data is optional; generic name/anonymous discovery still
        // runs for every advertisement, including missing and empty vendor data.
        var deviceName = scanResult.getDeviceName();
        if (deviceName == null || !(deviceName instanceof Lang.String)) {
            if (!mAnonymousSeen) {
                mAnonymousSeen = true;
                mDeviceCount += 1;
                System.println("ShiftCore BLE anonymous advertiser RSSI=" + getRssiLabel(scanResult));
            }
            return;
        }

        var name = deviceName as String;
        for (var index = 0; index < mDeviceNames.size(); index += 1) {
            if (mDeviceNames[index].equals(name)) {
                return;
            }
        }

        if (mDeviceNames.size() >= MAX_TRACKED_NAMES) {
            if (!mTrackingLimitLogged) {
                mTrackingLimitLogged = true;
                System.println("ShiftCore BLE name tracking limit reached");
            }
            return;
        }

        mDeviceNames.add(name);
        mDeviceCount += 1;
        System.println("ShiftCore BLE device name=" + name + " RSSI=" + getRssiLabel(scanResult));
    }

    private function getRssiLabel(scanResult as BluetoothLowEnergy.ScanResult) as String {
        var rssi = scanResult.getRssi();
        if (rssi instanceof Lang.Number) {
            return rssi.toString();
        }
        return "?";
    }

    private function incrementDiagnosticCounter(value as Number) as Number {
        if (value < MAX_DIAGNOSTIC_COUNT) {
            return value + 1;
        }
        return MAX_DIAGNOSTIC_COUNT;
    }

    private function recordProcessingError(error) as Void {
        mProcessingErrors = incrementDiagnosticCounter(mProcessingErrors);
        var message = "ShiftCore BLE advertisement processing exception #" + mProcessingErrors;
        if (error instanceof Lang.Exception) {
            var errorMessage = (error as Lang.Exception).getErrorMessage();
            if (errorMessage != null && errorMessage instanceof Lang.String) {
                message += ": " + errorMessage;
            }
        }
        System.println(message);
    }
}

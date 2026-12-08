import Toybox.BluetoothLowEnergy;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;

class ShiftBleScanner extends BluetoothLowEnergy.BleDelegate {

    private const ZWIFT_COMPANY_ID = 0x094A;
    private const CLICK_V1_DEVICE_ID = 0x09;
    private const CLICK_V2_RIGHT_DEVICE_ID = 0x0A;
    private const CLICK_V2_LEFT_DEVICE_ID = 0x0B;
    private const MAX_TRACKED_NAMES = 32;
    private const MAX_DIAGNOSTIC_COUNT = 999999;
    private const SUMMARY_INTERVAL = 32;
    private const MAX_CONNECTION_ATTEMPTS = 3;
    private const CONNECTION_TIMEOUT_MS = 15000;
    private const RETRY_DELAY_MS = 3000;

    private const ZWIFT_SERVICE_UUID = "00000001-19CA-4651-86E5-FA29DCDD09D1";
    private const ZWIFT_ASYNC_UUID = "00000002-19CA-4651-86E5-FA29DCDD09D1";
    private const ZWIFT_SYNC_RX_UUID = "00000003-19CA-4651-86E5-FA29DCDD09D1";
    private const ZWIFT_SYNC_TX_UUID = "00000004-19CA-4651-86E5-FA29DCDD09D1";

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

    private var mProfileState as String;
    private var mConnectionState as String;
    private var mServiceState as String;
    private var mAsyncAvailable as Boolean;
    private var mSyncRxAvailable as Boolean;
    private var mSyncTxAvailable as Boolean;
    private var mConnectionAttempts as Number;
    private var mLastError as String;
    private var mStopped as Boolean;

    private var mServiceUuid as BluetoothLowEnergy.Uuid;
    private var mAsyncUuid as BluetoothLowEnergy.Uuid;
    private var mSyncRxUuid as BluetoothLowEnergy.Uuid;
    private var mSyncTxUuid as BluetoothLowEnergy.Uuid;

    private var mTargetScanResult as BluetoothLowEnergy.ScanResult?;
    private var mDevice as BluetoothLowEnergy.Device?;
    private var mConnectionTimer as Timer.Timer;
    private var mRetryTimer as Timer.Timer;

    function initialize() {
        BleDelegate.initialize();

        mDeviceNames = [];
        mDeviceCount = 0;
        mScanStatus = "OFF";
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

        mProfileState = "WAIT";
        mConnectionState = "PROFILE WAIT";
        mServiceState = "WAIT";
        mAsyncAvailable = false;
        mSyncRxAvailable = false;
        mSyncTxAvailable = false;
        mConnectionAttempts = 0;
        mLastError = "NONE";
        mStopped = false;

        mServiceUuid = BluetoothLowEnergy.stringToUuid(ZWIFT_SERVICE_UUID);
        mAsyncUuid = BluetoothLowEnergy.stringToUuid(ZWIFT_ASYNC_UUID);
        mSyncRxUuid = BluetoothLowEnergy.stringToUuid(ZWIFT_SYNC_RX_UUID);
        mSyncTxUuid = BluetoothLowEnergy.stringToUuid(ZWIFT_SYNC_TX_UUID);

        mTargetScanResult = null;
        mDevice = null;
        mConnectionTimer = new Timer.Timer();
        mRetryTimer = new Timer.Timer();
    }

    function start() as Void {
        mStopped = false;
        mConnectionState = "PROFILE WAIT";
        mProfileState = "REGISTERING";
        System.println("ShiftCore v0.3.0 BLE profile registration starting");

        try {
            BluetoothLowEnergy.setDelegate(self);
            var profile = {
                :uuid => mServiceUuid,
                :characteristics => [
                    {
                        :uuid => mAsyncUuid,
                        :descriptors => [BluetoothLowEnergy.cccdUuid()]
                    },
                    {
                        :uuid => mSyncRxUuid,
                        :descriptors => []
                    },
                    {
                        :uuid => mSyncTxUuid,
                        :descriptors => [BluetoothLowEnergy.cccdUuid()]
                    }
                ]
            };
            BluetoothLowEnergy.registerProfile(profile);
        } catch (e) {
            mProfileState = "ERROR";
            mConnectionState = "ERROR";
            setLastError("PROFILE ERROR", e);
            System.println("ShiftCore BLE profile registration call failed");
        }
    }

    function stop() as Void {
        mStopped = true;
        mConnectionTimer.stop();
        mRetryTimer.stop();
        mScanStatus = "STOPPED";
        mConnectionState = "STOPPED";

        try {
            BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_OFF);
        } catch (e) {
            System.println("ShiftCore BLE stop scan exception");
        }

        if (mDevice != null) {
            try {
                BluetoothLowEnergy.unpairDevice(mDevice as BluetoothLowEnergy.Device);
            } catch (e) {
                System.println("ShiftCore BLE stop unpair exception");
            }
        }

        System.println("ShiftCore v0.3.0 BLE stopped");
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

    function getProfileState() as String {
        return mProfileState;
    }

    function getConnectionState() as String {
        return mConnectionState;
    }

    function getServiceState() as String {
        return mServiceState;
    }

    function getCharacteristicSummary() as String {
        return "A" + (mAsyncAvailable ? "1" : "0") +
            " R" + (mSyncRxAvailable ? "1" : "0") +
            " T" + (mSyncTxAvailable ? "1" : "0");
    }

    function getConnectionAttempts() as Number {
        return mConnectionAttempts;
    }

    function getLastError() as String {
        return mLastError;
    }

    function getDiagnosticSummary() as String {
        return "ADV " + mAdvertisementsReceived + " MISS " + mMissingManufacturerData +
            " ZWIFT " + mValidZwiftPayloads + " ERR " + mProcessingErrors;
    }

    function onProfileRegister(uuid as BluetoothLowEnergy.Uuid, status as BluetoothLowEnergy.Status) as Void {
        if (mStopped) {
            return;
        }
        if (!uuid.equals(mServiceUuid)) {
            System.println("ShiftCore ignored profile callback for unrelated UUID");
            return;
        }

        if (status == BluetoothLowEnergy.STATUS_SUCCESS) {
            mProfileState = "READY";
            System.println("ShiftCore Zwift GATT profile registered");
            startScanning();
        } else {
            mProfileState = "ERROR";
            mConnectionState = "ERROR";
            mLastError = "PROFILE STATUS";
            System.println("ShiftCore Zwift GATT profile registration status=" + status);
        }
    }

    function onScanResults(scanResults as BluetoothLowEnergy.Iterator) as Void {
        if (mStopped) {
            return;
        }
        try {
            for (var item = scanResults.next(); item != null; item = scanResults.next()) {
                if (item instanceof BluetoothLowEnergy.ScanResult) {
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
            System.println("ShiftCore BLE result iterator exception");
        }
    }

    function onScanStateChange(scanState as BluetoothLowEnergy.ScanState, status as BluetoothLowEnergy.Status) as Void {
        if (status != BluetoothLowEnergy.STATUS_SUCCESS) {
            mScanStatus = "ERROR";
            mLastError = "SCAN STATUS";
        } else if (scanState == BluetoothLowEnergy.SCAN_STATE_SCANNING) {
            mScanStatus = "SCANNING";
        } else {
            mScanStatus = "OFF";
        }

        System.println("ShiftCore BLE scan state=" + scanState + " status=" + status);
    }

    function onConnectedStateChanged(device as BluetoothLowEnergy.Device, state as BluetoothLowEnergy.ConnectionState) as Void {
        if (mStopped) {
            return;
        }
        if (mDevice == null || device != mDevice) {
            System.println("ShiftCore ignored connection callback for non-target device");
            return;
        }

        mConnectionTimer.stop();
        System.println("ShiftCore right Click connection callback state=" + state);

        if (state == BluetoothLowEnergy.CONNECTION_STATE_CONNECTED) {
            // This callback is the sole source of the CONNECTED state.
            mConnectionState = "CONNECTED";
            mScanStatus = "OFF";
            inspectGatt(device);
        } else if (state == BluetoothLowEnergy.CONNECTION_STATE_DISCONNECTED) {
            mConnectionState = "DISCONNECTED";
            mLastError = "DISCONNECTED";
            cleanupCurrentDevice();
            scheduleRetry();
        } else {
            mConnectionState = "REJECTED";
            mLastError = "REJECTED";
            cleanupCurrentDevice();
            scheduleRetry();
        }
    }

    private function startScanning() as Void {
        if (mStopped) {
            return;
        }

        mConnectionState = "SCANNING";
        mScanStatus = "SCANNING";
        try {
            BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_SCANNING);
            System.println("ShiftCore BLE scan started for right Click V2");
        } catch (e) {
            mScanStatus = "ERROR";
            mConnectionState = "ERROR";
            setLastError("SCAN START", e);
        }
    }

    private function stopScanning() as Void {
        mScanStatus = "OFF";
        try {
            BluetoothLowEnergy.setScanState(BluetoothLowEnergy.SCAN_STATE_OFF);
        } catch (e) {
            setLastError("SCAN STOP", e);
            System.println("ShiftCore BLE scan stop request failed");
        }
    }

    private function processScanResult(scanResult as BluetoothLowEnergy.ScanResult) as Void {
        var zwiftData = readManufacturerData(scanResult);
        if (!isByteArray(zwiftData)) {
            mMissingManufacturerData = incrementDiagnosticCounter(mMissingManufacturerData);
        } else {
            var payload = zwiftData as Lang.ByteArray;
            var payloadSize = payload.size();
            if (payloadSize == 0) {
                mMissingManufacturerData = incrementDiagnosticCounter(mMissingManufacturerData);
            } else {
                var zwiftDataOffset = 0;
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
                        if (mConnectionState == "SCANNING" && mConnectionAttempts < MAX_CONNECTION_ATTEMPTS) {
                            beginConnection(scanResult);
                        }
                    } else if (deviceId == CLICK_V2_LEFT_DEVICE_ID) {
                        mValidZwiftPayloads = incrementDiagnosticCounter(mValidZwiftPayloads);
                        if (!mLeftClickV2Found) {
                            mLeftClickV2Found = true;
                            System.println("ShiftCore found Zwift Click V2 LEFT manufacturer ID=0x0B; not pairing");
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

        recordGenericDevice(scanResult);
    }

    private function beginConnection(scanResult as BluetoothLowEnergy.ScanResult) as Void {
        if (mStopped || mProfileState != "READY" || mConnectionState != "SCANNING" ||
            mConnectionAttempts >= MAX_CONNECTION_ATTEMPTS) {
            return;
        }

        // Keep the exact right-pod result while the asynchronous connection is pending.
        mTargetScanResult = scanResult;
        mConnectionAttempts += 1;
        mConnectionState = "CONNECTING";
        mServiceState = "WAIT";
        mAsyncAvailable = false;
        mSyncRxAvailable = false;
        mSyncTxAvailable = false;
        stopScanning();
        System.println("ShiftCore pairing request attempt=" + mConnectionAttempts);

        mConnectionTimer.stop();
        mConnectionTimer.start(method(:onConnectionTimeout), CONNECTION_TIMEOUT_MS, false);

        try {
            var retainedScanResult = mTargetScanResult;
            if (retainedScanResult == null || !(retainedScanResult instanceof BluetoothLowEnergy.ScanResult)) {
                mLastError = "NO SCAN RESULT";
                mConnectionTimer.stop();
                scheduleRetry();
                return;
            }
            var device = BluetoothLowEnergy.pairDevice(retainedScanResult as BluetoothLowEnergy.ScanResult);
            if (device == null || !(device instanceof BluetoothLowEnergy.Device)) {
                mLastError = "PAIR NULL";
                System.println("ShiftCore pairDevice returned null");
                mConnectionTimer.stop();
                scheduleRetry();
                return;
            }
            mDevice = device as BluetoothLowEnergy.Device;
            System.println("ShiftCore pairDevice accepted; awaiting connection callback");
        } catch (e) {
            mConnectionTimer.stop();
            setLastError("PAIR ERROR", e);
            System.println("ShiftCore pairDevice threw an exception");
            scheduleRetry();
        }
    }

    function onConnectionTimeout() as Void {
        if (mConnectionState != "CONNECTING") {
            return;
        }

        mConnectionState = "TIMEOUT";
        mLastError = "TIMEOUT";
        System.println("ShiftCore BLE connection timeout");
        cleanupCurrentDevice();
        scheduleRetry();
    }

    private function scheduleRetry() as Void {
        mConnectionTimer.stop();
        if (mStopped) {
            return;
        }

        if (mConnectionAttempts >= MAX_CONNECTION_ATTEMPTS) {
            mConnectionState = "FAILED";
            mTargetScanResult = null;
            stopScanning();
            System.println("ShiftCore BLE retry limit reached");
            return;
        }

        mConnectionState = "RETRY WAIT";
        mTargetScanResult = null;
        System.println("ShiftCore BLE retry scheduled in " + RETRY_DELAY_MS + "ms");
        mRetryTimer.stop();
        mRetryTimer.start(method(:onRetryTimer), RETRY_DELAY_MS, false);
    }

    function onRetryTimer() as Void {
        if (!mStopped && mConnectionState == "RETRY WAIT") {
            startScanning();
        }
    }

    private function cleanupCurrentDevice() as Void {
        var oldDevice = mDevice;
        mDevice = null;
        if (oldDevice != null) {
            try {
                BluetoothLowEnergy.unpairDevice(oldDevice as BluetoothLowEnergy.Device);
            } catch (e) {
                System.println("ShiftCore BLE unpair cleanup exception");
            }
        }
        mServiceState = "WAIT";
        mAsyncAvailable = false;
        mSyncRxAvailable = false;
        mSyncTxAvailable = false;
    }

    private function inspectGatt(device as BluetoothLowEnergy.Device) as Void {
        mServiceState = "CHECKING";
        try {
            var service = device.getService(mServiceUuid);
            if (service == null || !(service instanceof BluetoothLowEnergy.Service)) {
                mServiceState = "MISSING";
                mLastError = "SERVICE MISSING";
                System.println("ShiftCore Zwift GATT service unavailable");
                return;
            }

            var gattService = service as BluetoothLowEnergy.Service;
            mServiceState = "FOUND";

            var asyncCharacteristic = gattService.getCharacteristic(mAsyncUuid);
            var syncRxCharacteristic = gattService.getCharacteristic(mSyncRxUuid);
            var syncTxCharacteristic = gattService.getCharacteristic(mSyncTxUuid);

            if (asyncCharacteristic != null && asyncCharacteristic instanceof BluetoothLowEnergy.Characteristic) {
                mAsyncAvailable = true;
            }
            if (syncRxCharacteristic != null && syncRxCharacteristic instanceof BluetoothLowEnergy.Characteristic) {
                mSyncRxAvailable = true;
            }
            if (syncTxCharacteristic != null && syncTxCharacteristic instanceof BluetoothLowEnergy.Characteristic) {
                mSyncTxAvailable = true;
            }

            if (mAsyncAvailable && mSyncRxAvailable && mSyncTxAvailable) {
                mLastError = "NONE";
                System.println("ShiftCore Zwift GATT service and all 3 characteristics available");
            } else {
                mLastError = "CHAR MISSING";
                System.println("ShiftCore Zwift GATT characteristic availability " + getCharacteristicSummary());
            }
        } catch (e) {
            mServiceState = "ERROR";
            setLastError("GATT ERROR", e);
            System.println("ShiftCore GATT inspection exception");
        }
    }

    private function recordGenericDevice(scanResult as BluetoothLowEnergy.ScanResult) as Void {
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
        if (isNumber(rssi)) {
            return rssi.toString();
        }
        return "?";
    }

    private function readManufacturerData(scanResult as BluetoothLowEnergy.ScanResult) {
        return scanResult.getManufacturerSpecificData(ZWIFT_COMPANY_ID);
    }

    private function isByteArray(value) as Boolean {
        return value != null && value instanceof Lang.ByteArray;
    }

    private function isNumber(value) as Boolean {
        return value != null && value instanceof Lang.Number;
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

    private function setLastError(label as String, error) as Void {
        mLastError = label;
        if (error instanceof Lang.Exception) {
            var message = (error as Lang.Exception).getErrorMessage();
            if (message != null && message instanceof Lang.String) {
                System.println("ShiftCore " + label + ": " + message);
            }
        }
    }
}

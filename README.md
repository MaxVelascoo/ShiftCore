# ShiftCore: Zwift Click V2 BLE diagnostics

ShiftCore is a Connect IQ Data Field proof of concept for the Garmin Edge 530. The current build scans BLE advertisements and reports scan status, an approximate count of distinct advertised names, and whether it has identified the left or right Zwift Click V2 pod from Zwift manufacturer data. It does not connect to either pod, authenticate, decode button notifications, connect to a trainer, or send commands.

The physical controller is a Click V2 pair: the right pod has letter buttons and Plus; the left pod has directional arrows. The standalone MVP focuses on the right pod. Planned controls are **Plus = shift up** and **B = shift down**. This mapping is not implemented yet.

## Compatibility and build

- Installed Connect IQ SDK: 8.4.1.
- Product target: `edge530`; project API minimum: 3.1.0.
- The installed SDK documents `Toybox.BluetoothLowEnergy` for Data Fields and lists Edge 530 as a supported device. The scanner uses documented API 3.1 methods including `BluetoothLowEnergy.setDelegate`, `setScanState`, `BleDelegate.onScanResults`, `ScanResult.getManufacturerSpecificData`, and `ScanResult.getDeviceName`.
- The `BluetoothLowEnergy` permission is declared in `manifest.xml`.
- These facts establish compile/API availability only. They do not prove on-device Click V2 discovery or GATT compatibility.
- The diagnostic screen identifies this null-safety build as **SHIFTCORE v0.2.1**.

Compile and sign for the Edge 530 from this directory:

```sh
SDK="$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-8.4.1-2026-02-03-e9f77eeaa"
DEV_KEY="$HOME/Documents/Personal/Garmin/developer_key"
"$SDK/bin/monkeyc" -d edge530 -f monkey.jungle -o bin/EdgeShift.prg -y "$DEV_KEY"
```

## Research findings

Research reviewed on 2026-12-08. Protocol details below are observations from independent implementations and are not a Zwift-published protocol specification.

### BLE advertisement and pod identification

The cited implementations use Zwift's Bluetooth SIG company identifier **0x094A** (decimal 2378). The first vendor byte identifies the controller type:

| Manufacturer payload byte | Device identified by the implementations |
| --- | --- |
| `0x09` | Click V1 |
| `0x0A` | Click V2 right pod |
| `0x0B` | Click V2 left pod |

The V2 side IDs are defined in [zwiftboard's protocol constants](https://github.com/thomaschampagne/zwiftboard/blob/dev/internal/zwift/protocol.go) and are also used by [Swift Click's scanner](https://github.com/benoitzelsmann/swift-click/blob/main/swift_click/ble/controller.py) and [FreeBikeControl](https://github.com/grachpower/free-bike-control/blob/main/freeBikeControl/ClickBluetooth.swift). On raw BLE manufacturer AD data, the company identifier is little-endian (`4A 09`) before the vendor byte. The Garmin `getManufacturerSpecificData(0x094A)` API is keyed by company ID; the scanner accepts either the vendor payload alone or a raw payload that still includes `4A 09`. The returned byte layout still needs confirmation against the physical Edge 530.

The diagnostic Data Field recognizes the sides from manufacturer data, not from advertised names. It reports `RIGHT V2 FOUND`, `LEFT V2 FOUND`, or Click V1 if seen. A name match alone is not enough to claim a V2 side.

### Left/right behavior and standalone operation

The right pod is the standalone MVP target. Swift Click and zwiftboard report that it can operate without Zwift's cloud unlock. The left Click V2 pod is reported to require a time-limited, server-signed Zwift unlock; ShiftCore will not depend on Zwift authentication or cloud services, so left-pod operation is outside the initial MVP.

The expected right pod includes **Plus** and **B** among its five buttons. The requested mapping is Plus to shift up and B to shift down. No button input has been received or validated by ShiftCore yet.

### Services, characteristics, and button data

Implementations report these Zwift GATT identifiers:

| UUID | Reported role |
| --- | --- |
| `00000001-19CA-4651-86E5-FA29DCDD09D1` | Zwift custom service |
| `00000002-19CA-4651-86E5-FA29DCDD09D1` | Async characteristic; button notifications |
| `00000003-19CA-4651-86E5-FA29DCDD09D1` | Sync RX; writes to the controller |
| `00000004-19CA-4651-86E5-FA29DCDD09D1` | Sync TX; indications/replies |
| `0000FC82-0000-1000-8000-00805F9B34FB` | Additional service UUID scanned by some clients |

Button notifications are reported as a `0x23` frame followed by a protobuf message. Field 1 is a button bitmap, active-low: bit zero means that button is pressed. For the right V2 pod, **B is bit 5 (`0x20`)** and **Plus is bit 12 (`0x1000`)**. A decoder should track transitions so press and release are both visible. These constants come from [zwiftboard](https://github.com/thomaschampagne/zwiftboard/blob/dev/internal/zwift/protocol.go) and [Swift Click](https://github.com/benoitzelsmann/swift-click/blob/main/swift_click/ble/controller.py); ShiftCore has not yet implemented them.

### Handshake, keep-alive, and reconnect behavior

The implementations do not agree on the minimum activation sequence:

- Swift Click and `ftms_trainer` enable the async and sync-TX subscriptions, then write ASCII `RideOn` to Sync RX.
- FreeBikeControl writes `RideOn` followed by `02 03` after its notification setup.
- Current zwiftboard source describes `RideOn 02 03`, then `00 08 00`, then `00 08 10`, with short delays, as an activation sequence. It documents the `0xFF` challenge and signed reply as the locked left-pod path.

These are not interchangeable assumptions. ShiftCore has not selected or implemented a handshake; the right-pod sequence must be confirmed on the physical Edge 530 before use.

Keep-alive reports also differ. Swift Click writes `RideOn` periodically (3 seconds in its current implementation). Zwiftboard's current notes say periodic `RideOn` is a liveness check, not a way to prevent the right pod's idle sleep; it describes writing reset byte `0x18` around 55 seconds, then scan-gated reconnection. These behaviors have not been independently measured on the user's firmware. ShiftCore currently does not connect, keep the pod awake, reset it, or reconnect.

### Garmin Connect IQ API fit

The installed SDK's local `Toybox/BluetoothLowEnergy` documentation lists Edge 530 and Data Field as supported, and the scanner APIs compile for `edge530`. The SDK documents `pairDevice`, `Device.getService`, `Service.getCharacteristic`, characteristic read/write requests, and the BLE delegate's characteristic-change callback. A physical GATT connection, notification setup, connection-count impact, and right-pod behavior on the Edge 530 remain unverified. In particular, do not assume the desktop implementations' subscription workflow maps directly to Monkey C.

Official API reference: [Toybox.BluetoothLowEnergy](https://developer.garmin.com/connect-iq/api-docs/Toybox/BluetoothLowEnergy.html), [ScanResult](https://developer.garmin.com/connect-iq/api-docs/Toybox/BluetoothLowEnergy/ScanResult.html), [Characteristic](https://developer.garmin.com/connect-iq/api-docs/Toybox/BluetoothLowEnergy/Characteristic.html), and [BleDelegate](https://developer.garmin.com/connect-iq/api-docs/Toybox/BluetoothLowEnergy/BleDelegate.html).

## Implementations reviewed and source licenses

| Project | Research value | License status in the reviewed repository |
| --- | --- | --- |
| [OpenBikeControl/bikecontrol](https://github.com/OpenBikeControl/bikecontrol) | [Click implementation](https://github.com/OpenBikeControl/bikecontrol/blob/main/lib/bluetooth/devices/zwift/zwift_click.dart) and protobuf schema | Current `main` license is non-commercial; versions before its `gpl3` tag were GPL-3.0. See its [license](https://github.com/OpenBikeControl/bikecontrol/blob/main/LICENSE). |
| [benoitzelsmann/swift-click](https://github.com/benoitzelsmann/swift-click) | [BLE controller implementation](https://github.com/benoitzelsmann/swift-click/blob/main/swift_click/ble/controller.py): right-only V2 model IDs, button masks, handshake and lifecycle | GPL-3.0. See [license](https://github.com/benoitzelsmann/swift-click/blob/main/LICENSE). |
| [thomaschampagne/zwiftboard](https://github.com/thomaschampagne/zwiftboard) | [Protocol constants](https://github.com/thomaschampagne/zwiftboard/blob/dev/internal/zwift/protocol.go) and [BLE connection lifecycle](https://github.com/thomaschampagne/zwiftboard/blob/dev/internal/ble/ble.go): manufacturer IDs, pod sides, UUIDs, frame decode and recent keep-alive observations | MIT. See [license](https://github.com/thomaschampagne/zwiftboard/blob/dev/LICENSE). |
| [orsic/ftms_trainer](https://github.com/orsic/ftms_trainer) | [Click implementation](https://github.com/orsic/ftms_trainer/blob/master/trainer/click.py): right Click V2 handshake and button decoding | No repository license file was found in the reviewed branch. No source was copied. |
| [grachpower/free-bike-control](https://github.com/grachpower/free-bike-control) | [ClickBluetooth.swift](https://github.com/grachpower/free-bike-control/blob/main/freeBikeControl/ClickBluetooth.swift): V2 side identification, GATT UUIDs and notification setup | No repository license file was found in the reviewed branch. No source was copied. |

No third-party source code has been copied into ShiftCore. Protocol facts were independently implemented in the scanner. Review a project's applicable license and version before any future code reuse.

## Current diagnostic limits and unverified assumptions

- The on-screen general device count is approximate: Connect IQ `ScanResult` does not expose a stable BLE address. It counts distinct advertised names plus at most one anonymous advertiser.
- V2 detection assumes the manufacturer-data lookup returns either the Zwift vendor payload or the raw bytes beginning with `4A 09`; the physical Edge must confirm which layout is returned.
- A matching `0x0A` or `0x0B` identifies a Click V2 side according to the cited implementations. v0.2.1 physically detected both pods on the Edge 530; this does not establish GATT or button support.
- The Click V2 GATT service may be hidden or behave differently before/after use with Zwift. Scanner visibility does not prove service discovery, notification access, or standalone button events.
- The left pod's unlock behavior, the minimum right-pod handshake, idle timeout, keep-alive effect, and reconnect timing have not been validated with the actual controller firmware.
- No cloud authentication, trainer control, button decoding, virtual gears, or monetization is implemented.

## Edge 530 crash evidence and scanner fix

The physical Edge 530 produced a `CIQ_LOG.YML` crash report with firmware **9.75** and reported Connect IQ runtime **5.2.0**. The report was `Unexpected Type Error: Failed invoking <symbol>` at `ShiftBleScanner.mc:107` in `processScanResult`, called from `onScanResults`. The reported source line called `size()` on the result of `getManufacturerSpecificData(0x094A)` without a null check. Although SDK 8.4.1's [`ScanResult` reference](https://developer.garmin.com/connect-iq/api-docs/Toybox/BluetoothLowEnergy/ScanResult.html) declares that method as returning `Lang.ByteArray`, the device report is evidence that this runtime path returned a value on which the method could not be invoked; the revised scanner treats the value as nullable and validates its runtime type.

The scanner now:

- Checks manufacturer data for null, `ByteArray` type, and nonzero length before calling `size()` or indexing it. It checks the payload size before every indexed read.
- Treats absent or empty Zwift data as a normal advertisement condition and continues generic name/anonymous device discovery.
- Handles each `ScanResult` independently. Recoverable exceptions increment an error counter and do not abort processing the rest of the batch.
- Saturates diagnostic counters at 999999 for advertisements received, missing manufacturer data, recognized Zwift payloads, and processing errors. It logs the counter summary every 32 advertisements and logs individual processing errors.
- Keeps BLE API calls inside the callback guarded by per-advertisement exception handling where recoverable; generic discovery still depends on the BLE result object and its documented getters being usable.

Monkey C `try/catch` handles nonfatal `Lang.Exception` exceptions. Garmin's [Exceptions and Errors guide](https://developer.garmin.com/connect-iq/monkey-c/exceptions-and-errors/) states that fatal runtime errors, including **Unexpected Type**, cannot be caught. The null/type/length checks are therefore the primary protection. The per-advertisement catch is for recoverable exceptions only.

### Physical validation result for build v0.2.1

Physical test on Garmin Edge 530 (firmware **9.75**, reported Connect IQ runtime **5.2.0**) passed. The installed v0.2.1 field displayed **DEVICES 1**, **RIGHT V2 FOUND**, and **LEFT V2 FOUND**. The previous `Unexpected Type` runtime crash did not recur during the retest. This validates Click V2 advertisement identification and scanner stability in that physical test. `DEVICES` remains an approximate count: it counts distinct advertised names plus at most one anonymous advertiser, so unnamed advertisers can be grouped together. GATT connection, service/characteristic access, button notifications, and trainer control remain unvalidated.

## Next milestone: v0.3.0 GATT diagnostics

v0.3.0 targets only the Click V2 right pod (`0x094A` manufacturer ID, device type `0x0A`). It will retain the matching `ScanResult`, register the Zwift custom service and its expected characteristics using the installed SDK's BLE profile APIs, request connection with `pairDevice()`, and confirm the result only from the BLE connection-state callback. It will inspect service and characteristic availability with nullable-result checks, bounded connection timeout/retry behavior, and diagnostic UI. It will not connect to the left pod, send handshake/protocol writes, authenticate with Zwift, or control a trainer. Stable GATT operation remains subject to physical Edge 530 validation.

## Physical deployment and retest

After compiling, with the Edge 530 mounted as `GARMIN`, copy the signed PRG without macOS extended attributes and remove stale AppleDouble sidecar files:

```sh
find /Volumes/GARMIN/Garmin/Apps -maxdepth 1 -name '._EdgeShift*' -delete
cp -X bin/EdgeShift.prg /Volumes/GARMIN/Garmin/Apps/EdgeShift.prg
```

Safely eject the device, open the field during an activity, and confirm the screen says **SHIFTCORE v0.2.1**. The physical retest has confirmed the right and left Click V2 advertisements and no repeat crash. Retrieve `CIQ_LOG.YML` after future tests if the crash recurs; old crash entries remain historical and must be compared by timestamp with the build installation.

## Physical scan test

1. Rebuild `bin/EdgeShift.prg` with the command above and copy it to `GARMIN/Garmin/Apps/EdgeShift.prg` on the Edge 530.
2. Safely eject the Garmin. In an indoor cycling activity, add EdgeShift as a Connect IQ Data Field and display it.
3. Wake the right Click V2 pod by pressing a button. Keep it disconnected from Zwift and other BLE hosts during the scan.
4. Confirm whether the Data Field reports **RIGHT V2 FOUND**. Wake the left pod separately to verify that it reports **LEFT V2 FOUND**.
5. Record the controller firmware and result. Do not treat simulator results as BLE hardware validation.

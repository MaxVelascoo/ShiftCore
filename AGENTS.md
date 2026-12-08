# ShiftCore

## Project overview

ShiftCore is a Garmin Connect IQ application that provides standalone virtual shifting for indoor smart trainers directly from a Garmin Edge cycling computer.

The goal is to enable virtual shifting without requiring Zwift, a smartphone, an external computer, additional hardware, cloud services or recurring subscriptions.

The application should run as a Connect IQ Data Field during a standard indoor cycling activity.

## Initial development hardware

- Garmin Edge 530
- Elite Direto XR smart trainer
- Zwift Cog
- Zwift Click V2 pair: right pod with letter buttons and Plus; left pod with directional arrows
- Development environment: macOS, Visual Studio Code, Connect IQ SDK
- Programming language: Monkey C

This hardware is the initial development and testing environment, not the intended limit of product compatibility.

The standalone first MVP targets only the right Click V2 pod. The planned map is Plus = shift up and B = shift down. v0.2.1 advertisement detection has been physically validated on the Edge 530 with both Click V2 pods; do not extend that validation claim to GATT access, button notifications, or trainer control until each is tested on hardware.

## Long-term product vision

Build a commercially distributable virtual shifting application for Garmin Connect IQ, supporting multiple smart trainer manufacturers and different input controllers.

Potential future compatibility:

- Elite
- Wahoo
- Garmin Tacx
- Van Rysel
- JetBlack
- Other compatible smart trainers
- Zwift Click V1 and V2
- Shimano Di2 and SRAM AXS auxiliary controls

Do not claim compatibility with hardware that has not been validated.

## Architecture

Maintain a modular architecture separating:

- Bluetooth communication
- Input controller protocols
- Trainer communication protocols
- Virtual gearing engine
- User interface
- Connection lifecycle management
- Persistent configuration

Prefer standard protocols where possible, including Bluetooth FTMS and ANT+ FE-C.

Avoid hardcoding Elite-specific behavior into the core application.

Trainer-specific implementations should be isolated behind dedicated adapters.

## Technical constraints

- The initial target is Garmin Edge 530.
- Verify API availability against the actual device and Connect IQ SDK.
- The right Click V2 pod is the standalone controller target; do not make Zwift cloud authentication or account services a runtime dependency.
- The left Click V2 pod may require Zwift's server-signed unlock and is outside the standalone MVP unless a documented, lawful offline path is found.
- Respect device memory and Bluetooth connection limits.
- The application must operate during a normal Garmin indoor cycling activity.
- Native Garmin activity recording must remain functional.
- The Garmin must not require touchscreen interaction.
- No external runtime dependencies or cloud infrastructure.
- Avoid conflicts with Garmin's native smart trainer control.
- Handle connection failures safely.
- Never send uncontrolled or excessive resistance commands to the trainer.

## Development roadmap

### Phase 1 — Bluetooth proof of concept

- Verify that the generated Data Field compiles for Edge 530.
- Verify BluetoothLowEnergy support and permissions.
- Scan for nearby BLE devices.
- Identify Click V2 right and left pods from Zwift manufacturer data, and distinguish them from Click V1.
- Physical advertisement detection is validated for both Click V2 pods on the Edge 530; the right pod is the only GATT connection target in v0.3.0.
- Implement and physically validate right-pod GATT connection and expected characteristic discovery without sending handshake commands; keep account/cloud unlock out of the MVP.
- Receive and decode Plus and B button press/release events; planned mapping is Plus = shift up, B = shift down.
- Display scan/controller diagnostics. Do not add trainer control in this phase.

Do not control the trainer during this phase.

### Phase 2 — Trainer communication

- Investigate FTMS and ANT+ FE-C support.
- Discover the Elite Direto XR.
- Validate simultaneous controller and trainer communication.
- Read trainer capabilities and supported control operations.
- Safely test basic resistance commands.
- Validate compatibility with native Garmin activity recording.

### Phase 3 — Virtual shifting engine

- Implement configurable virtual gear ratios.
- Implement a realistic resistance model.
- Separate virtual gearing logic from trainer-specific communication.
- Implement resistance limits and safe transitions.
- Handle disconnects and reconnections.

### Phase 4 — Production application

- Implement the final training interface.
- Add persistent settings.
- Support additional Garmin devices.
- Validate additional smart trainers.
- Add alternative controller implementations.
- Prepare Connect IQ Store distribution.

## Development principles

- Work incrementally.
- Prioritize hardware validation before UI polish.
- Compile and validate each meaningful change.
- Do not invent Monkey C APIs or undocumented protocol constants.
- Verify technical assumptions using official documentation and established protocol references.
- Review each third-party source license before reusing code; protocol research alone does not grant permission to copy source.
- Keep code modular, maintainable and memory-efficient.
- Review third-party software licenses before reusing code.
- Document unverified assumptions and hardware test requirements.
- Do not introduce unnecessary dependencies or abstractions.
- Do not implement monetization until the core functionality is validated.

## Current milestone

v0.2.1 physical validation passed on the Garmin Edge 530 (firmware 9.75; reported Connect IQ runtime 5.2.0): the display showed `DEVICES 1`, `RIGHT V2 FOUND`, and `LEFT V2 FOUND`, and the previous runtime crash did not recur in the retest. The generic count is approximate and unnamed advertisements may be grouped as one. This confirms advertisement detection and scanner stability in that retest only; it does not confirm GATT connection, characteristic discovery, or button notifications.

Next milestone: v0.3.0 diagnostic GATT connection to the Zwift Click V2 right pod only. Register the verified Zwift service profile, connect through `pairDevice()`, confirm connection only from the BLE connection-state callback, and inspect registered services and characteristics without sending protocol writes.

The v0.3.0 diagnostic GATT implementation compiles and is signed for `edge530`; physical connection and service/characteristic discovery remain pending. No handshake, button decoding, or trainer control has been implemented or validated on physical hardware.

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

The standalone first MVP targets only the right Click V2 pod. The planned map is Plus = shift up and B = shift down. Do not treat manufacturer data or a successful scan as proof of physical compatibility; validate on the Edge 530 with the actual pods.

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
- Confirm the right pod on physical Edge 530 hardware before claiming compatibility.
- After scan validation, investigate GATT discovery and the right-pod handshake; keep account/cloud unlock out of the MVP.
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

Phase 1: validate discovery and receive real Zwift Click V2 right-pod button events on a physical Garmin Edge 530. The current diagnostic scanner has not yet been validated against the physical controller.

The project has been created using the Connect IQ Data Field template. No Click V2 GATT connection, handshake, button decoding, or trainer control has been validated on physical hardware yet.

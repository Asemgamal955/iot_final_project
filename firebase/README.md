# Smart Garage Firebase plan

The existing `/simulation` data is for testing only. It does not represent live
device status and must not control hardware.

The app and firmware use `/devices`, with logical slots, gate, safety and
lighting modules. A single ESP32 can implement all four modules.

Keep writes locked until app and device identities and their permissions are
configured and tested. Never publish service-account keys,
passwords, or device credentials in the repository.

`database.rules.json` contains the prepared rules for the separate device
identity, sensor history, schedules and selected admin commands. They passed
local emulator tests and are deployed. `firebase.json` and `.firebaserc`
configure the CLI for this project.
`simulation.json` is a snapshot of the sample data, not live telemetry; do not
import it at the database root because an import can overwrite existing data.

`initial-devices.json` records the initial live `/devices` structure deployed
to the project. Its modules are marked `not_configured`; the two automation
settings are disabled. Do not re-import it over live data. Readings, thresholds,
and commands must be added only after their contracts and hardware are ready.

The gate has no independent obstruction sensor. See
`hardware/smart_garage/README.md` for the current local behavior and the
physical tests required before demonstration.

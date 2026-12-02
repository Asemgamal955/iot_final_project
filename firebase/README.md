# Smart Garage Firebase plan

The existing `/simulation` data is for testing only. It does not represent live
device status and must not control hardware.

The Flutter prototype currently expects data under `/devices`, with separate
slots, gate, safety, and lighting modules. These are logical modules: they do
not require separate ESP32 boards. The exact production paths and access rules
still need to be agreed with the hardware and app teams.

Keep writes locked until app and device identities and their permissions are
configured and tested. Never publish service-account keys,
passwords, or device credentials in the repository.

`database.rules.json` is a local copy of the deployed rules: only the existing
test user's UID can read `/devices` and `/simulation`; all client writes are
denied. The ESP32 does not yet have a separate identity. `firebase.json` and
`.firebaserc` configure the CLI for this project. Do not enable commands until
device authentication, safe command behavior, and tests are ready.
`simulation.json` is a snapshot of the sample data, not live telemetry; do not
import it at the database root because an import can overwrite existing data.

`initial-devices.json` records the initial live `/devices` structure deployed
to the project. Its modules are marked `not_configured`; the two automation
settings are disabled. Do not re-import it over live data. Readings, thresholds,
and commands must be added only after their contracts and hardware are ready.

Gate obstruction detection, the local alarm, and lighting automation must work
without Firebase. Remote gate commands need expiration and must never override
obstruction protection.

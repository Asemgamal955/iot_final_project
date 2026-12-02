# Draft security rules

`database.rules.draft.json` is not deployed. It restricts reads to the existing
app account and a placeholder device UID. The device can write sensor and status
paths; the app can write a small set of validated settings and light commands.
All other client writes are denied. The distance range is provisional and must
be calibrated and agreed with the hardware team.

Before deployment, create the device identity, replace the UID placeholder,
agree on field names, constrain sensor/status writes to the actual modules and
test allowed and denied access. A Firebase device identity must sign in and
refresh its ID token; it must not use an Admin SDK key on the ESP32.

Gate commands are deliberately denied: first agree on expiring, non-replayable
commands and implement local obstruction protection. Fire thresholds and buzzer
commands are denied until the hardware and alarm logic are agreed. The device
must enforce alarm priority and gate safety locally regardless of cloud state.
The Flutter prototype currently disables writes; this draft alone does not enable
the app's controls. Keep using the deployed read-only rules until integration
and end-to-end tests are ready.

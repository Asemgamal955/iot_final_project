# Integration status

The `smart_garage_app` folder is the generated Flutter project. Firebase
Authentication and read-only Realtime Database access are wired in source.
Its Android prototype (`com.example.smart_garage_app`) is registered with
Firebase and has its Google Services configuration and plugin. This package ID
is a placeholder; if it changes, register a matching Firebase Android app and
replace the configuration. Flutter Doctor cannot find an Android SDK. Install
and configure it, then run the app and verify login and live reads. The web
target has not been registered or configured with Firebase.

The deployed rules allow the existing test account to read only. Client writes,
including commands and settings, are disabled. The controls in this source are
intentionally disabled until the hardware teammate implements expiring commands,
obstruction checks, local alarm priority and a separate device identity. The
optional history, schedules and roles are not integrated; do not treat their
simulated implementations as real functionality.

Hardware teammate: agree on the contract in `database-design.md` before coding.
Use authenticated device access, server timestamps in milliseconds, and
reconnect handling. Report real sensor states rather than placeholder values.
The gate must ignore expired or replayed requests and remain open on obstruction
or an obstruction sensor fault. Fire-alarm and gate logic must run locally.
Test the final rules with authorized and unauthorized identities before any
write access is deployed. Do not commit Wi-Fi or Firebase credentials.

# Integration status

The `smart_garage_app` folder is the generated Flutter project. Firebase
Authentication and read-only Realtime Database access are wired in source.
Its Android prototype (`com.example.smart_garage_app`) is registered with
Firebase and has its Google Services configuration and plugin. This package ID
is a placeholder; if it changes, register a matching Firebase Android app and
replace the configuration. Flutter Doctor cannot find an Android SDK. Install
and configure it, then run the app and verify login and live reads. The web
target has not been registered or configured with Firebase.

The deployed rules allow the device and selected admin writes, including sensor
history and daily light schedules. The rules passed local emulator tests. The app and firmware contain these features, but the
firmware must be uploaded and the full integration tested on real hardware.

Hardware teammate: agree on the contract in `database-design.md` before coding.
Use authenticated device access, server timestamps in milliseconds, and
reconnect handling. Report real sensor states rather than placeholder values.
The gate must ignore expired or replayed requests and remain open on obstruction
or an obstruction sensor fault. Fire-alarm and gate logic must run locally.
Test the final rules with authorized and unauthorized identities before any
write access is deployed. Do not commit Wi-Fi or Firebase credentials.

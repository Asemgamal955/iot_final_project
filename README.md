# Smart Garage IoT

This repository contains the team's Flutter app and Firebase configuration for
a smart garage with three parking spaces, a gate, lighting, and a fire warning.

## Start working on the app

1. Install [Flutter](https://docs.flutter.dev/install) (this project was prepared
   with Flutter 3.50.1) and [Android Studio and the Android SDK](https://docs.flutter.dev/platform-integration/android/setup).
2. Run `flutter doctor` and finish the Android SDK setup and license steps.
3. In a terminal, run:

   ```sh
   cd smart_garage_app
   flutter pub get
   flutter run
   ```

Connect an Android phone with USB debugging or start an Android emulator. The
Android app is registered with the shared Firebase project; its configuration
is in `smart_garage_app/android/app/google-services.json`. The web target is not
configured for Firebase. Each teammate needs their own Firebase project access
to manage the backend; GitHub access alone does not grant it.

## Where things are

- `smart_garage_app/`: active Flutter project. Make app changes here.
- `flutter_work/`: earlier source snapshot retained for reference.
- `firebase/`: database design, prepared rules and integration notes.
- `hardware/smart_garage/`: modified ESP32 sketch and setup instructions.
- `Fall_2026_IoT_Final_Project_Requirements.pdf`: course requirements.

## Current status

The Android app and ESP32 firmware have been prepared for Firebase integration,
but have not been tested together on real hardware. The deployed rules allow the
device to write sensor data and the admin to use selected controls. The rules
for sensor history and schedules passed local emulator tests and are deployed.
`simulation` is test data.
See `hardware/smart_garage/README.md` before uploading or testing the firmware.

Do not commit passwords, ESP32 credentials, service-account keys, signing keys,
or `.env` files. Share any test credentials privately outside the repository.

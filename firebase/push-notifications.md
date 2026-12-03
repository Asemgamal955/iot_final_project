# Gas alert push notifications

The Android app registers a notification token for each signed-in admin or user
after notification permission is granted. The database rules restrict token access
to its owner. The Cloud Function `sendGasAlert` watches the gas alert state and
sends an FCM notification when it changes to true. The existing foreground alert
continues to use the live database state. The ESP32 buzzer operates locally.

The function is prepared in `functions/`, but must be deployed before automatic
push alerts work. Cloud Functions deployment requires Firebase's Blaze billing
plan; switching plans and enabling billing must be done by the project owner.
Afterwards run `npm ci` in `functions/` and deploy from the repository root with
`firebase deploy --only functions:sendGasAlert --project iot-final-project-c7cba`.
Database rules must also be deployed. Do not put service account credentials in
the application or repository.

Install the updated Android app, sign in as each test user, and allow Android
notifications. With internet access, put the app in the background and trigger
the gas sensor; check that each registered device receives the alert. Reset the
sensor before testing again. Also test the in-app warning and local buzzer.
An Android device with Google Play services is required; delivery can be delayed
or unavailable and Android force-stop requires reopening the app. Do not rely on
push messages as a life-safety alarm.

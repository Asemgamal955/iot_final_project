# ESP32 and Firebase integration

Open `smart_garage.ino` in Arduino IDE. The original `hardware_Code.txt` has not
been replaced. The modified sketch was prepared for a generic ESP32 using
Arduino-ESP32 3.3.8, ESP32Servo 3.2.0 and ArduinoJson 7.4.3.

For this computer, `config.h` was created locally and is ignored by Git. Enter
the garage Wi-Fi name and password in `WIFI_SSID` and `WIFI_PASSWORD` there.
The separate device account, generated password and Firebase API key are already
in that local file. Never commit or share that file. On another computer, copy
`config.example.h` to `config.h` and provision the device credentials privately.
The public Google root certificate file is required for TLS verification.

Select the actual ESP32 board and port before uploading. Generic-board compile
success does not verify the particular hardware, wiring, supply voltage or Wi-Fi.
Open the serial monitor at 115200 baud to inspect connection status without
printing credentials. The Firebase rules in `firebase/database.rules.json` are
deployed and were tested in a local emulator; real hardware integration remains
untested. The app build must also be updated.

The local sensor loop runs separately from Firebase networking. Sensor-triggered
opening closes on the existing timer; an app-requested opening is held until an
app close request. Closing is rejected when the approach sensor reports an object
nearby, times out or has no recent reading. The manual hold is saved across
restarts; an accepted close returns to automatic mode. The three-second gas
buzzer behavior is unchanged. The gate has no independent obstruction sensor; a
clear approach-sensor reading does not prove the gate path is clear. Use only as
a supervised small model and check the path during physical tests. This is not
a certified fire alarm or gate safety system.

With approved rules and a working network, the board sends parking, gas, gate
and light status and reads light commands, gate open/close requests and a gate
detection distance between 3 and 100 cm. Gate requests expire and their IDs are
stored locally to prevent replay. The device reports whether it applied or
rejected the last request. Light requests are cleared from local memory when
the connection is lost, while PIR lighting and gas warning remain local. The
gate detection distance defaults to 12 cm after a reboot if Firebase is absent.

The admin can configure one daily light-on/light-off interval in Cairo time.
Motion and the manual-on switch can also keep the lights on outside that
interval. The ESP32 caches the last valid schedule and uses it while offline,
provided its clock was synchronized after power-up. After a power loss it needs
internet time synchronization before it can apply a schedule. Sensor history
is sampled approximately once per minute while Firebase is reachable, with at
most 120 samples retained. Short motion or gas events may fall between samples.
This scheduling and history firmware must be uploaded and tested on the device.

The firmware targets one-second cloud cycles and gives gas alerts and gate
requests their own task. HTTPS round trips and Wi-Fi conditions can make the
actual interval longer; it is not a one-second guarantee. The serial monitor
reports the measured `Gas/gate cycle` in milliseconds. A brief gas detection is
retained until an upload succeeds and stays visible for at least five seconds;
an old cleared alert is not replayed more than 60 seconds after detection. Gas
history remains a one-minute sample and may miss brief events. The app warning
is shown only while the signed-in app is open, not as a background notification.

An LM35 analog temperature sensor is read on GPIO 34. Its nominal output is
10 mV per degree Celsius; verify the sensor supply, common ground and safe GPIO
voltage, and check readings against a thermometer. The admin can set the alarm
threshold from 30 to 100 °C in the app (default 35 °C). Above the threshold the
buzzer sounds continuously; the gas sensor can also activate the same buzzer.
The ESP32 retains the last received temperature threshold for offline use.
An analog reading alone cannot reliably detect a disconnected LM35. Flash the
updated sketch and test both temperature and gas alarms on the actual hardware.

Before a real demonstration, test each pin and sensor, safe power and GPIO
voltages, local operation with Wi-Fi off, Firebase reconnect, token renewal,
time synchronization, admin/user permissions, gate command expiry, and gate
and gas behavior under sensor faults. The firmware has not been tested on the
physical hardware.

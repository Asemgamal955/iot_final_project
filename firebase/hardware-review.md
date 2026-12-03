# Hardware integration review

Source: `hardware_Code.txt`, reviewed as supplied. This code runs local logic;
it has no Wi-Fi, Firebase authentication, cloud telemetry or remote commands.

| Function | Current hardware/code |
| --- | --- |
| Controller | ESP32; servo on GPIO 27 |
| Gate | Ultrasonic trigger GPIO 14, echo GPIO 13; opens at 12 cm; closes after 3 seconds |
| Parking | IR sensors GPIO 32, 33 and 25, LOW means occupied |
| Gas warning | MH-MQ digital output GPIO 4, LOW means alert; buzzer GPIO 18 |
| Motion lighting | PIR GPIO 35; ceiling LEDs GPIO 26, 23, 22, 21 and 19 |
| Capacity LEDs | Red GPIO 15, green GPIO 2 |

## Integration consequences

- Map slot booleans to `devices/slots_module/sensors/slot1`, `slot2`, `slot3`.
- Publish the ultrasonic distance, commanded gate position, gas alert, actual
  lighting state and device heartbeat. Sensor timeout must be represented as
  unknown, not a valid 999 cm measurement or an open gate path.
- The gas sensor currently uses only digital D0. It cannot supply the numeric
  smoke reading or software-adjustable smoke threshold assumed by the app. The
  physical sensor module's adjustment and calibration must be confirmed.
- The buzzer currently stops after three seconds even if gas remains detected.
  Discuss expected local alarm behavior before modifying the firmware.
- With no separate obstruction sensor, the approach sensor and timer do not
  prove that the gate path is clear. Firmware currently closes after timeout,
  including after an ultrasonic timeout. Agree on a model-appropriate safe gate
  design and test it before enabling automatic or remote closing.
- The app's persistent OPEN/CLOSE command is not implemented by this firmware
  and must not be enabled until command expiry, replay prevention, and local
  gate safety are agreed and implemented.
- Hardware details such as sensor supply voltages and the ultrasonic echo output
  need verification against ESP32 GPIO voltage limits before connection.

The deployed Firebase rules currently allow the two app accounts to read and
deny all client writes. Device identity and scoped write rules are not yet set up.

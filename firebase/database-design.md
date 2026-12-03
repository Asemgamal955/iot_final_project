# Smart Garage database design (draft)

This is an earlier design draft. The current integration contract and its
limitations are documented in `../hardware/smart_garage/README.md` and the
locally tested and deployed rules in `database.rules.json`.

`simulation` contains test data only; never connect it to actuators.

Use `/devices` for live data. These names match the Flutter prototype's logical
modules, even if one ESP32 implements all of them:

```text
devices/
  slots_module/sensors/slot1, slot2, slot3    Boolean: true means occupied
  gate_module/sensors/distance                Number: centimeters
  gate_module/status/position                 open, closed, moving, or unknown
  gate_module/settings/autoMode               Boolean
  gate_module/settings/detectDistance         Number: centimeters
  safety_module/sensors/smoke                 Raw sensor reading
  safety_module/sensors/fireAlert             Boolean
  safety_module/settings/smokeThreshold      Raw reading threshold
  lighting_module/status/lightOn              Boolean
  lighting_module/settings/autoLight          Boolean
  <module>/status/lastSeen                   Unix time in milliseconds
```

These paths describe a proposed contract; missing readings mean unknown, not
safe, empty, or offline with certainty. The existing prototype uses seconds for
lastSeen; it must be updated to milliseconds before integration. Thresholds
must be calibrated for the actual hardware and are not supplied as defaults.

The ESP32 publishes readings and observed status; the authenticated app writes
only permitted settings and requests. Device authentication and granular
security rules must be designed and tested before enabling access.

Gate requests require unique identifiers and expiry, and must be ignored if
stale or previously processed. The existing prototype's persistent OPEN/CLOSE
command does not yet satisfy this requirement. The device must never close onto
an obstruction, and must handle sensor failures locally. The buzzer must not be
silenced by a remote command while the alarm condition is active. All safety
logic must continue without network access. These are model-project safeguards,
not a certified safety system.

// A timed action: "at HH:mm, turn the lights ON" or "open the gate"
class Schedule {
  final String id;
  final String device; // 'light' or 'gate'
  final bool turnOn; // light: ON/OFF, gate: OPEN/CLOSE
  final int hour;
  final int minute;
  final bool enabled;

  const Schedule({
    required this.id,
    required this.device,
    required this.turnOn,
    required this.hour,
    required this.minute,
    required this.enabled,
  });

  String get timeText =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  String get label => device == 'light'
      ? (turnOn ? 'Turn lights ON' : 'Turn lights OFF')
      : (turnOn ? 'Open the gate' : 'Close the gate');

  Schedule copyWith({bool? enabled}) => Schedule(
        id: id,
        device: device,
        turnOn: turnOn,
        hour: hour,
        minute: minute,
        enabled: enabled ?? this.enabled,
      );

  Map<String, dynamic> toMap() => {
        'device': device,
        'turnOn': turnOn,
        'hour': hour,
        'minute': minute,
        'enabled': enabled,
      };

  factory Schedule.fromMap(String id, Map m) => Schedule(
        id: id,
        device: m['device'] as String,
        turnOn: m['turnOn'] as bool,
        hour: m['hour'] as int,
        minute: m['minute'] as int,
        enabled: m['enabled'] as bool,
      );
}
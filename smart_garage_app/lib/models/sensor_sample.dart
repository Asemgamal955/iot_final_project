class SensorSample {
  final DateTime time;
  final bool slot1, slot2, slot3, motion, gas, lightOn, gateOpen;
  final double? distance, temperatureC;

  const SensorSample({required this.time, required this.slot1, required this.slot2,
    required this.slot3, required this.motion, required this.gas,
    required this.lightOn, required this.gateOpen, this.distance, this.temperatureC});

  static SensorSample? fromValue(Object? value) {
    if (value is! Map || value['time'] is! num ||
        value['slot1'] is! bool || value['slot2'] is! bool || value['slot3'] is! bool ||
        value['motion'] is! bool || value['gas'] is! bool ||
        value['lightOn'] is! bool || value['gateOpen'] is! bool ||
        (value['distance'] != null && value['distance'] is! num) ||
        (value['temperatureC'] != null && value['temperatureC'] is! num)) return null;
    return SensorSample(
      time: DateTime.fromMillisecondsSinceEpoch((value['time'] as num).toInt()),
      slot1: value['slot1'] as bool, slot2: value['slot2'] as bool,
      slot3: value['slot3'] as bool, motion: value['motion'] as bool,
      gas: value['gas'] as bool, lightOn: value['lightOn'] as bool,
      gateOpen: value['gateOpen'] as bool,
      distance: (value['distance'] as num?)?.toDouble(),
      temperatureC: (value['temperatureC'] as num?)?.toDouble(),
    );
  }
}

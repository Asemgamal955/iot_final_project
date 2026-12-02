// One history sample (the ESP32 modules will write these to Firebase later)
class Reading {
  final DateTime time;
  final double smoke;
  final double distance;
  final int freeSlots;

  const Reading({
    required this.time,
    required this.smoke,
    required this.distance,
    required this.freeSlots,
  });

  Map<String, dynamic> toMap() => {
        'time': time.millisecondsSinceEpoch ~/ 1000, // epoch seconds
        'smoke': smoke,
        'distance': distance,
        'freeSlots': freeSlots,
      };

  factory Reading.fromMap(Map m) => Reading(
        time: DateTime.fromMillisecondsSinceEpoch((m['time'] as int) * 1000),
        smoke: (m['smoke'] as num).toDouble(),
        distance: (m['distance'] as num).toDouble(),
        freeSlots: m['freeSlots'] as int,
      );
}
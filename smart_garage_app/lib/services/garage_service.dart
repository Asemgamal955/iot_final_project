import 'dart:async';
import 'dart:math';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import '../models/reading.dart';
import '../models/schedule.dart';
import '../models/sensor_sample.dart';
import 'auth_service.dart';

class PermissionDeniedException implements Exception {
  final String message;
  const PermissionDeniedException([this.message = 'Admin access required']);
  @override
  String toString() => message;
}

abstract class GarageService {
  // Later: GarageService.instance = FirebaseGarageService();
  static GarageService instance = FirebaseGarageService();

  Stream<Object?> watch(String path);
  Future<void> write(String path, Object value);

  Stream<List<Reading>> watchHistory();
  Stream<List<Schedule>> watchSchedules();
  Future<void> saveSchedule(Schedule s);
  Future<void> deleteSchedule(String id);
  Stream<List<SensorSample>> watchSensorHistory();
  Stream<Map<String, Object>?> watchLightSchedule();
  Future<void> saveLightSchedule({required bool enabled, required int startMinute, required int endMinute});
}

class FirebaseGarageService implements GarageService {
  final FirebaseDatabase _database = FirebaseDatabase.instanceFor(
    app: Firebase.app(),
    databaseURL: 'https://iot-final-project-c7cba-default-rtdb.europe-west1.firebasedatabase.app',
  );

  @override
  Stream<Object?> watch(String path) =>
      _database.ref(path).onValue.map((event) => event.snapshot.value);

  @override
  Stream<List<SensorSample>> watchSensorHistory() =>
      _database.ref('history/samples').onValue.map((event) {
        final value = event.snapshot.value;
        final Iterable<Object?> values = value is Map ? value.values : value is List ? value : const [];
        final cutoff = DateTime.now().subtract(const Duration(hours: 2));
        final samples = values.map(SensorSample.fromValue).whereType<SensorSample>()
            .where((sample) => sample.time.isAfter(cutoff)).toList();
        samples.sort((a, b) => a.time.compareTo(b.time));
        return samples;
      });

  @override
  Stream<Map<String, Object>?> watchLightSchedule() =>
      _database.ref('schedules/lights').onValue.map((event) {
        final value = event.snapshot.value;
        if (value is! Map || value['enabled'] is! bool ||
            value['startMinute'] is! int || value['endMinute'] is! int) return null;
        return {'enabled': value['enabled'] as bool,
          'startMinute': value['startMinute'] as int, 'endMinute': value['endMinute'] as int};
      });

  @override
  Future<void> saveLightSchedule({required bool enabled, required int startMinute, required int endMinute}) async {
    if (!AuthService.instance.isAdmin) throw const PermissionDeniedException();
    if (startMinute < 0 || startMinute >= 1440 || endMinute < 0 || endMinute >= 1440 || startMinute == endMinute) {
      throw ArgumentError('Choose different valid start and end times.');
    }
    final connected = await _database.ref('.info/connected').onValue.first.timeout(const Duration(seconds: 5));
    if (connected.snapshot.value != true) throw StateError('The app is offline.');
    await _database.ref('schedules/lights').set({
      'enabled': enabled, 'startMinute': startMinute, 'endMinute': endMinute,
    });
  }

  @override
  Future<void> write(String path, Object value) async {
    if (!AuthService.instance.isAdmin) throw const PermissionDeniedException();
    final connected = await _database.ref('.info/connected').onValue.first
        .timeout(const Duration(seconds: 5));
    if (connected.snapshot.value != true) throw StateError('The app is offline.');
    if (path == 'devices/lighting_module/commands/light' && value is bool) {
      await _database.ref(path).set(value);
      return;
    }
    if (path == 'devices/gate_module/settings/detectDistance' && value is num && value >= 3 && value <= 100) {
      await _database.ref(path).set(value);
      return;
    }
    if (path == 'devices/temperature_module/settings/thresholdC' && value is num && value >= 30 && value <= 100) {
      await _database.ref(path).set(value);
      return;
    }
    if (path == 'devices/gate_module/commands/manualRequest' && (value == 'OPEN' || value == 'CLOSE')) {
      final ref = _database.ref(path);
      final id = ref.push().key;
      if (id == null) throw StateError('Could not create a request.');
      final offset = await _database.ref('.info/serverTimeOffset').onValue.first
          .timeout(const Duration(seconds: 5));
      if (offset.snapshot.value is! num) throw StateError('Server time is unavailable.');
      final now = DateTime.now().millisecondsSinceEpoch + (offset.snapshot.value as num).toInt();
      await ref.set({'id': id, 'action': value, 'expiresAt': now + 12000});
      return;
    }
    throw UnsupportedError('This control is not configured yet.');
  }

  @override
  Stream<List<Reading>> watchHistory() => Stream.value(const []);

  @override
  Stream<List<Schedule>> watchSchedules() => Stream.value(const []);

  @override
  Future<void> saveSchedule(Schedule s) async =>
      throw UnsupportedError('Schedules are not configured yet.');

  @override
  Future<void> deleteSchedule(String id) async =>
      throw UnsupportedError('Schedules are not configured yet.');
}

class FakeGarageService implements GarageService {
  @override
  Stream<List<SensorSample>> watchSensorHistory() => Stream.value(const []);
  @override
  Stream<Map<String, Object>?> watchLightSchedule() => Stream.value(null);
  @override
  Future<void> saveLightSchedule({required bool enabled, required int startMinute, required int endMinute}) async =>
      throw UnsupportedError('Schedule simulation is not available.');
  void _requireAdmin() {
    if (!AuthService.instance.isAdmin) throw const PermissionDeniedException();
  }
  // Same JSON tree we will use in Firebase
  final Map<String, dynamic> _seed = {
    'devices': {
      'slots_module': {
        'sensors': {'slot1': false, 'slot2': true, 'slot3': false},
        'status': {'lastSeen': 0},
      },
      'gate_module': {
        'sensors': {'distance': 120},
        'commands': {'gate': 'CLOSE'},
        'settings': {'autoMode': true, 'detectDistance': 30},
        'status': {'lastSeen': 0},
      },
      'safety_module': {
        'sensors': {'smoke': 150, 'fireAlert': false},
        'commands': {'buzzer': false},
        'settings': {'smokeThreshold': 400},
        'status': {'lastSeen': 0},
      },
      'lighting_module': {
        'commands': {'light': false},
        'settings': {'autoLight': true},
        'status': {'lastSeen': 0},
      },
    }
  };

  // Copy with loose types so any path can be read and written
  late final Map<String, dynamic> _db = _deep(_seed) as Map<String, dynamic>;

  dynamic _deep(dynamic v) => v is Map
      ? <String, dynamic>{
          for (final e in v.entries) e.key as String: _deep(e.value)
        }
      : v;

  final _changes = StreamController<void>.broadcast();
  final _rand = Random();

  final List<Reading> _history = [];
  final Map<String, Schedule> _schedules = {};
  final Map<String, String> _lastRun = {}; // schedule id -> minute it last ran

  FakeGarageService() {
    // Pre-fill 20 past readings so the charts aren't empty at startup
    final now = DateTime.now();
    for (var i = 20; i > 0; i--) {
      _history.add(Reading(
        time: now.subtract(Duration(seconds: i * 3)),
        smoke: 100 + _rand.nextInt(250).toDouble(),
        distance: 10 + _rand.nextInt(140).toDouble(),
        freeSlots: 1 + _rand.nextInt(3),
      ));
    }
    // Two example schedules
    _schedules['s1'] = const Schedule(
        id: 's1', device: 'light', turnOn: true, hour: 18, minute: 0, enabled: true);
    _schedules['s2'] = const Schedule(
        id: 's2', device: 'light', turnOn: false, hour: 6, minute: 0, enabled: true);

    _tick();
    // Pretend to be the ESP32s: update readings every 3 seconds
    Timer.periodic(const Duration(seconds: 3), (_) => _tick());
  }

  void _tick() {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    for (final m in [
      'slots_module',
      'gate_module',
      'safety_module',
      'lighting_module'
    ]) {
      _set('devices/$m/status/lastSeen', now);
    }
    _set('devices/gate_module/sensors/distance', 10 + _rand.nextInt(140));

    final smoke = 100 + _rand.nextInt(250);
    final threshold =
        _get('devices/safety_module/settings/smokeThreshold') as num;
    _set('devices/safety_module/sensors/smoke', smoke);
    _set('devices/safety_module/sensors/fireAlert', smoke > threshold);

    if (_rand.nextInt(5) == 0) {
      // sometimes a car arrives or leaves
      final slot = 'devices/slots_module/sensors/slot${1 + _rand.nextInt(3)}';
      _set(slot, !(_get(slot) as bool));
    }

    // Save this moment in the history (keep the last 40 points)
    final slots = _get('devices/slots_module/sensors') as Map;
    _history.add(Reading(
      time: DateTime.now(),
      smoke: smoke.toDouble(),
      distance: (_get('devices/gate_module/sensors/distance') as num).toDouble(),
      freeSlots: slots.values.where((v) => v != true).length,
    ));
    if (_history.length > 40) _history.removeAt(0);

    _runSchedules();
    _changes.add(null);
  }

  // Runs any enabled schedule whose time matches the current minute.
  // On real hardware the lighting/gate ESP32 does this using NTP time.
  void _runSchedules() {
    final now = DateTime.now();
    final minuteKey =
        '${now.year}-${now.month}-${now.day}-${now.hour}-${now.minute}';
    for (final s in _schedules.values) {
      if (!s.enabled || s.hour != now.hour || s.minute != now.minute) continue;
      if (_lastRun[s.id] == minuteKey) continue; // already ran this minute
      _lastRun[s.id] = minuteKey;
      if (s.device == 'light') {
        _set('devices/lighting_module/commands/light', s.turnOn);
      } else {
        _set('devices/gate_module/commands/gate', s.turnOn ? 'OPEN' : 'CLOSE');
      }
    }
  }

  dynamic _get(String path) {
    dynamic node = _db;
    for (final key in path.split('/')) {
      if (node is Map && node.containsKey(key)) {
        node = node[key];
      } else {
        return null;
      }
    }
    return node;
  }

  void _set(String path, Object value) {
    final keys = path.split('/');
    Map node = _db;
    for (final key in keys.take(keys.length - 1)) {
      node = node.putIfAbsent(key, () => <String, dynamic>{}) as Map;
    }
    node[keys.last] = value;
  }

  @override
  Stream<Object?> watch(String path) async* {
    yield _get(path); // current value first
    await for (final _ in _changes.stream) {
      yield _get(path); // then again after every change
    }
  }

  @override
  Future<void> write(String path, Object value) async {
    _requireAdmin();
    _set(path, value);
    _changes.add(null);
  }

  // ---------- History ----------
  @override
  Stream<List<Reading>> watchHistory() async* {
    yield List.of(_history);
    await for (final _ in _changes.stream) {
      yield List.of(_history);
    }
  }

  // ---------- Schedules ----------
  List<Schedule> _sortedSchedules() {
    final list = _schedules.values.toList();
    list.sort((a, b) =>
        (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute));
    return list;
  }

  @override
  Stream<List<Schedule>> watchSchedules() async* {
    yield _sortedSchedules();
    await for (final _ in _changes.stream) {
      yield _sortedSchedules();
    }
  }

  @override
  Future<void> saveSchedule(Schedule s) async {
    _requireAdmin();
    _schedules[s.id] = s;
    _changes.add(null);
  }

  @override
  Future<void> deleteSchedule(String id) async {
    _requireAdmin();
    _schedules.remove(id);
    _changes.add(null);
  }
}

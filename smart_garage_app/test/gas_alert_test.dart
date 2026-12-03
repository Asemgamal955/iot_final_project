import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_garage_app/models/reading.dart';
import 'package:smart_garage_app/models/schedule.dart';
import 'package:smart_garage_app/models/sensor_sample.dart';
import 'package:smart_garage_app/screens/home_screen.dart';
import 'package:smart_garage_app/services/auth_service.dart';
import 'package:smart_garage_app/services/garage_service.dart';

class TestGarageService implements GarageService {
  final gas = StreamController<Object?>.broadcast();
  @override
  Stream<Object?> watch(String path) => path == 'devices/safety_module/sensors/fireAlert'
      ? gas.stream : Stream.value(null);
  @override
  Future<void> write(String path, Object value) async {}
  @override
  Stream<List<Reading>> watchHistory() => Stream.value([]);
  @override
  Stream<List<Schedule>> watchSchedules() => Stream.value([]);
  @override
  Future<void> saveSchedule(Schedule s) async {}
  @override
  Future<void> deleteSchedule(String id) async {}
  @override
  Stream<List<SensorSample>> watchSensorHistory() => Stream.value([]);
  @override
  Stream<Map<String, Object>?> watchLightSchedule() => Stream.value(null);
  @override
  Future<void> saveLightSchedule({required bool enabled, required int startMinute, required int endMinute}) async {}
}

void main() {
  testWidgets('Shows and clears a gas warning from the live sensor stream', (tester) async {
    final garage = TestGarageService();
    var sounds = 0;
    const channel = MethodChannel('smart_garage/alerts');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'playGasAlert') sounds++;
      return null;
    });
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    GarageService.instance = garage;
    AuthService.instance = FakeAuthService();
    addTearDown(() async {
      await garage.gas.close();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    expect(find.text('Gas or smoke detected — check the garage!'), findsNothing);
    garage.gas.add(true);
    await tester.pump();
    expect(find.text('Gas or smoke detected — check the garage!'), findsOneWidget);
    expect(sounds, 1);
    garage.gas.add(false);
    await tester.pump();
    expect(find.text('Gas or smoke detected — check the garage!'), findsNothing);
  });
}

import 'package:flutter/material.dart';
import '../models/sensor_sample.dart';
import '../services/garage_service.dart';
import '../widgets/line_chart.dart';
import '../widgets/section_card.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});
  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  late final Stream<List<SensorSample>> _stream = GarageService.instance.watchSensorHistory();
  String _two(int value) => value.toString().padLeft(2, '0');
  String _date(DateTime value) {
    final t = value.toLocal();
    return '${t.year}-${_two(t.month)}-${_two(t.day)} ${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}';
  }

  Widget _chart(String title, IconData icon, Color color, List<SensorSample> samples,
      double? Function(SensorSample) select, {bool binary = false}) {
    final available = samples.where((s) => select(s) != null).toList();
    final values = available.map((s) => select(s)!).toList();
    return SectionCard(title: title, icon: icon, child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (binary) const Text('0 = No / free   •   1 = Yes / detected'),
        if (values.length < 2) const Text('Waiting for at least two readings')
        else LineChart(values: values, color: color,
            minValue: binary ? 0 : null, maxValue: binary ? 1 : null),
        if (available.isNotEmpty)
          Text('${_date(available.first.time)} → ${_date(available.last.time)}'),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<SensorSample>>(
    stream: _stream,
    builder: (context, snapshot) {
      if (snapshot.hasError) return const Center(child: Text('Could not load sensor history.'));
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final samples = snapshot.data!;
      if (samples.isEmpty) return const Center(child: Padding(
        padding: EdgeInsets.all(24),
        child: Text('No sensor history yet. Upload the latest ESP32 code and keep it connected to Firebase. It records a sample about once a minute.', textAlign: TextAlign.center),
      ));
      double flag(bool value) => value ? 1 : 0;
      return ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Recent sensor readings (up to two hours). Times use this device’s local time.'),
        _chart('Gate distance (cm)', Icons.social_distance, Colors.blue, samples, (s) => s.distance),
        _chart('Temperature (°C)', Icons.thermostat, Colors.red, samples, (s) => s.temperatureC),
        _chart('Parking spot 1', Icons.local_parking, Colors.red, samples, (s) => flag(s.slot1), binary: true),
        _chart('Parking spot 2', Icons.local_parking, Colors.orange, samples, (s) => flag(s.slot2), binary: true),
        _chart('Parking spot 3', Icons.local_parking, Colors.purple, samples, (s) => flag(s.slot3), binary: true),
        _chart('Motion detected', Icons.directions_walk, Colors.teal, samples, (s) => flag(s.motion), binary: true),
        _chart('Gas alert', Icons.cloud, Colors.deepOrange, samples, (s) => flag(s.gas), binary: true),
        SectionCard(title: 'Timestamped readings', icon: Icons.history,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final s in samples.reversed.take(20)) Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('${_date(s.time)}\n'
                'Slots: ${s.slot1 ? "occupied" : "free"}, ${s.slot2 ? "occupied" : "free"}, ${s.slot3 ? "occupied" : "free"} · '
                'Motion: ${s.motion ? "yes" : "no"} · Gas: ${s.gas ? "alert" : "clear"} · '
                'Distance: ${s.distance == null ? "unavailable" : "${s.distance!.toStringAsFixed(1)} cm"} · '
                'Temperature: ${s.temperatureC == null ? "unavailable" : "${s.temperatureC!.toStringAsFixed(1)} °C"} · '
                'Gate: ${s.gateOpen ? "open" : "closed"} · Lights: ${s.lightOn ? "on" : "off"}'),
            ),
          ])),
      ]);
    },
  );
}

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/reading.dart';
import '../services/garage_service.dart';
import '../widgets/line_chart.dart';
import '../widgets/live_value.dart';
import '../widgets/section_card.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});
  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  // Created once so rebuilds don't restart the stream
  late final Stream<List<Reading>> _stream =
      GarageService.instance.watchHistory();

  String _two(int n) => n.toString().padLeft(2, '0');
  String _hms(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}';

  // Min / average / max chips under a chart
  Widget _stats(List<double> v) {
    final avg = v.reduce((a, b) => a + b) / v.length;
    final minV = v.reduce(math.min);
    final maxV = v.reduce(math.max);
    return Wrap(spacing: 8, children: [
      Chip(
          visualDensity: VisualDensity.compact,
          label: Text('Min ${minV.round()}')),
      Chip(
          visualDensity: VisualDensity.compact,
          label: Text('Avg ${avg.toStringAsFixed(1)}')),
      Chip(
          visualDensity: VisualDensity.compact,
          label: Text('Max ${maxV.round()}')),
    ]);
  }

  Widget _row(String a, String b, String c, String d, {bool header = false}) {
    final style = header ? const TextStyle(fontWeight: FontWeight.bold) : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(flex: 3, child: Text(a, style: style)),
        Expanded(flex: 2, child: Text(b, style: style)),
        Expanded(flex: 2, child: Text(c, style: style)),
        Expanded(flex: 2, child: Text(d, style: style)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return StreamBuilder<List<Reading>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return const Center(child: Text('Error loading history'));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snap.data!;
        if (data.isEmpty) {
          return const Center(child: Text('No history yet'));
        }

        final smoke = data.map((r) => r.smoke).toList();
        final distance = data.map((r) => r.distance).toList();
        final free = data.map((r) => r.freeSlots.toDouble()).toList();

        return ListView(padding: const EdgeInsets.all(16), children: [
          SectionCard(
            title: 'Smoke level (dashed = alarm threshold)',
            icon: Icons.cloud,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // The threshold line comes live from the settings
              LiveValue(
                path: 'devices/safety_module/settings/smokeThreshold',
                builder: (t) => LineChart(
                  values: smoke,
                  color: Colors.deepOrange,
                  threshold: (t as num).toDouble(),
                ),
              ),
              const SizedBox(height: 8),
              _stats(smoke),
            ]),
          ),
          SectionCard(
            title: 'Incoming car distance (cm)',
            icon: Icons.social_distance,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              LineChart(values: distance, color: cs.primary),
              const SizedBox(height: 8),
              _stats(distance),
            ]),
          ),
          SectionCard(
            title: 'Free parking slots',
            icon: Icons.local_parking,
            child: LineChart(values: free, color: Colors.teal, height: 100),
          ),
          SectionCard(
            title: 'Recent readings',
            icon: Icons.history,
            child: Column(children: [
              _row('Time', 'Smoke', 'Dist.', 'Free', header: true),
              const Divider(height: 8),
              // Newest first, last 8 readings
              for (final r in data.reversed.take(8))
                _row(_hms(r.time), r.smoke.round().toString(),
                    '${r.distance.round()} cm', '${r.freeSlots}/3'),
            ]),
          ),
        ]);
      },
    );
  }
}
import 'package:flutter/material.dart';
import '../models/schedule.dart';
import '../services/garage_service.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});
  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  final _service = GarageService.instance;
  late final Stream<List<Schedule>> _stream = _service.watchSchedules();

  Future<void> _add() async {
    final result = await showDialog<Schedule>(
      context: context,
      builder: (_) => const _AddScheduleDialog(),
    );
    if (result != null) await _service.saveSchedule(result);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('Add schedule'),
      ),
      body: StreamBuilder<List<Schedule>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Error loading schedules'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final list = snap.data!;
          if (list.isEmpty) {
            return const Center(child: Text('No schedules yet. Tap "Add schedule".'));
          }
          return ListView(
            // extra bottom space so the button never covers the last card
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            children: [
              for (final s in list)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Icon(s.device == 'light'
                          ? Icons.lightbulb
                          : Icons.door_sliding),
                    ),
                    title: Text(s.timeText,
                        style: text.titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    subtitle: Text(s.label),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Switch(
                        value: s.enabled,
                        onChanged: (v) =>
                            _service.saveSchedule(s.copyWith(enabled: v)),
                      ),
                      IconButton(
                        tooltip: 'Delete',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _service.deleteSchedule(s.id),
                      ),
                    ]),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _AddScheduleDialog extends StatefulWidget {
  const _AddScheduleDialog();
  @override
  State<_AddScheduleDialog> createState() => _AddScheduleDialogState();
}

class _AddScheduleDialogState extends State<_AddScheduleDialog> {
  String _device = 'light';
  bool _turnOn = true;
  TimeOfDay _time = const TimeOfDay(hour: 18, minute: 0);

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: _time);
    if (t != null) setState(() => _time = t);
  }

  @override
  Widget build(BuildContext context) {
    final isLight = _device == 'light';
    return AlertDialog(
      title: const Text('New schedule'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Device'),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'light', label: Text('Lights')),
              ButtonSegment(value: 'gate', label: Text('Gate')),
            ],
            selected: {_device},
            onSelectionChanged: (s) => setState(() => _device = s.first),
          ),
          const SizedBox(height: 16),
          const Text('Action'),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: true, label: Text(isLight ? 'ON' : 'Open')),
              ButtonSegment(value: false, label: Text(isLight ? 'OFF' : 'Close')),
            ],
            selected: {_turnOn},
            onSelectionChanged: (s) => setState(() => _turnOn = s.first),
          ),
          const SizedBox(height: 16),
          const Text('Time'),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.access_time),
            label: Text(_time.format(context)),
            onPressed: _pickTime,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            Schedule(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              device: _device,
              turnOn: _turnOn,
              hour: _time.hour,
              minute: _time.minute,
              enabled: true,
            ),
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
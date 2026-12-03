import 'package:flutter/material.dart';
import '../services/garage_service.dart';
import '../widgets/section_card.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});
  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  late final _stream = GarageService.instance.watchLightSchedule();
  bool? _enabled;
  int? _start, _end;
  bool _editing = false, _saving = false;

  Future<void> _pick(bool start) async {
    final minute = start ? _start! : _end!;
    final picked = await showTimePicker(context: context,
        initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60));
    if (picked == null || !mounted) return;
    setState(() {
      _editing = true;
      if (start) { _start = picked.hour * 60 + picked.minute; }
      else { _end = picked.hour * 60 + picked.minute; }
    });
  }

  Future<void> _save() async {
    if (_start == _end) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Choose different on and off times.')));
      return;
    }
    setState(() => _saving = true);
    try {
      await GarageService.instance.saveLightSchedule(enabled: _enabled!, startMinute: _start!, endMinute: _end!);
      if (!mounted) return;
      setState(() => _editing = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Schedule saved. The ESP32 will apply it after syncing.')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not save schedule. Check the connection and admin access.')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<Map<String, Object>?>(
    stream: _stream,
    builder: (context, snapshot) {
      if (snapshot.hasError) return const Center(child: Text('Could not load the light schedule.'));
      if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
      if (!_editing) {
        _enabled = snapshot.data?['enabled'] as bool? ?? false;
        _start = snapshot.data?['startMinute'] as int? ?? 18 * 60;
        _end = snapshot.data?['endMinute'] as int? ?? 6 * 60;
      }
      String formatted(int minute) => TimeOfDay(hour: minute ~/ 60, minute: minute % 60).format(context);
      return ListView(padding: const EdgeInsets.all(16), children: [
        SectionCard(title: 'Daily light schedule', icon: Icons.schedule,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Times use Cairo time. Motion can still turn the lights on outside the scheduled hours.'),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Enable schedule'),
              value: _enabled!, onChanged: _saving ? null : (value) => setState(() { _editing = true; _enabled = value; })),
            ListTile(contentPadding: EdgeInsets.zero, title: const Text('Turn on'),
              trailing: TextButton(onPressed: _saving ? null : () => _pick(true), child: Text(formatted(_start!)))),
            ListTile(contentPadding: EdgeInsets.zero, title: const Text('Turn off'),
              trailing: TextButton(onPressed: _saving ? null : () => _pick(false), child: Text(formatted(_end!)))),
            const Text('An off time earlier than the on time means the schedule continues overnight.'),
            const SizedBox(height: 12),
            FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving…' : 'Save schedule')),
          ])),
      ]);
    },
  );
}

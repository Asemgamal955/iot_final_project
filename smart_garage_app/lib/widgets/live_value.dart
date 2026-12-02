import 'package:flutter/material.dart';
import '../services/garage_service.dart';

// Streams one value and handles loading / error / empty states
class LiveValue extends StatefulWidget {
  final String path;
  final Widget Function(Object value) builder;
  const LiveValue({super.key, required this.path, required this.builder});

  @override
  State<LiveValue> createState() => _LiveValueState();
}

class _LiveValueState extends State<LiveValue> {
  // Created once, so rebuilds don't restart the stream
  late final Stream<Object?> _stream =
      GarageService.instance.watch(widget.path);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Object?>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) return const Text('Error loading data');
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2));
        }
        if (snap.data == null) return const Text('No data');
        return widget.builder(snap.data!);
      },
    );
  }
}
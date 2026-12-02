import 'package:flutter/material.dart';

// Current theme mode; changing .value rebuilds the whole app
final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.system);

ThemeData _build(Brightness brightness) => ThemeData(
      colorSchemeSeed: Colors.indigo,
      brightness: brightness,
      useMaterial3: true,
    );

final ThemeData lightTheme = _build(Brightness.light);
final ThemeData darkTheme = _build(Brightness.dark);
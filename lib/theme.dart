import 'package:flutter/material.dart';

/// ARENA visual system: a dark "measurement instrument" register. Cool slate
/// substrate, signal-cyan for chrome and the network idea, warm amber for
/// pressure (fragmentation, host bits). Owner tiles draw from a separate, evenly
/// spaced hue wheel so adjacent departments never blur together.
class Palette {
  static const Color base = Color(0xFF0A0F13);
  static const Color surface = Color(0xFF111A21);
  static const Color surfaceHigh = Color(0xFF18242C);
  static const Color line = Color(0xFF223139);

  static const Color ink = Color(0xFFE9F0F4);
  static const Color inkDim = Color(0xFF8DA1AD);
  static const Color inkFaint = Color(0xFF566B77);

  static const Color signal = Color(0xFF35E0D0); // cyan accent
  static const Color signalDim = Color(0xFF143F3C);
  static const Color warn = Color(0xFFF2B45C); // amber pressure
  static const Color danger = Color(0xFFFF6B6B);

  static const Color free = Color(0xFF0E1519); // unallocated space in the map

  /// Distinct, dark-friendly tile colors for allocation owners. Chosen around
  /// the wheel with steady chroma so they read as siblings, not a clown car.
  static const List<Color> owners = [
    Color(0xFF5AB0FF), // azure
    Color(0xFF7BE08A), // green
    Color(0xFFF2B45C), // amber
    Color(0xFFC58CF0), // violet
    Color(0xFFFF8FA3), // rose
    Color(0xFF35E0D0), // cyan
    Color(0xFFE0C84A), // gold
    Color(0xFF6FD0E0), // sky
  ];
}

/// Monospace stack with broad platform coverage, no asset download required.
const List<String> kMono = [
  'JetBrains Mono',
  'SF Mono',
  'Menlo',
  'Consolas',
  'DejaVu Sans Mono',
  'monospace',
];

const TextStyle kMonoStyle = TextStyle(
  fontFamily: 'monospace',
  fontFamilyFallback: kMono,
  fontFeatures: [FontFeature.tabularFigures()],
);

ThemeData buildTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: Palette.base,
    colorScheme: const ColorScheme.dark(
      surface: Palette.surface,
      primary: Palette.signal,
      secondary: Palette.warn,
      error: Palette.danger,
    ),
    sliderTheme: base.sliderTheme.copyWith(
      activeTrackColor: Palette.signal,
      inactiveTrackColor: Palette.line,
      thumbColor: Palette.signal,
      overlayColor: Palette.signal.withValues(alpha: 0.15),
      trackHeight: 3,
    ),
    textTheme: base.textTheme.apply(
      bodyColor: Palette.ink,
      displayColor: Palette.ink,
    ),
  );
}

/// Group a large integer with thin spaces: 16777214 -> "16 777 214".
String grouped(int n) {
  final s = n.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(' ');
    buf.write(s[i]);
  }
  return buf.toString();
}

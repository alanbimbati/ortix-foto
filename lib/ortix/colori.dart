import 'package:material_ui/material_ui.dart';

/// Colori comuni delle app Ortix (`stile-ortix/colori.json`). I livelli di superficie seguono quelli che
/// usa Aves: in chiaro lo sfondo è `surface`, in scuro è `surfaceContainer`.
ColorScheme coloriOrtix(ColorScheme base) => base.brightness == Brightness.light
    ? base.copyWith(
        primary: const Color(0xFF2E7D23),
        onPrimary: const Color(0xFFFFFFFF),
        primaryContainer: const Color(0xFFC9EDB2),
        onPrimaryContainer: const Color(0xFF0F2E0A),
        secondary: const Color(0xFF4B6344),
        onSecondary: const Color(0xFFFFFFFF),
        secondaryContainer: const Color(0xFFDDEBD5),
        onSecondaryContainer: const Color(0xFF132010),
        surface: const Color(0xFFF8FBF5),
        onSurface: const Color(0xFF18181B),
        onSurfaceVariant: const Color(0xFF43493F),
        surfaceContainerLowest: const Color(0xFFFFFFFF),
        surfaceContainerLow: const Color(0xFFFFFFFF),
        surfaceContainer: const Color(0xFFFFFFFF),
        surfaceContainerHigh: const Color(0xFFE6ECE1),
        surfaceContainerHighest: const Color(0xFFE6ECE1),
        outline: const Color(0xFF72796E),
        outlineVariant: const Color(0xFFC3C9BD),
        error: const Color(0xFFBA1A1A),
        onError: const Color(0xFFFFFFFF),
      )
    : base.copyWith(
        primary: const Color(0xFF8FD86E),
        onPrimary: const Color(0xFF0B2A06),
        primaryContainer: const Color(0xFF1C5216),
        onPrimaryContainer: const Color(0xFFC9EDB2),
        secondary: const Color(0xFFB4CCA8),
        onSecondary: const Color(0xFF20351A),
        secondaryContainer: const Color(0xFF364B2F),
        onSecondaryContainer: const Color(0xFFDDEBD5),
        surface: const Color(0xFF18181B),
        onSurface: const Color(0xFFECEFEA),
        onSurfaceVariant: const Color(0xFFC3C9BD),
        surfaceContainerLowest: const Color(0xFF111113),
        surfaceContainerLow: const Color(0xFF18181B),
        surfaceContainer: const Color(0xFF111113),
        surfaceContainerHigh: const Color(0xFF18181B),
        surfaceContainerHighest: const Color(0xFF2A2C2B),
        outline: const Color(0xFF8C9388),
        outlineVariant: const Color(0xFF43493F),
        error: const Color(0xFFFFB4AB),
        onError: const Color(0xFF690005),
      );

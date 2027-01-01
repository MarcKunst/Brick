import 'package:flutter/services.dart';

import 'ui.dart';

const ink = Color(0xFF14202B);

const brickColors = [
  Color(0xFFFF8A6E), // koraal
  Color(0xFFFFC233), // mango
  Color(0xFFC3E24A), // limoen
  Color(0xFF4FD8B0), // mint
  Color(0xFF6DBBFF), // lucht
  Color(0xFFB7A0FF), // violet
  Color(0xFFFF9CCB), // roze
];
const brickColorNames = [
  'koraal',
  'mango',
  'limoen',
  'mint',
  'lucht',
  'violet',
  'roze',
];

ThemeData brickTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final text = dark ? const Color(0xFFEEF3F6) : ink;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF6DBBFF),
    brightness: brightness,
  ).copyWith(
    primary: text,
    onPrimary: dark ? ink : Colors.white,
    surface: dark ? const Color(0xFF0E151C) : const Color(0xFFF1F5F7),
    onSurface: text,
    onSurfaceVariant: dark ? const Color(0xFF9AA8B4) : const Color(0xFF5B6975),
    // Kaarten en panelen.
    surfaceContainer: dark ? const Color(0xFF1A242E) : Colors.white,
    surfaceContainerHigh: dark ? const Color(0xFF1A242E) : Colors.white,
    surfaceContainerLow: dark ? const Color(0xFF141D26) : Colors.white,
    // Lege stenen en lijnen.
    outlineVariant: dark ? const Color(0xFF2B3845) : const Color(0xFFDDE4E9),
    secondaryContainer:
        dark ? const Color(0xFF2B3845) : const Color(0xFFDDE4E9),
    onSecondaryContainer: text,
  );
  final base = ThemeData(colorScheme: scheme, fontFamily: 'Instrument');
  TextStyle display(double size) => TextStyle(
        fontFamily: 'Bricolage',
        fontWeight: FontWeight.w800,
        fontSize: size,
        height: 1.1,
        letterSpacing: -0.3,
        color: text,
      );
  TextStyle body(double size, FontWeight weight, Color color) => TextStyle(
        fontFamily: 'Instrument',
        fontWeight: weight,
        fontSize: size,
        height: 1.3,
        color: color,
      );
  return base.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    textTheme: base.textTheme.copyWith(
      headlineLarge: display(34),
      headlineSmall: display(24),
      titleLarge: display(20),
      titleMedium: body(17, FontWeight.w600, text),
      bodyLarge: body(16, FontWeight.w400, text),
      bodyMedium: body(15.5, FontWeight.w400, text),
      bodySmall: body(14, FontWeight.w400, scheme.onSurfaceVariant),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: text,
      titleTextStyle: display(20),
      systemOverlayStyle:
          dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: text,
      foregroundColor: scheme.onPrimary,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
            fontFamily: 'Instrument',
            fontSize: 16,
            fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        textStyle: const TextStyle(
            fontFamily: 'Instrument',
            fontSize: 15.5,
            fontWeight: FontWeight.w600),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    dividerTheme:
        DividerThemeData(color: scheme.outlineVariant, space: 1, thickness: 1),
  );
}

/// Scherm of paneel in de kleur van de taak is altijd licht, ook in donkere modus.
class LightPanel extends StatelessWidget {
  const LightPanel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Theme(data: brickTheme(Brightness.light), child: child);
}

Future<T?> showBrickSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20,
            20 + MediaQuery.viewInsetsOf(context).bottom + MediaQuery.viewPaddingOf(context).bottom),
        child: SingleChildScrollView(child: builder(context)),
      ),
    );

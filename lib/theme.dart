import 'package:flutter/services.dart';

import 'ui.dart';

const ink = Color(0xFF2A211C);

const brickColors = [
  Color(0xFFE8896A), // terracotta
  Color(0xFFE9B45A), // oker
  Color(0xFFC7C377), // olijf
  Color(0xFF93BFA0), // salie
  Color(0xFF8FB3C9), // lucht
  Color(0xFFB5A1CE), // lavendel
  Color(0xFFDE9AA6), // roze
];
const brickColorNames = [
  'terracotta',
  'oker',
  'olijf',
  'salie',
  'lucht',
  'lavendel',
  'roze',
];

ThemeData brickTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final text = dark ? const Color(0xFFF5EEE7) : ink;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF8FB3C9),
    brightness: brightness,
  ).copyWith(
    primary: text,
    onPrimary: dark ? ink : Colors.white,
    surface: dark ? const Color(0xFF17120F) : const Color(0xFFF6F0E8),
    onSurface: text,
    onSurfaceVariant: dark ? const Color(0xFFB3A599) : const Color(0xFF75665B),
    // Kaarten en panelen.
    surfaceContainer: dark ? const Color(0xFF251E19) : const Color(0xFFFFFDFA),
    surfaceContainerHigh: dark ? const Color(0xFF251E19) : const Color(0xFFFFFDFA),
    surfaceContainerLow: dark ? const Color(0xFF1F1915) : const Color(0xFFFFFDFA),
    // Lege stenen en lijnen.
    outlineVariant: dark ? const Color(0xFF3A2F28) : const Color(0xFFE7DCD0),
    secondaryContainer:
        dark ? const Color(0xFF3A2F28) : const Color(0xFFE7DCD0),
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

import 'ui.dart';

/// De dag als muur: elke taak een steen, van onderen op gelegd in halfsteensverband.
class Wall extends StatelessWidget {
  const Wall({super.key, required this.colors, required this.total});

  /// Kleuren van de gelegde stenen.
  final List<Color> colors;
  final int total;

  @override
  Widget build(BuildContext context) {
    final courses = <Widget>[];
    var index = 0;
    while (index < total) {
      final odd = courses.length.isOdd;
      // Hele rij is acht halve stenen breed. Oneven lagen beginnen met een halve.
      final pattern = total <= 4
          ? List.filled(total, 2)
          : odd
              ? const [1, 2, 2, 2, 1]
              : const [2, 2, 2, 2];
      var used = 0;
      final row = <Widget>[];
      for (final flex in pattern) {
        if (index >= total) break;
        row.add(Expanded(flex: flex, child: _brick(context, index)));
        used += flex;
        index++;
      }
      final full = pattern.fold(0, (a, b) => a + b);
      if (used < full) row.add(Spacer(flex: full - used));
      courses.add(Row(children: row));
    }
    return Semantics(
      label: '${colors.length} van $total klaar',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: courses.reversed.toList(),
      ),
    );
  }

  Widget _brick(BuildContext context, int i) {
    final laid = i < colors.length;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: SizedBox(
        height: 16,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.outlineVariant,
            borderRadius: BorderRadius.circular(5),
          ),
          child: AnimatedSlide(
            offset: Offset(0, laid ? 0 : -1.4),
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOutBack,
            child: AnimatedOpacity(
              opacity: laid ? 1 : 0,
              duration: const Duration(milliseconds: 160),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: laid ? colors[i] : null,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Klein muurtje van drie lagen voor de weekstrook.
class MiniWall extends StatelessWidget {
  const MiniWall({super.key, required this.progress});

  /// Null als er die dag niets is.
  final double? progress;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: const Size(26, 22),
        painter: _MiniWallPainter(
          progress,
          const Color(0xFFFF8A6E),
          Theme.of(context).colorScheme.outlineVariant,
        ),
      );
}

class _MiniWallPainter extends CustomPainter {
  _MiniWallPainter(this.progress, this.on, this.off);
  final double? progress;
  final Color on, off;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 2.0;
    final h = (size.height - 2 * gap) / 3;
    final p = progress;
    final bricks = <Rect>[
      Rect.fromLTWH(0, 2 * (h + gap), size.width * .58, h),
      Rect.fromLTWH(size.width * .58 + gap, 2 * (h + gap),
          size.width * .42 - gap, h),
      Rect.fromLTWH(0, h + gap, size.width * .36, h),
      Rect.fromLTWH(
          size.width * .36 + gap, h + gap, size.width * .64 - gap, h),
      Rect.fromLTWH(0, 0, size.width * .58, h),
      Rect.fromLTWH(size.width * .58 + gap, 0, size.width * .42 - gap, h),
    ];
    // Afronden naar beneden: pas helemaal vol als alles klaar is.
    final filled = p == null ? 0 : (p * bricks.length + 1e-9).floor();
    for (final (i, r) in bricks.indexed) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(2)),
        Paint()
          ..color = i < filled
              ? on
              : off.withValues(alpha: p == null ? .45 : 1),
      );
    }
  }

  @override
  bool shouldRepaint(_MiniWallPainter old) =>
      old.progress != progress || old.off != off;
}

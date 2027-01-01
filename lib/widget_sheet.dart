import 'store.dart';
import 'theme.dart';
import 'ui.dart';

Future<void> showWidgetSheet(BuildContext context) =>
    showBrickSheet<void>(context, (_) => _WidgetSheet(page: context));

class _WidgetSheet extends StatelessWidget {
  const _WidgetSheet({required this.page});

  /// Het scherm eronder, voor een melding na het sluiten van dit paneel.
  final BuildContext page;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Widget', style: text.titleLarge),
        const SizedBox(height: 8),
        Text('Kies de kleuren. Je startscherm verandert meteen mee.',
            style: text.bodyMedium),
        const SizedBox(height: 16),
        SegmentedButton<String>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          segments: const [
            ButtonSegment(value: 'dark', label: Text('Donker')),
            ButtonSegment(value: 'light', label: Text('Licht')),
            ButtonSegment(value: 'system', label: Text('Als telefoon')),
          ],
          selected: {store.widgetTheme},
          onSelectionChanged: (s) {
            store.widgetTheme = s.first;
            store.changed();
          },
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(page);
            Navigator.pop(context);
            if (!await store.addWidget()) {
              messenger.showSnackBar(const SnackBar(
                  content: Text(
                      'Houd je startscherm ingedrukt, kies Widgets en zoek Brick')));
            }
          },
          child: const Text('Op startscherm zetten'),
        ),
      ],
    );
  }
}

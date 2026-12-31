import 'dates.dart';
import 'edit.dart';
import 'home.dart';
import 'model.dart';
import 'store.dart';
import 'theme.dart';
import 'ui.dart';

Future<void> showDetail(BuildContext context, Task task, DateTime day) =>
    showBrickSheet<void>(
        context, (_) => _Detail(id: task.id, day: day, page: context));

class _Detail extends StatelessWidget {
  const _Detail({required this.id, required this.day, required this.page});
  final String id;
  final DateTime day;

  /// Het scherm eronder, om na het sluiten van dit paneel verder te gaan.
  final BuildContext page;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final task = store.tasks.where((t) => t.id == id).firstOrNull;
    if (task == null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    final log = task.on(day);
    final loggable = !day.isAfter(store.today);

    void act(VoidCallback action, {bool close = false}) {
      action();
      store.changed();
      if (close) Navigator.pop(context);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [
          Container(
            width: 60,
            height: 60,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: brickColors[task.color],
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(task.emoji, style: const TextStyle(fontSize: 32)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.title, style: text.titleLarge),
                const SizedBox(height: 3),
                Text(
                  [
                    if (task.repeat == Repeat.none)
                      relativeDate(day, store.today)
                    else
                      task.repeatText,
                    if (task.time != null) 'om ${task.time}',
                  ].join(', '),
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Bewerken',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () {
              Navigator.pop(context);
              openEditor(page, task.copy());
            },
          ),
          IconButton(
            tooltip: 'Verwijderen',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _delete(context, store, task),
          ),
        ]),
        if (task.hasGoal) ...[
          const SizedBox(height: 18),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton.filledTonal(
              tooltip: 'Eentje minder',
              icon: const Icon(Icons.remove_rounded),
              onPressed: loggable && log.count > 0
                  ? () => act(() => task.setCount(day, log.count - 1))
                  : null,
            ),
            SizedBox(
              width: 170,
              child: Text(
                '${log.count}/${task.goal} ${task.unit}'.trim(),
                textAlign: TextAlign.center,
                style: text.headlineSmall,
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'Eentje meer',
              icon: const Icon(Icons.add_rounded),
              onPressed: loggable
                  ? () => act(() => task.setCount(day, log.count + 1))
                  : null,
            ),
          ]),
        ],
        if (task.subs.isNotEmpty) const SizedBox(height: 10),
        for (final s in task.subs)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(s.title, style: text.bodyMedium),
            value: log.subs.contains(s.id),
            onChanged: loggable
                ? (_) => act(() => task.toggleSub(day, s.id))
                : null,
          ),
        const SizedBox(height: 18),
        if (!loggable)
          Text('Afvinken kan op de dag zelf',
              textAlign: TextAlign.center, style: text.bodySmall)
        else
          Row(children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(64, 50),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => act(() => task.skip(day), close: true),
                child: Text(log.state == DayState.skipped
                    ? 'Toch doen'
                    : 'Overslaan'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: () => act(
                  () => log.state == DayState.open && task.hasGoal
                      ? task.setCount(day, task.goal)
                      : task.tap(day),
                  close: true,
                ),
                child: Text(
                    log.state == DayState.open ? 'Klaar' : 'Weer openzetten'),
              ),
            ),
          ]),
      ],
    );
  }

  Future<void> _delete(BuildContext context, Store store, Task task) async {
    final sheet = Navigator.of(context);
    if (await confirmDelete(context, store, task)) sheet.pop();
  }
}

/// Geeft true als de taak weg of gestopt is.
Future<bool> confirmDelete(
    BuildContext context, Store store, Task task) async {
  final running = task.repeat != Repeat.none &&
      (task.from ?? task.start).isBefore(store.today);
  final choice = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('"${task.title}" verwijderen?'),
      content: Text(running
          ? 'Stop je ermee, dan blijft wat je al deed staan. Alles wissen haalt ook die dagen weg.'
          : 'Dit kun je niet terugdraaien.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuleren')),
        if (running)
          TextButton(
              onPressed: () => Navigator.pop(context, 'all'),
              child: const Text('Alles wissen')),
        TextButton(
            onPressed: () => Navigator.pop(context, running ? 'stop' : 'all'),
            child: Text(running ? 'Stoppen' : 'Verwijderen')),
      ],
    ),
  );
  if (choice == 'stop') store.stop(task);
  if (choice == 'all') store.remove(task);
  return choice != null;
}

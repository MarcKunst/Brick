import 'dates.dart';
import 'detail.dart';
import 'edit.dart';
import 'model.dart';
import 'store.dart';
import 'theme.dart';
import 'ui.dart';

/// Alles wat loopt, om te bewerken en op volgorde te slepen.
class Manage extends StatelessWidget {
  const Manage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final tasks = store.active;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Alle taken')),
      body: tasks.isEmpty
          ? Center(child: Text('Nog geen taken', style: text.bodyMedium))
          : ReorderableListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
              header: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                    'Sleep om de volgorde te kiezen. Taken met een tijd staan altijd op tijd.',
                    style: text.bodySmall),
              ),
              buildDefaultDragHandles: false,
              proxyDecorator: (child, _, _) =>
                  Material(type: MaterialType.transparency, child: child),
              itemCount: tasks.length,
              // ignore: deprecated_member_use
              onReorder: (from, to) =>
                  store.reorder(from, to > from ? to - 1 : to),
              itemBuilder: (context, i) {
                final t = tasks[i];
                return Padding(
                  key: ValueKey(t.id),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: brickColors[t.color],
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding: const EdgeInsets.only(left: 16, right: 4),
                      leading:
                          Text(t.emoji, style: const TextStyle(fontSize: 26)),
                      title: Text(t.title,
                          style: text.titleMedium!.copyWith(color: ink)),
                      subtitle: Text(
                        [
                          t.repeat == Repeat.none
                              ? relativeDate(t.start, store.today)
                              : t.repeatText,
                          if (t.time != null) 'om ${t.time}',
                        ].join(', '),
                        style: text.bodySmall!
                            .copyWith(color: ink.withValues(alpha: .78)),
                      ),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: 'Verwijderen: ${t.title}',
                          color: ink,
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () => confirmDelete(context, store, t),
                        ),
                        ReorderableDragStartListener(
                          index: i,
                          child: const Padding(
                            padding: EdgeInsets.all(12),
                            child:
                                Icon(Icons.drag_handle_rounded, color: ink),
                          ),
                        ),
                      ]),
                      onTap: () => openEditor(context, t.copy()),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

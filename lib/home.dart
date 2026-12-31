import 'dart:math' as math;

import 'package:flutter/services.dart';

import 'dates.dart';
import 'detail.dart';
import 'edit.dart';
import 'manage.dart';
import 'model.dart';
import 'store.dart';
import 'theme.dart';
import 'ui.dart';
import 'update.dart';
import 'wall.dart';

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  static const _basePage = 5000;

  final _pages = PageController(initialPage: _basePage);
  DateTime? _day;
  DateTime? _seenToday;
  String _tag = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    updater.checkQuietly();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pages.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final store = StoreScope.of(context);
    // Nieuwe dag: spring naar vandaag.
    if (_seenToday != store.today) _goToday(store);
    store.refresh();
    updater.checkQuietly();
  }

  void _goToday(Store store) {
    setState(() {
      _day = store.today;
      _seenToday = store.today;
    });
    if (_pages.hasClients) _pages.jumpToPage(_basePage);
  }

  Future<void> _add(Store store, DateTime day) async {
    final task = Task(
      id: store.newId(),
      start: day,
      color: store.tasks.length % brickColors.length,
      tag: _tag,
    );
    await openEditor(context, task, isNew: true);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final today = store.today;
    _seenToday ??= today;
    final day = _day ?? today;
    final all = store.tasksOn(day);
    final tags = {for (final t in all) if (t.tag.isNotEmpty) t.tag};
    final tag = tags.contains(_tag) ? _tag : '';
    final shown = [for (final t in all) if (tag.isEmpty || t.tag == tag) t];
    final counted = store.countedOn(day);
    final laid = [
      for (final t in counted)
        if (t.stateOn(day) == DayState.done) brickColors[t.color]
    ];
    final leftovers = day == today ? store.leftovers : const <Task>[];
    final text = Theme.of(context).textTheme;

    // Zonder balk bovenin moet het scherm zelf zeggen welke kleur de statusbalk krijgt.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: Theme.of(context).appBarTheme.systemOverlayStyle!,
      child: Scaffold(
      floatingActionButton: store.loaded
          ? FloatingActionButton(
              tooltip: 'Nieuwe taak',
              onPressed: () => _add(store, day),
              child: const Icon(Icons.add_rounded, size: 30),
            )
          : null,
      body: SafeArea(
        bottom: false,
        child: !store.loaded
            ? const SizedBox.shrink()
            : CustomScrollView(slivers: [
                SliverList.list(children: [
                  const UpdateBanner(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
                    child: Row(children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(relativeDate(day, today),
                                style: text.headlineLarge),
                            const SizedBox(height: 2),
                            Text(longDate(day), style: text.bodySmall),
                          ],
                        ),
                      ),
                      if (day != today)
                        TextButton(
                          onPressed: () => _goToday(store),
                          child: const Text('Naar vandaag'),
                        ),
                      _Streak(store.streak),
                      _Menu(store: store),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    // Twee regels tekst en het muurtje. Android vergroot kleine letters meer
                    // dan grote, dus reken met de echte lettergrootte.
                    height: 44 + 2.7 * MediaQuery.textScalerOf(context).scale(14),
                    child: PageView.builder(
                      controller: _pages,
                      itemBuilder: (context, page) {
                        final monday =
                            addDays(mondayOf(today), (page - _basePage) * 7);
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(children: [
                            for (var i = 0; i < 7; i++)
                              Expanded(
                                child: _DayButton(
                                  day: addDays(monday, i),
                                  selected: addDays(monday, i) == day,
                                  isToday: addDays(monday, i) == today,
                                  progress: store.progress(addDays(monday, i)),
                                  onTap: () => setState(
                                      () => _day = addDays(monday, i)),
                                ),
                              ),
                          ]),
                        );
                      },
                    ),
                  ),
                  if (counted.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                      child: Wall(colors: laid, total: counted.length),
                    ),
                  if (all.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                      child: Text(
                        counted.isEmpty
                            ? 'Alles overgeslagen'
                            : laid.length == counted.length
                                ? 'De muur staat. Alles klaar!'
                                : '${laid.length} van ${counted.length} klaar',
                        style: text.bodySmall,
                      ),
                    ),
                  if (tags.isNotEmpty) _tagBar(tags, tag),
                  const SizedBox(height: 14),
                  if (leftovers.isNotEmpty) _leftovers(store, leftovers),
                  if (all.isEmpty) _Empty(store: store, day: day),
                ]),
                SliverReorderableList(
                  itemCount: shown.length,
                  onReorderStart: (_) => HapticFeedback.mediumImpact(),
                  onReorderItem: (from, to) => store.move(shown, from, to),
                  proxyDecorator: (child, _, animation) => ScaleTransition(
                    scale: animation.drive(Tween<double>(begin: 1, end: 1.03)),
                    child: Material(
                        type: MaterialType.transparency, child: child),
                  ),
                  itemBuilder: (context, i) =>
                      ReorderableDelayedDragStartListener(
                    key: ValueKey(shown[i].id),
                    index: i,
                    child: TaskCard(task: shown[i], day: day),
                  ),
                ),
                const SliverPadding(padding: EdgeInsets.only(bottom: 120)),
              ]),
      ),
      ),
    );
  }

  Widget _tagBar(Set<String> tags, String selected) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
        child: Row(children: [
          for (final name in ['', ...tags])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(name.isEmpty ? 'Alles' : name),
                selected: selected == name,
                showCheckmark: false,
                selectedColor: Theme.of(context).colorScheme.primary,
                labelStyle: TextStyle(
                  fontFamily: 'Instrument',
                  fontWeight: FontWeight.w600,
                  color: selected == name
                      ? Theme.of(context).colorScheme.onPrimary
                      : Theme.of(context).colorScheme.onSurface,
                ),
                backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                side: BorderSide.none,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                onSelected: (_) => setState(() => _tag = name),
              ),
            ),
        ]),
      );

  Widget _leftovers(Store store, List<Task> list) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Row(children: [
          Expanded(
            child: Text(
              list.length == 1
                  ? '"${list.first.title}" is blijven liggen'
                  : '${list.length} losse taken zijn blijven liggen',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(
            onPressed: store.moveLeftovers,
            child: const Text('Naar vandaag'),
          ),
        ]),
      );
}

class _Streak extends StatelessWidget {
  const _Streak(this.days);
  final int days;

  @override
  Widget build(BuildContext context) => days == 0
      ? const SizedBox.shrink()
      : Semantics(
          label: days == 1 ? '1 dag op rij' : '$days dagen op rij',
          excludeSemantics: true,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.local_fire_department_rounded,
                  size: 20, color: Color(0xFFFF6B45)),
              const SizedBox(width: 4),
              Text('$days', style: Theme.of(context).textTheme.titleLarge),
            ]),
          ),
        );
}

class _Menu extends StatelessWidget {
  const _Menu({required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) => PopupMenuButton<VoidCallback>(
        tooltip: 'Meer',
        onSelected: (run) => run(),
        itemBuilder: (_) => [
          PopupMenuItem(
            value: () => Navigator.push(context,
                MaterialPageRoute<void>(builder: (_) => const Manage())),
            child: const Text('Alle taken'),
          ),
          PopupMenuItem(
            value: () async {
              final messenger = ScaffoldMessenger.of(context);
              if (!await store.addWidget()) {
                messenger.showSnackBar(const SnackBar(
                    content: Text(
                        'Houd je startscherm ingedrukt, kies Widgets en zoek Brick')));
              }
            },
            child: const Text('Widget op startscherm'),
          ),
          PopupMenuItem(
            value: store.openNotificationSettings,
            child: const Text('Meldingen instellen'),
          ),
          PopupMenuItem(
            value: () => showUpdate(context),
            child: const Text('Bijwerken'),
          ),
        ],
      );
}

class _DayButton extends StatelessWidget {
  const _DayButton({
    required this.day,
    required this.selected,
    required this.isToday,
    required this.progress,
    required this.onTap,
  });
  final DateTime day;
  final bool selected, isToday;
  final double? progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final done = progress == null
        ? 'niets gepland'
        : '${(progress! * 100).round()} procent klaar';
    return Semantics(
      button: true,
      selected: selected,
      label: '${longDate(day)}, $done',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            color: selected ? scheme.surfaceContainer : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(weekdayShort[day.weekday - 1],
                  style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 5),
              MiniWall(progress: progress),
              const SizedBox(height: 5),
              Text(
                '${day.day}',
                style: TextStyle(
                  fontFamily: 'Instrument',
                  fontWeight: isToday ? FontWeight.w600 : FontWeight.w400,
                  fontSize: 14,
                  height: 1.2,
                  color: isToday ? scheme.onSurface : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.store, required this.day});
  final Store store;
  final DateTime day;

  static const _ideas = [
    ('🛏️', 'Bed opmaken'),
    ('🪥', 'Tanden poetsen'),
    ('💧', 'Glas water drinken'),
    ('📚', 'Tien minuten lezen'),
    ('🧹', 'Even opruimen'),
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final first = store.tasks.isEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(first ? 'Leg je eerste steen' : 'Niets gepland',
              style: text.headlineSmall),
          const SizedBox(height: 6),
          Text(
            first
                ? 'Begin klein. Kies er een, of maak je eigen taak met de plus.'
                : 'Geniet ervan, of voeg iets toe met de plus.',
            style: text.bodyMedium,
          ),
          if (first) const SizedBox(height: 16),
          if (first)
            for (final (i, (emoji, title)) in _ideas.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: brickColors[i],
                  borderRadius: BorderRadius.circular(16),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: Text(emoji, style: const TextStyle(fontSize: 26)),
                    title: Text(title,
                        style: text.titleMedium!.copyWith(color: ink)),
                    trailing: const Icon(Icons.add_rounded, color: ink),
                    onTap: () => openEditor(
                      context,
                      Task(
                        id: store.newId(),
                        start: day,
                        title: title,
                        emoji: emoji,
                        color: i,
                        repeat: Repeat.daily,
                      ),
                      isNew: true,
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

/// Een toekomstige dag kun je bekijken, maar nog niet afvinken.
bool canLog(BuildContext context, Store store, DateTime day) {
  if (!day.isAfter(store.today)) return true;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
        const SnackBar(content: Text('Afvinken kan op de dag zelf')));
  return false;
}

class TaskCard extends StatelessWidget {
  const TaskCard({super.key, required this.task, required this.day});
  final Task task;
  final DateTime day;

  void _act(BuildContext context, VoidCallback action) {
    final store = StoreScope.of(context);
    if (!canLog(context, store, day)) return;
    HapticFeedback.mediumImpact();
    action();
    store.changed();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final log = task.on(day);
    final state = log.state;
    final open = state == DayState.open;
    final color = brickColors[task.color];
    final background = switch (state) {
      DayState.open => color,
      DayState.done =>
        Color.alphaBlend(color.withValues(alpha: .28), scheme.surfaceContainer),
      DayState.skipped => scheme.surfaceContainer,
    };
    final fg = open ? ink : scheme.onSurfaceVariant;
    final subsDone = task.subs.where((s) => log.subs.contains(s.id)).length;
    final info = [
      task.time ?? 'Wanneer je wilt',
      if (task.hasGoal) '${log.count}/${task.goal} ${task.unit}'.trim(),
      if (task.subs.isNotEmpty) '$subsDone van ${task.subs.length} stappen',
    ].join('  ·  ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Dismissible(
        key: ValueKey('swipe-${task.id}'),
        background: _swipe(context, Icons.check_rounded, 'Klaar', true),
        secondaryBackground:
            _swipe(context, Icons.redo_rounded, 'Overslaan', false),
        confirmDismiss: (direction) async {
          _act(
              context,
              direction == DismissDirection.startToEnd
                  ? () => task.tap(day)
                  : () => task.skip(day));
          return false;
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(18),
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: () => showDetail(context, task, day),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
                child: Row(children: [
                  Opacity(
                    opacity: open ? 1 : .55,
                    child: Text(task.emoji,
                        style: const TextStyle(fontSize: 30, height: 1.2)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium!.copyWith(
                            color: fg,
                            decoration: state == DayState.done
                                ? TextDecoration.lineThrough
                                : null,
                            decorationColor: fg,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          state == DayState.skipped ? 'Overgeslagen' : info,
                          style: theme.textTheme.bodySmall!.copyWith(
                              color: open ? ink.withValues(alpha: .78) : fg),
                        ),
                      ],
                    ),
                  ),
                  _Check(
                    task: task,
                    log: log,
                    color: fg,
                    onTap: () => _act(context, () => task.tap(day)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _swipe(
          BuildContext context, IconData icon, String label, bool left) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          mainAxisAlignment:
              left ? MainAxisAlignment.start : MainAxisAlignment.end,
          children: [
            Icon(icon),
            const SizedBox(width: 6),
            Text(label, style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      );
}

class _Check extends StatelessWidget {
  const _Check({
    required this.task,
    required this.log,
    required this.color,
    required this.onTap,
  });
  final Task task;
  final DayLog log;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = switch (log.state) {
      DayState.open when task.hasGoal => 'Eentje erbij: ${task.title}',
      DayState.open => 'Afvinken: ${task.title}',
      _ => 'Weer openzetten: ${task.title}',
    };
    return Semantics(
      label: label,
      button: true,
      onTap: onTap,
      excludeSemantics: true,
      child: IconButton(
      onPressed: onTap,
      iconSize: 32,
      color: color,
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        transitionBuilder: (child, animation) => ScaleTransition(
          scale: CurvedAnimation(
              parent: animation, curve: Curves.easeOutBack),
          child: child,
        ),
        child: switch (log.state) {
          DayState.done =>
            const Icon(Icons.check_circle_rounded, key: ValueKey('on')),
          DayState.skipped =>
            const Icon(Icons.redo_rounded, key: ValueKey('skip')),
          DayState.open => CustomPaint(
              key: const ValueKey('off'),
              size: const Size.square(32),
              painter: _Ring(color, task.hasGoal ? log.count / task.goal : 1),
            ),
        },
      ),
      ),
    );
  }
}

/// Open cirkel. Bij een doel vult hij zich per keer.
class _Ring extends CustomPainter {
  _Ring(this.color, this.progress);
  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(4);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6;
    if (progress < 1) {
      canvas.drawOval(rect, paint..color = color.withValues(alpha: .28));
    }
    if (progress > 0) {
      canvas.drawArc(rect, -math.pi / 2, progress * 2 * math.pi, false,
          paint..color = color);
    }
  }

  @override
  bool shouldRepaint(_Ring old) =>
      old.color != color || old.progress != progress;
}

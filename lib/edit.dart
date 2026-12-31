import 'dates.dart';
import 'emoji.dart';
import 'model.dart';
import 'repeat.dart';
import 'store.dart';
import 'theme.dart';
import 'ui.dart';

/// [task] is een kopie: pas bij bewaren gaat hij naar de store.
Future<void> openEditor(BuildContext context, Task task,
        {bool isNew = false}) =>
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => LightPanel(child: _Editor(task: task, isNew: isNew)),
      ),
    );

/// Anders komt het toetsenbord na elk paneel weer omhoog.
void dropFocus() => FocusManager.instance.primaryFocus?.unfocus();

class _Editor extends StatefulWidget {
  const _Editor({required this.task, required this.isNew});
  final Task task;
  final bool isNew;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  Task get t => widget.task;
  late final _title = TextEditingController(text: t.title);
  final _newSub = TextEditingController();
  final _newSubFocus = FocusNode();
  late final _before = _snapshot();

  String _snapshot() => '${t.toJson()}';

  @override
  void initState() {
    super.initState();
    _before; // Vastleggen voordat er iets verandert.
  }

  @override
  void dispose() {
    _title.dispose();
    _newSub.dispose();
    _newSubFocus.dispose();
    super.dispose();
  }

  void _save() {
    _addSub();
    t.subs.removeWhere((s) => s.title.trim().isEmpty);
    if (t.title.trim().isEmpty) return;
    t.title = t.title.trim();
    StoreScope.of(context).put(t);
    Navigator.pop(context);
  }

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Wijzigingen weggooien?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Verder bewerken')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Weggooien')),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.pop(context);
  }

  void _addSub() {
    final title = _newSub.text.trim();
    if (title.isEmpty) return;
    setState(() => t.subs.add(Sub(StoreScope.of(context).newId(), title)));
    _newSub.clear();
  }

  @override
  Widget build(BuildContext context) {
    final color = brickColors[t.color];
    final text = Theme.of(context).textTheme;
    final today = StoreScope.of(context).today;
    return PopScope(
      canPop: _snapshot() == _before && _newSub.text.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        color: color,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Sluiten',
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.maybePop(context),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                      minimumSize: const Size(64, 42),
                      disabledBackgroundColor: ink.withValues(alpha: .16),
                      disabledForegroundColor: ink.withValues(alpha: .6)),
                  onPressed: t.title.trim().isEmpty ? null : _save,
                  child: Text(widget.isNew ? 'Toevoegen' : 'Bewaren'),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(
                16, 4, 16, 32 + MediaQuery.viewPaddingOf(context).bottom),
            children: [
              Center(
                child: IconButton(
                  tooltip: 'Emoji kiezen',
                  icon: Text(t.emoji,
                      style: const TextStyle(fontSize: 60, height: 1.15)),
                  onPressed: () async {
                    dropFocus();
                    final e = await pickEmoji(context);
                    if (e != null) setState(() => t.emoji = e);
                  },
                ),
              ),
              TextField(
                controller: _title,
                autofocus: widget.isNew && t.title.isEmpty,
                maxLength: 50,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                style: text.headlineSmall,
                cursorColor: ink,
                decoration: InputDecoration(
                  hintText: 'Wat ga je doen?',
                  hintStyle: text.headlineSmall!
                      .copyWith(color: ink.withValues(alpha: .5)),
                  border: InputBorder.none,
                  counterText: '',
                ),
                onChanged: (v) => setState(() => t.title = v),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final (i, c) in brickColors.indexed)
                    Semantics(
                      button: true,
                      selected: t.color == i,
                      label: 'Kleur ${brickColorNames[i]}',
                      child: InkResponse(
                        onTap: () => setState(() => t.color = i),
                        radius: 26,
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: c,
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(color: Colors.white, width: 3),
                          ),
                          child: t.color == i
                              ? const Icon(Icons.check_rounded, color: ink)
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              _Panel([
                _Row(
                  icon: Icons.event_rounded,
                  label: t.repeat == Repeat.none ? 'Datum' : 'Begint op',
                  value: relativeDate(t.start, today),
                  onTap: _pickStart,
                ),
                _Row(
                  icon: Icons.repeat_rounded,
                  label: 'Herhalen',
                  value: t.repeat == Repeat.none ? 'Uit' : t.repeatText,
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => LightPanel(child: RepeatScreen(task: t)),
                      ),
                    );
                    setState(() {});
                  },
                ),
                _Row(
                  icon: Icons.schedule_rounded,
                  label: 'Tijd',
                  value: t.time ?? 'Wanneer je wilt',
                  onTap: _pickTime,
                  onClear: t.time == null
                      ? null
                      : () => setState(() => t.time = null),
                ),
                _Row(
                  icon: Icons.notifications_none_rounded,
                  label: 'Herinnering',
                  value: _reminderText,
                  onTap: _pickReminder,
                ),
                _Row(
                  icon: Icons.sell_outlined,
                  label: 'Tag',
                  value: t.tag.isEmpty ? 'Geen' : t.tag,
                  onTap: _pickTag,
                ),
                _Row(
                  icon: Icons.track_changes_rounded,
                  label: 'Doel',
                  value: t.hasGoal ? '${t.goal} ${t.unit}'.trim() : 'Uit',
                  onTap: _pickGoal,
                ),
              ]),
              const SizedBox(height: 14),
              _Panel([
                for (final s in t.subs)
                  Padding(
                    key: ValueKey(s.id),
                    padding: const EdgeInsets.only(left: 18, right: 4),
                    child: Row(children: [
                      Expanded(
                        child: TextFormField(
                          initialValue: s.title,
                          style: text.bodyMedium,
                          decoration: const InputDecoration(
                              border: InputBorder.none),
                          onChanged: (v) => setState(() => s.title = v),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Stap weghalen',
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: () => setState(() => t.subs.remove(s)),
                      ),
                    ]),
                  ),
                Padding(
                  padding: const EdgeInsets.only(left: 18, right: 4),
                  child: Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _newSub,
                        focusNode: _newSubFocus,
                        style: text.bodyMedium,
                        decoration: const InputDecoration(
                          hintText: 'Stap toevoegen',
                          border: InputBorder.none,
                        ),
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) {
                          _addSub();
                          _newSubFocus.requestFocus();
                        },
                      ),
                    ),
                    IconButton(
                      tooltip: 'Stap toevoegen',
                      icon: const Icon(Icons.add_rounded),
                      onPressed: _addSub,
                    ),
                  ]),
                ),
              ]),
              const SizedBox(height: 8),
              Text(
                'Een grote taak wordt makkelijker in kleine stappen.',
                textAlign: TextAlign.center,
                style: text.bodySmall!
                    .copyWith(color: ink.withValues(alpha: .75)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickStart() async {
    final today = StoreScope.of(context).today;
    final d = await showDatePicker(
      context: context,
      initialDate: t.start,
      firstDate: t.start.isBefore(today) ? t.start : today,
      lastDate: DateTime(today.year + 5),
    );
    if (d == null) return;
    setState(() {
      t.start = dateOnly(d);
      t.from = null;
      if (t.end != null && t.end!.isBefore(t.start)) t.end = null;
    });
  }

  Future<String?> _clock(String? initial) async {
    final p = initial?.split(':').map(int.parse).toList();
    final picked = await showTimePicker(
      context: context,
      initialTime: p == null
          ? const TimeOfDay(hour: 9, minute: 0)
          : TimeOfDay(hour: p[0], minute: p[1]),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    return picked == null ? null : '${two(picked.hour)}:${two(picked.minute)}';
  }

  Future<void> _pickTime() async {
    final time = await _clock(t.time);
    if (time != null) setState(() => t.time = time);
  }

  String get _reminderText {
    if (t.time == null) return t.remindAt == null ? 'Uit' : 'Om ${t.remindAt}';
    return switch (t.remind) {
      null => 'Uit',
      0 => 'Op tijd',
      60 => '1 uur ervoor',
      final m => '$m min ervoor',
    };
  }

  Future<void> _pickReminder() async {
    if (t.time == null) {
      if (t.remindAt != null) {
        final choice = await _choose('Herinnering', {
          'Uit': 'off',
          'Andere tijd': 'time',
        });
        if (choice == null) return;
        if (choice == 'off') {
          setState(() => t.remindAt = null);
          return;
        }
      }
      final at = await _clock(t.remindAt);
      if (at == null) return;
      setState(() => t.remindAt = at);
    } else {
      final choice = await _choose('Herinnering', {
        'Uit': -1,
        'Op tijd': 0,
        '5 minuten ervoor': 5,
        '10 minuten ervoor': 10,
        '15 minuten ervoor': 15,
        '30 minuten ervoor': 30,
        '1 uur ervoor': 60,
      });
      if (choice == null) return;
      setState(() => t.remind = choice < 0 ? null : choice);
      if (choice < 0) return;
    }
    if (!mounted) return;
    final store = StoreScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (!await store.askNotifications()) {
      messenger.showSnackBar(SnackBar(
        content: const Text('Meldingen staan uit voor Brick'),
        action: SnackBarAction(
            label: 'Aanzetten', onPressed: store.openNotificationSettings),
      ));
    }
  }

  Future<T?> _choose<T>(String title, Map<String, T> options) =>
      showBrickSheet<T>(
        context,
        (context) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            for (final o in options.entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(o.key,
                    style: Theme.of(context).textTheme.bodyMedium),
                onTap: () => Navigator.pop(context, o.value),
              ),
          ],
        ),
      );

  Future<void> _pickTag() async {
    final tags = StoreScope.of(context).tags;
    final tag = await showBrickSheet<String>(
        context, (_) => _TagPicker(tags: tags, current: t.tag));
    if (tag != null) setState(() => t.tag = tag.trim());
  }

  Future<void> _pickGoal() async {
    final goal = await showBrickSheet<(int, String)>(
        context, (_) => _GoalPicker(goal: t.goal, unit: t.unit));
    if (goal == null) return;
    setState(() {
      t.goal = goal.$1;
      t.unit = goal.$2.trim();
    });
  }
}

class _TagPicker extends StatefulWidget {
  const _TagPicker({required this.tags, required this.current});
  final Set<String> tags;
  final String current;

  @override
  State<_TagPicker> createState() => _TagPickerState();
}

class _TagPickerState extends State<_TagPicker> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Tag', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final name in ['', ...widget.tags])
              ChoiceChip(
                label: Text(name.isEmpty ? 'Geen' : name),
                selected: widget.current == name,
                onSelected: (_) => Navigator.pop(context, name),
              ),
          ]),
          const SizedBox(height: 12),
          TextField(
            controller: _name,
            maxLength: 24,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Nieuwe tag'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _name.text.trim().isEmpty
                ? null
                : () => Navigator.pop(context, _name.text),
            child: const Text('Tag maken'),
          ),
        ],
      );
}

class _GoalPicker extends StatefulWidget {
  const _GoalPicker({required this.goal, required this.unit});
  final int goal;
  final String unit;

  @override
  State<_GoalPicker> createState() => _GoalPickerState();
}

class _GoalPickerState extends State<_GoalPicker> {
  late int _goal = widget.goal > 1 ? widget.goal : 2;
  late final _unit = TextEditingController(text: widget.unit);

  @override
  void dispose() {
    _unit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Hoe vaak op een dag?', style: text.titleLarge),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton.filledTonal(
            tooltip: 'Minder',
            icon: const Icon(Icons.remove_rounded),
            onPressed: _goal > 2 ? () => setState(() => _goal--) : null,
          ),
          SizedBox(
            width: 110,
            child: Text('$_goal',
                textAlign: TextAlign.center, style: text.headlineLarge),
          ),
          IconButton.filledTonal(
            tooltip: 'Meer',
            icon: const Icon(Icons.add_rounded),
            onPressed: _goal < 99 ? () => setState(() => _goal++) : null,
          ),
        ]),
        const SizedBox(height: 8),
        TextField(
          controller: _unit,
          maxLength: 16,
          decoration: const InputDecoration(
              labelText: 'Waarvan?', hintText: 'glazen, minuten, keer'),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: TextButton(
              onPressed: () => Navigator.pop(context, (0, '')),
              child: const Text('Geen doel'),
            ),
          ),
          Expanded(
            child: FilledButton(
              onPressed: () => Navigator.pop(context, (_goal, _unit.text)),
              child: const Text('Instellen'),
            ),
          ),
        ]),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (final (i, c) in children.indexed) ...[
            if (i > 0) const Divider(indent: 18, endIndent: 18),
            c,
          ],
        ]),
      );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
  });
  final IconData icon;
  final String label, value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      child: InkWell(
      onTap: () {
        dropFocus();
        onTap();
      },
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, 0, onClear == null ? 14 : 2, 0),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(children: [
            Icon(icon, size: 23, color: ink),
            const SizedBox(width: 14),
            Text(label, style: text.titleMedium!.copyWith(fontSize: 16)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(value,
                  textAlign: TextAlign.end,
                  style: text.bodyMedium!.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ),
            if (onClear != null)
              IconButton(
                tooltip: '$label wissen',
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: onClear,
              )
            else
              const Icon(Icons.chevron_right_rounded, size: 22),
          ]),
        ),
      ),
      ),
    );
  }
}

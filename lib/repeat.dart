import 'dates.dart';
import 'model.dart';
import 'store.dart';
import 'theme.dart';
import 'ui.dart';

class RepeatScreen extends StatefulWidget {
  const RepeatScreen({super.key, required this.task});
  final Task task;

  @override
  State<RepeatScreen> createState() => _RepeatScreenState();
}

class _RepeatScreenState extends State<RepeatScreen> {
  Task get t => widget.task;

  void _setRepeat(Repeat r) => setState(() {
        t.repeat = r;
        t.interval = 1;
        if (r == Repeat.weekly && t.weekdays.isEmpty) {
          t.weekdays = {t.start.weekday};
        }
        if (r == Repeat.none) t.end = null;
      });

  String get _unit => switch (t.repeat) {
        Repeat.daily => t.interval == 1 ? 'dag' : 'dagen',
        Repeat.weekly => t.interval == 1 ? 'week' : 'weken',
        _ => t.interval == 1 ? 'maand' : 'maanden',
      };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final color = brickColors[t.color];
    final on = t.repeat != Repeat.none;
    final today = StoreScope.of(context).today;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 84),
            child: Text(t.repeatText,
                style: text.headlineLarge!.copyWith(fontSize: 32)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Herhalen', style: text.titleMedium),
            value: on,
            activeTrackColor: color,
            activeThumbColor: ink,
            onChanged: (v) => _setRepeat(v ? Repeat.daily : Repeat.none),
          ),
          if (on) ...[
            const Divider(),
            const SizedBox(height: 18),
            SegmentedButton<Repeat>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: color,
                selectedForegroundColor: ink,
                side: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant),
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              segments: const [
                ButtonSegment(value: Repeat.daily, label: Text('Dag')),
                ButtonSegment(value: Repeat.weekly, label: Text('Week')),
                ButtonSegment(value: Repeat.monthly, label: Text('Maand')),
              ],
              selected: {t.repeat},
              onSelectionChanged: (s) => _setRepeat(s.first),
            ),
            if (t.repeat == Repeat.weekly) ...[
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [for (var i = 1; i <= 7; i++) _weekday(i, color)],
              ),
            ],
            const SizedBox(height: 18),
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                Expanded(child: Text('Elke', style: text.titleMedium)),
                IconButton(
                  tooltip: 'Korter interval',
                  icon: const Icon(Icons.remove_rounded),
                  onPressed: t.interval > 1
                      ? () => setState(() => t.interval--)
                      : null,
                ),
                SizedBox(
                  width: 96,
                  child: Text('${t.interval} $_unit',
                      textAlign: TextAlign.center, style: text.titleMedium),
                ),
                IconButton(
                  tooltip: 'Langer interval',
                  icon: const Icon(Icons.add_rounded),
                  onPressed: t.interval < 60
                      ? () => setState(() => t.interval++)
                      : null,
                ),
              ]),
            ),
            const Divider(),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Einddatum', style: text.titleMedium),
              subtitle: t.end == null
                  ? null
                  : Text('Tot en met ${relativeDate(t.end!, today).toLowerCase()}',
                      style: text.bodySmall),
              value: t.end != null,
              activeTrackColor: color,
              activeThumbColor: ink,
              onChanged: (v) async {
                if (!v) {
                  setState(() => t.end = null);
                  return;
                }
                final first = t.start.isBefore(today) ? today : t.start;
                final d = await showDatePicker(
                  context: context,
                  initialDate: addDays(first, 30),
                  firstDate: first,
                  lastDate: DateTime(today.year + 10),
                );
                if (d != null) setState(() => t.end = dateOnly(d));
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _weekday(int day, Color color) {
    final on = t.weekdays.contains(day);
    return Semantics(
      button: true,
      selected: on,
      label: weekdayLong[day - 1],
      excludeSemantics: true,
      onTap: () => _toggleDay(day),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: () => _toggleDay(day),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 43,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? color : const Color(0xFFF6F0E8),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Text(
            weekdayShort[day - 1],
            style: TextStyle(
              fontFamily: 'Instrument',
              fontWeight: FontWeight.w600,
              color: on ? ink : const Color(0xFF75665B),
            ),
          ),
        ),
      ),
    );
  }

  void _toggleDay(int day) => setState(() {
        // Minstens een dag blijft aan.
        if (!t.weekdays.contains(day)) {
          t.weekdays.add(day);
        } else if (t.weekdays.length > 1) {
          t.weekdays.remove(day);
        }
      });
}

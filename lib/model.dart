import 'dates.dart';

enum Repeat { none, daily, weekly, monthly }

enum DayState { open, done, skipped }

class Sub {
  Sub(this.id, this.title);
  final String id;
  String title;
}

/// Wat er op een dag met een taak is gebeurd.
class DayLog {
  DayLog({this.state = DayState.open, this.count = 0, Set<String>? subs})
      : subs = subs ?? {};

  DayState state;
  int count;
  Set<String> subs;

  bool get isEmpty => state == DayState.open && count == 0 && subs.isEmpty;

  Map<String, dynamic> toJson() => {
        if (state != DayState.open) 'state': state.name,
        if (count > 0) 'count': count,
        if (subs.isNotEmpty) 'subs': subs.toList(),
      };

  factory DayLog.fromJson(Map<String, dynamic> j) => DayLog(
        state: DayState.values.byName(j['state'] as String? ?? 'open'),
        count: j['count'] as int? ?? 0,
        subs: {...?(j['subs'] as List?)?.cast<String>()},
      );
}

class Task {
  Task({
    required this.id,
    required this.start,
    this.title = '',
    this.emoji = '🧱',
    this.tag = '',
    this.color = 0,
    this.from,
    this.end,
    this.repeat = Repeat.none,
    this.interval = 1,
    Set<int>? weekdays,
    this.time,
    this.remind,
    this.remindAt,
    this.goal = 0,
    this.unit = '',
    List<Sub>? subs,
    Map<String, DayLog>? log,
  })  : weekdays = weekdays ?? {},
        subs = subs ?? [],
        log = log ?? {};

  final String id;
  String title, emoji, tag, unit;
  int color, interval;

  /// Vanaf hier telt de herhaling.
  DateTime start;

  /// Eerste zichtbare dag, als die later is dan [start]. Zie Store.put.
  DateTime? from;
  DateTime? end;
  Repeat repeat;

  /// 1 = maandag tot en met 7 = zondag.
  Set<int> weekdays;

  /// 'HH:mm', of null voor wanneer je wilt.
  String? time;

  /// Minuten voor [time].
  int? remind;

  /// 'HH:mm', voor taken zonder vaste tijd.
  String? remindAt;

  /// Hoe vaak op een dag. 0 of 1 betekent gewoon afvinken.
  int goal;
  List<Sub> subs;
  Map<String, DayLog> log;

  bool get hasGoal => goal > 1;

  bool occursOn(DateTime d) {
    if (d.isBefore(start)) return false;
    if (from != null && d.isBefore(from!)) return false;
    if (end != null && d.isAfter(end!)) return false;
    final days = d.difference(start).inDays;
    switch (repeat) {
      case Repeat.none:
        return days == 0;
      case Repeat.daily:
        return days % interval == 0;
      case Repeat.weekly:
        final on = weekdays.isEmpty ? {start.weekday} : weekdays;
        final weeks = (days + start.weekday - d.weekday) ~/ 7;
        return on.contains(d.weekday) && weeks % interval == 0;
      case Repeat.monthly:
        final passed = (d.year - start.year) * 12 + d.month - start.month;
        // De 31e valt in een kortere maand op de laatste dag.
        final last = DateTime.utc(d.year, d.month + 1, 0).day;
        final wanted = start.day > last ? last : start.day;
        return passed % interval == 0 && d.day == wanted;
    }
  }

  DayLog on(DateTime d) => log[dayKey(d)] ?? DayLog();
  DayState stateOn(DateTime d) => on(d).state;

  void _set(DateTime d, DayLog l) {
    if (l.isEmpty) {
      log.remove(dayKey(d));
    } else {
      log[dayKey(d)] = l;
    }
  }

  /// Afvinken. Zelfde regels als Store.tap in Store.kt.
  void tap(DateTime d) {
    final l = on(d);
    if (l.state != DayState.open) {
      log.remove(dayKey(d));
    } else if (hasGoal) {
      l.count++;
      if (l.count >= goal) l.state = DayState.done;
      _set(d, l);
    } else {
      _set(d,
          DayLog(state: DayState.done, subs: {for (final s in subs) s.id}));
    }
  }

  void setCount(DateTime d, int count) {
    final l = on(d);
    l.count = count < 0 ? 0 : count;
    l.state = l.count >= goal ? DayState.done : DayState.open;
    _set(d, l);
  }

  void skip(DateTime d) {
    final l = on(d);
    l.state =
        l.state == DayState.skipped ? DayState.open : DayState.skipped;
    _set(d, l);
  }

  void toggleSub(DateTime d, String id) {
    final l = on(d);
    if (!l.subs.remove(id)) l.subs.add(id);
    // Bij een doel bepaalt de teller of het klaar is, anders de lijst.
    if (!hasGoal) {
      l.state = subs.every((s) => l.subs.contains(s.id))
          ? DayState.done
          : DayState.open;
    }
    _set(d, l);
  }

  /// Lokale tijd van de herinnering voor deze dag.
  DateTime? reminderOn(DateTime d) {
    final clock = time != null ? (remind == null ? null : time) : remindAt;
    if (clock == null) return null;
    final p = clock.split(':').map(int.parse).toList();
    final before = time != null ? remind! : 0;
    return DateTime(d.year, d.month, d.day, p[0], p[1] - before);
  }

  String get schedule => '$start|$end|$repeat|$interval|${weekdays.toList()..sort()}';

  String get repeatText {
    if (repeat == Repeat.none) return 'Herhaalt niet';
    final n = interval;
    final String text;
    switch (repeat) {
      case Repeat.daily:
        text = n == 1 ? 'Elke dag' : 'Elke $n dagen';
      case Repeat.weekly:
        final on = (weekdays.isEmpty ? {start.weekday} : weekdays).toList()
          ..sort();
        final every = n == 1 ? 'Elke week' : 'Elke $n weken';
        text = n == 1 && on.length == 7
            ? 'Elke dag'
            : '$every op ${joinNl([for (final d in on) weekdayShort[d - 1]])}';
      default:
        final every = n == 1 ? 'Elke maand' : 'Elke $n maanden';
        text = '$every op de ${start.day}e';
    }
    return text;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'emoji': emoji,
        'tag': tag,
        'color': color,
        'start': dayKey(start),
        'from': from == null ? null : dayKey(from!),
        'end': end == null ? null : dayKey(end!),
        'repeat': repeat.name,
        'interval': interval,
        'weekdays': weekdays.toList(),
        'time': time,
        'remind': remind,
        'remindAt': remindAt,
        'goal': goal,
        'unit': unit,
        'subs': [
          for (final s in subs) {'id': s.id, 'title': s.title}
        ],
        'log': {for (final e in log.entries) e.key: e.value.toJson()},
      };

  factory Task.fromJson(Map<String, dynamic> j, {String? id}) {
    DateTime? day(String key) =>
        j[key] == null ? null : parseDay(j[key] as String);
    return Task(
      id: id ?? j['id'] as String,
      title: j['title'] as String,
      emoji: j['emoji'] as String,
      tag: j['tag'] as String,
      color: j['color'] as int,
      start: day('start')!,
      from: day('from'),
      end: day('end'),
      repeat: Repeat.values.byName(j['repeat'] as String),
      interval: j['interval'] as int,
      weekdays: {...(j['weekdays'] as List).cast<int>()},
      time: j['time'] as String?,
      remind: j['remind'] as int?,
      remindAt: j['remindAt'] as String?,
      goal: j['goal'] as int,
      unit: j['unit'] as String,
      subs: [
        for (final s in j['subs'] as List)
          Sub(s['id'] as String, s['title'] as String)
      ],
      log: {
        for (final e in (j['log'] as Map).entries)
          e.key as String:
              DayLog.fromJson((e.value as Map).cast<String, dynamic>())
      },
    );
  }

  Task copy({String? id}) => Task.fromJson(toJson(), id: id);
}

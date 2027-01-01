import 'dart:convert';

import 'package:flutter/services.dart';

import 'dates.dart';
import 'model.dart';
import 'theme.dart';
import 'ui.dart';

class Store extends ChangeNotifier {
  Store({DateTime Function()? now}) : now = now ?? DateTime.now {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'changed') await load();
    });
  }

  static const _channel = MethodChannel('brick');

  /// Zo ver rekenen we vooruit voor de widget en de herinneringen.
  static const horizon = 60;

  final DateTime Function() now;

  /// In de volgorde die je zelf kiest.
  List<Task> tasks = [];
  bool loaded = false;

  /// Kleuren van de widget: 'dark', 'light' of 'system'.
  String widgetTheme = 'dark';
  int _lastId = 0;

  DateTime get today => dateOnly(now());

  String newId() {
    final t = DateTime.now().microsecondsSinceEpoch;
    _lastId = t > _lastId ? t : _lastId + 1;
    return _lastId.toRadixString(36);
  }

  Future<void> load() async {
    final raw = await _channel.invokeMethod<String>('load');
    if (raw != null) {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      tasks = [
        for (final t in json['tasks'] as List)
          Task.fromJson((t as Map).cast<String, dynamic>())
      ];
      widgetTheme = json['widget'] as String? ?? 'dark';
      // Versie 1 zette taken met een tijd altijd achteraan, op tijd. Begin met diezelfde volgorde.
      if (json['version'] == 1) {
        final old = [...tasks];
        for (final t in old) {
          if (t.time != null) tasks.remove(t);
        }
        for (final t in old) {
          if (t.time != null) _placeByTime(t);
        }
      }
    }
    loaded = true;
    notifyListeners();
  }

  /// Bij openen: ook de vooruitberekening weer 60 dagen ver zetten.
  Future<void> refresh() async {
    await load();
    if (tasks.isNotEmpty) await _write();
  }

  Future<void> _write() =>
      _channel.invokeMethod<void>('save', jsonEncode(export()));

  Future<void> changed() {
    notifyListeners();
    return _write();
  }

  Map<String, dynamic> export() {
    final clock = now();
    final days = <String, List<String>>{};
    final reminders = <Map<String, String>>[];
    for (var i = 0; i < horizon; i++) {
      final d = addDays(today, i);
      final list = tasksOn(d);
      days[dayKey(d)] = [for (final t in list) t.id];
      for (final t in list) {
        final at = t.reminderOn(d);
        if (at == null || at.isBefore(clock)) continue;
        reminders.add({
          'at': '${dayKey(at)}T${two(at.hour)}:${two(at.minute)}',
          'day': dayKey(d),
          'id': t.id,
        });
      }
    }
    return {
      'version': 2,
      'widget': widgetTheme,
      'colors': [for (final c in brickColors) c.toARGB32()],
      'days': days,
      'reminders': reminders,
      'tasks': [for (final t in tasks) t.toJson()],
    };
  }

  /// In je eigen volgorde, die op elke dag hetzelfde is.
  List<Task> tasksOn(DateTime d) => [
        for (final t in tasks)
          if (t.occursOn(d)) t
      ];

  /// Zet een taak met een tijd voor de eerste die later is.
  void _placeByTime(Task task) {
    tasks.remove(task);
    final i = tasks.indexWhere(
        (t) => t.time != null && t.time!.compareTo(task.time!) > 0);
    tasks.insert(i < 0 ? tasks.length : i, task);
  }

  /// Taken die meetellen voor de dag: alles behalve wat je overslaat. BrickWidget.kt doet hetzelfde.
  List<Task> countedOn(DateTime d) => [
        for (final t in tasksOn(d))
          if (t.stateOn(d) != DayState.skipped) t
      ];

  /// Deel dat klaar is. Null als er niets te doen is.
  double? progress(DateTime d) {
    final counted = countedOn(d);
    if (counted.isEmpty) return null;
    return counted.where((t) => t.stateOn(d) == DayState.done).length /
        counted.length;
  }

  /// Dagen op rij waarop alles klaar was. Lege dagen breken de reeks niet, en vandaag telt pas
  /// mee als alles klaar is.
  int get streak {
    if (tasks.isEmpty) return 0;
    final first =
        tasks.map((t) => t.start).reduce((a, b) => a.isBefore(b) ? a : b);
    var n = progress(today) == 1 ? 1 : 0;
    for (var d = addDays(today, -1); !d.isBefore(first); d = addDays(d, -1)) {
      final p = progress(d);
      if (p == null) continue;
      if (p < 1) break;
      n++;
    }
    return n;
  }

  /// Losse taken van de afgelopen dagen die zijn blijven liggen.
  List<Task> get leftovers => [
        for (final t in tasks)
          if (t.repeat == Repeat.none &&
              t.start.isBefore(today) &&
              t.stateOn(t.start) == DayState.open)
            t
      ];

  void moveLeftovers() {
    for (final t in leftovers) {
      final log = t.log.remove(dayKey(t.start));
      t.start = today;
      if (log != null) t.log[dayKey(today)] = log;
    }
    changed();
  }

  /// Alles wat nog terugkomt of nog moet gebeuren.
  List<Task> get active => [
        for (final t in tasks)
          if (t.repeat == Repeat.none
              ? !t.start.isBefore(today)
              : t.end == null || !t.end!.isBefore(today))
            t
      ];

  /// Nieuw of gewijzigd. Verandert het ritme van een taak die al liep, dan blijft het verleden
  /// staan als eigen, afgesloten taak. Anders zou je reeks achteraf veranderen.
  void put(Task task) {
    final i = tasks.indexWhere((t) => t.id == task.id);
    final oldTime = i < 0 ? null : tasks[i].time;
    var placed = task;
    if (i < 0) {
      tasks.add(task);
    } else {
      final old = tasks[i];
      final running = old.repeat != Repeat.none &&
          (old.from ?? old.start).isBefore(today) &&
          old.schedule != task.schedule;
      if (!running) {
        tasks[i] = task;
      } else {
        final next = task.copy(id: newId());
        if (next.start.isBefore(today)) next.from = today;
        final cut = dayKey(today);
        next.log.removeWhere((k, _) => k.compareTo(cut) < 0);
        old.log.removeWhere((k, _) => k.compareTo(cut) >= 0);
        old.end = addDays(today, -1);
        tasks.insert(i, next);
        placed = next;
      }
    }
    // Een nieuwe tijd bepaalt de eerste plek, daarna mag je hem overal heen slepen.
    if (placed.time != null && placed.time != oldTime) _placeByTime(placed);
    changed();
  }

  void remove(Task task) {
    tasks.removeWhere((t) => t.id == task.id);
    changed();
  }

  /// Stoppen met een routine, met behoud van wat er al gedaan is.
  void stop(Task task) {
    if ((task.from ?? task.start).isBefore(today)) {
      task.end = addDays(today, -1);
      task.log.removeWhere((k, _) => k.compareTo(dayKey(today)) >= 0);
      changed();
    } else {
      remove(task);
    }
  }

  /// Verplaatst een taak binnen [shown], de lijst die je op dat moment ziet. Taken die je niet
  /// ziet, zoals die van een andere dag, houden hun plek.
  void move(List<Task> shown, int from, int to) {
    if (from == to) return;
    final rest = [...shown];
    final moved = rest.removeAt(from);
    tasks.remove(moved);
    tasks.insert(
        to > from
            ? tasks.indexOf(rest[to - 1]) + 1
            : tasks.indexOf(rest[to]),
        moved);
    changed();
  }

  Set<String> get tags =>
      {for (final t in tasks) if (t.tag.isNotEmpty) t.tag};

  Future<List<String>> missingEmoji(List<String> all) async =>
      await _channel.invokeListMethod<String>('missingEmoji', all) ?? [];
  Future<bool> askNotifications() async =>
      await _channel.invokeMethod<bool>('askNotifications') ?? false;
  Future<void> openNotificationSettings() =>
      _channel.invokeMethod<void>('openNotificationSettings');
  Future<bool> addWidget() async =>
      await _channel.invokeMethod<bool>('addWidget') ?? false;
}

class StoreScope extends InheritedNotifier<Store> {
  const StoreScope({super.key, required Store store, required super.child})
      : super(notifier: store);

  static Store of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}

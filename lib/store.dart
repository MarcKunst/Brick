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
      'version': 1,
      'colors': [for (final c in brickColors) c.toARGB32()],
      'days': days,
      'reminders': reminders,
      'tasks': [for (final t in tasks) t.toJson()],
    };
  }

  /// Eerst wat altijd kan, in eigen volgorde, daarna op tijd.
  List<Task> tasksOn(DateTime d) {
    final list = [
      for (final (i, t) in tasks.indexed)
        if (t.occursOn(d)) (i, t)
    ];
    list.sort((a, b) {
      final byTime = (a.$2.time ?? '').compareTo(b.$2.time ?? '');
      return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
    });
    return [for (final e in list) e.$2];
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
      }
    }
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

  /// [from] en [to] zijn plekken in [active].
  void reorder(int from, int to) {
    final list = active;
    final moved = list.removeAt(from);
    tasks.remove(moved);
    if (to >= list.length) {
      tasks.add(moved);
    } else {
      tasks.insert(tasks.indexOf(list[to]), moved);
    }
    changed();
  }

  Set<String> get tags =>
      {for (final t in tasks) if (t.tag.isNotEmpty) t.tag};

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

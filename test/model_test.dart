import 'dart:convert';

import 'package:brick/dates.dart';
import 'package:brick/model.dart';
import 'package:brick/store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

Task make(String id, Repeat r,
        {int interval = 1, Set<int>? on, DateTime? start, String? time}) =>
    Task(
      id: id,
      title: id,
      start: start ?? d(2026, 12, 31),
      repeat: r,
      interval: interval,
      weekdays: on,
      time: time,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  String? saved;
  var clock = DateTime(2027, 1, 10, 12);
  late Store store;

  setUp(() {
    saved = null;
    clock = DateTime(2027, 1, 10, 12);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('brick'), (call) async {
      if (call.method == 'save') saved = call.arguments as String;
      return call.method == 'load' ? saved : null;
    });
    store = Store(now: () => clock);
  });

  group('herhalen', () {
    test('eenmalig', () {
      final t = make('a', Repeat.none);
      expect(t.occursOn(d(2026, 12, 31)), isTrue);
      expect(t.occursOn(d(2027, 1, 1)), isFalse);
    });

    test('elke drie dagen, ook over de zomertijd heen', () {
      final t = make('a', Repeat.daily, interval: 3, start: d(2027, 3, 26));
      expect(t.occursOn(d(2027, 3, 29)), isTrue);
      expect(t.occursOn(d(2027, 3, 28)), isFalse);
      expect(t.occursOn(d(2027, 3, 25)), isFalse);
    });

    test('om de week op dinsdag en donderdag', () {
      final t = make('a', Repeat.weekly, interval: 2, on: {2, 4});
      expect(t.occursOn(d(2026, 12, 31)), isTrue);
      expect(t.occursOn(d(2027, 1, 5)), isFalse);
      expect(t.occursOn(d(2027, 1, 12)), isTrue);
      expect(t.occursOn(d(2027, 1, 14)), isTrue);
      expect(t.occursOn(d(2027, 1, 13)), isFalse);
    });

    test('de 31e valt in een korte maand op de laatste dag', () {
      final t = make('a', Repeat.monthly);
      expect(t.occursOn(d(2027, 2, 28)), isTrue);
      expect(t.occursOn(d(2028, 2, 29)), isTrue);
      expect(t.occursOn(d(2028, 2, 28)), isFalse);
      expect(t.occursOn(d(2027, 3, 31)), isTrue);
    });

    test('tot en met de einddatum', () {
      final t = make('a', Repeat.daily)..end = d(2027, 1, 2);
      expect(t.occursOn(d(2027, 1, 2)), isTrue);
      expect(t.occursOn(d(2027, 1, 3)), isFalse);
    });
  });

  group('afvinken', () {
    final day = d(2026, 12, 31);

    test('aan en weer uit', () {
      final t = make('a', Repeat.none)..tap(day);
      expect(t.stateOn(day), DayState.done);
      t.tap(day);
      expect(t.log, isEmpty);
    });

    test('doel telt op', () {
      final t = make('a', Repeat.none)..goal = 3;
      t
        ..tap(day)
        ..tap(day);
      expect(t.stateOn(day), DayState.open);
      t.tap(day);
      expect(t.stateOn(day), DayState.done);
      t.setCount(day, 2);
      expect(t.stateOn(day), DayState.open);
    });

    test('alle stappen klaar maakt de taak klaar', () {
      final t = make('a', Repeat.none)
        ..subs = [Sub('1', 'een'), Sub('2', 'twee')];
      t.toggleSub(day, '1');
      expect(t.stateOn(day), DayState.open);
      t.toggleSub(day, '2');
      expect(t.stateOn(day), DayState.done);
      t.toggleSub(day, '1');
      expect(t.stateOn(day), DayState.open);
    });
  });

  test('bewaren en weer laden geeft hetzelfde', () {
    final t = make('a', Repeat.weekly, on: {1, 7}, time: '18:00')
      ..remind = 10
      ..goal = 4
      ..unit = 'glazen'
      ..tag = 'Huis'
      ..subs = [Sub('1', 'een')]
      ..tap(d(2027, 1, 3));
    final back =
        Task.fromJson(jsonDecode(jsonEncode(t)) as Map<String, dynamic>);
    expect(jsonEncode(back), jsonEncode(t));
  });

  test('kleur van de widget blijft bewaard, en is eerst donker', () async {
    saved = jsonEncode(store.export()..remove('widget'));
    await store.load();
    expect(store.widgetTheme, 'dark');
    store.widgetTheme = 'system';
    await store.changed();
    store.widgetTheme = 'dark';
    await store.load();
    expect(store.widgetTheme, 'system');
  });

  group('volgorde', () {
    List<String> on(DateTime day) => [for (final t in store.tasksOn(day)) t.id];

    test('slepen geldt voor elke dag, ook met een tijd', () {
      store.tasks = [
        make('a', Repeat.daily),
        make('b', Repeat.daily),
        make('laat', Repeat.daily, time: '18:00'),
      ];
      store.move(store.tasksOn(store.today), 2, 0);
      expect(on(store.today), ['laat', 'a', 'b']);
      expect(on(addDays(store.today, 5)), ['laat', 'a', 'b']);
      store.move(store.tasksOn(store.today), 0, 2);
      expect(on(addDays(store.today, 5)), ['a', 'b', 'laat']);
    });

    test('taken die je niet ziet houden hun plek', () {
      store.tasks = [
        make('a', Repeat.daily),
        make('maandag', Repeat.weekly, on: {1}),
        make('b', Repeat.daily),
        make('c', Repeat.daily),
      ];
      store.move(store.tasksOn(store.today), 2, 0); // zondag: a, b, c
      expect(on(store.today), ['c', 'a', 'b']);
      expect(on(d(2027, 1, 11)), ['c', 'a', 'maandag', 'b']);
    });

    test('een nieuwe tijd zet de taak eerst op tijd', () {
      store
        ..put(make('laat', Repeat.daily, time: '18:00'))
        ..put(make('a', Repeat.daily))
        ..put(make('vroeg', Repeat.daily, time: '07:00'));
      expect(on(store.today), ['vroeg', 'laat', 'a']);
    });

    test('oude gegevens houden de volgorde die je zag', () async {
      store.tasks = [
        make('laat', Repeat.daily, time: '18:00'),
        make('b', Repeat.daily),
        make('vroeg', Repeat.daily, time: '07:00'),
        make('a', Repeat.daily),
      ];
      saved = jsonEncode(store.export()..['version'] = 1);
      await store.refresh();
      expect(on(store.today), ['b', 'a', 'vroeg', 'laat']);
      store.move(store.tasksOn(store.today), 3, 0);
      await store.refresh();
      expect(on(store.today), ['laat', 'b', 'a', 'vroeg']);
    });
  });

  group('reeks', () {
    late Task t;
    setUp(() {
      t = make('a', Repeat.daily, start: d(2027, 1, 1));
      for (var i = 5; i < 10; i++) {
        t.tap(d(2027, 1, i));
      }
      store.tasks = [t];
    });

    test('vandaag open breekt niet, klaar telt mee', () {
      expect(store.streak, 5);
      t.tap(store.today);
      expect(store.streak, 6);
    });

    test('overslaan breekt niet, vergeten wel', () {
      t
        ..tap(d(2027, 1, 8))
        ..skip(d(2027, 1, 8));
      expect(store.streak, 4);
      t.skip(d(2027, 1, 8));
      expect(store.streak, 1);
    });

    test('ander ritme laat het verleden staan', () {
      store.put(t.copy()
        ..repeat = Repeat.weekly
        ..weekdays = {1});
      expect(store.streak, 5);
      expect(store.tasksOn(store.today), isEmpty);
      expect(store.tasksOn(d(2027, 1, 11)), hasLength(1));
      expect(store.active, hasLength(1));
    });

    test('stoppen laat het verleden staan', () {
      store.stop(t);
      expect(store.streak, 5);
      expect(store.active, isEmpty);
    });
  });

  test('overgeslagen taken tellen niet mee voor de dag', () {
    final a = make('a', Repeat.daily), b = make('b', Repeat.daily);
    store.tasks = [a, b];
    a.tap(store.today);
    expect(store.progress(store.today), .5);
    b.skip(store.today);
    expect(store.countedOn(store.today), [a]);
    expect(store.progress(store.today), 1);
    a
      ..tap(store.today)
      ..skip(store.today);
    expect(store.progress(store.today), isNull);
  });

  test('losse taak die bleef liggen gaat naar vandaag', () {
    store.tasks = [make('a', Repeat.none), make('b', Repeat.daily)];
    expect(store.leftovers.single.id, 'a');
    store.moveLeftovers();
    expect(store.leftovers, isEmpty);
    expect(store.tasksOn(store.today), hasLength(2));
  });

  test('vooruitberekening voor widget en herinneringen', () {
    store.tasks = [
      make('a', Repeat.daily, time: '00:05')..remind = 10,
      make('b', Repeat.daily)..remindAt = '11:00',
    ];
    final out = store.export();
    expect((out['days'] as Map).length, Store.horizon);
    expect(out['days'][dayKey(store.today)], ['a', 'b']);
    final reminders = out['reminders'] as List;
    // Het is 12:00, dus die van vandaag zijn geweest. Die van 00:05 valt de avond ervoor.
    expect(reminders.where((r) => (r as Map)['day'] == '2027-01-10'), isEmpty);
    expect(
        reminders,
        containsAll([
          {'at': '2027-01-10T23:55', 'day': '2027-01-11', 'id': 'a'},
          {'at': '2027-01-11T11:00', 'day': '2027-01-11', 'id': 'b'},
        ]));
  });
}

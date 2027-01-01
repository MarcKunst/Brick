import 'package:flutter/services.dart';

import 'store.dart';
import 'theme.dart';
import 'ui.dart';

/// Handig voor routines, met extra zoekwoorden. De volledige lijst staat in assets/emoji.txt.
const _handy = {
  '🧱': 'steen bouwen',
  '🛏️': 'bed opmaken opstaan slapen',
  '🚿': 'douchen douche',
  '🪥': 'tanden poetsen',
  '🧴': 'smeren creme huid zon',
  '💇': 'haar kapper',
  '🪒': 'scheren',
  '👕': 'kleren aankleden was',
  '😴': 'slapen rust dutje',
  '⏰': 'wekker opstaan',
  '💊': 'pil medicijn vitamines',
  '💧': 'water drinken',
  '☕': 'koffie',
  '🍵': 'thee',
  '🥣': 'ontbijt',
  '🥗': 'gezond eten lunch salade',
  '🍳': 'koken eten',
  '🍎': 'fruit appel',
  '🥦': 'groente',
  '🥤': 'shake drinken',
  '🍽️': 'eten avondeten vaat',
  '💪': 'sport gym kracht',
  '🏋️': 'sport gym gewichten workout',
  '🏃': 'hardlopen rennen',
  '🚶': 'wandelen lopen',
  '🚴': 'fietsen',
  '🏊': 'zwemmen',
  '🧘': 'yoga mediteren rust',
  '🤸': 'rekken stretchen',
  '⚽': 'voetbal sport',
  '🧠': 'denken hoofd leren',
  '📚': 'lezen boek studeren',
  '✍️': 'schrijven dagboek',
  '📝': 'lijst notitie plannen',
  '🎧': 'muziek podcast luisteren',
  '🎸': 'gitaar oefenen muziek',
  '🎨': 'tekenen schilderen',
  '🧩': 'puzzel spelen',
  '🎮': 'gamen spelen',
  '🗣️': 'taal praten',
  '💻': 'werk computer code',
  '📧': 'mail post',
  '📞': 'bellen telefoon',
  '📅': 'agenda afspraak plannen',
  '💼': 'werk kantoor',
  '💶': 'geld betalen rekening',
  '🧾': 'bon administratie belasting',
  '🎯': 'doel focus',
  '🧹': 'vegen opruimen schoonmaken',
  '🧺': 'was wasmand',
  '🧽': 'poetsen afwas schoonmaken',
  '🚽': 'wc toilet schoonmaken',
  '🗑️': 'vuilnis afval prullenbak',
  '♻️': 'recyclen papier glas',
  '🪴': 'planten water geven',
  '🛒': 'boodschappen',
  '🔧': 'klussen repareren',
  '🏠': 'huis thuis',
  '🔑': 'sleutels',
  '📦': 'pakket opruimen',
  '🐱': 'kat kattenbak voeren',
  '🐶': 'hond uitlaten',
  '🐟': 'vis voeren',
  '🐾': 'huisdier',
  '👶': 'baby',
  '🧒': 'kind school',
  '👨‍👩‍👧': 'gezin familie',
  '❤️': 'liefde partner',
  '👋': 'vriend afspreken',
  '🎁': 'cadeau verjaardag',
  '🚗': 'auto rijden',
  '🚲': 'fiets',
  '🚆': 'trein reizen',
  '☀️': 'zon ochtend buiten',
  '🌙': 'avond nacht',
  '🌳': 'natuur buiten',
  '📵': 'telefoon weg scherm',
  '🚭': 'stoppen roken',
  '🙏': 'dankbaar bidden',
  '⭐': 'ster favoriet',
};

class _Emoji {
  _Emoji(this.char, this.words, this.skins);
  final String char, words;

  /// Dezelfde emoji in andere huidskleuren.
  final List<String> skins;

  /// 0 is een heel woord, 1 het begin van een woord, 2 ergens erin. Null past niet.
  /// Bij meer zoekwoorden moeten ze allemaal passen en telt de slechtste.
  int? match(String query) {
    final padded = ' $words ';
    var worst = 0;
    for (final q in query.split(' ')) {
      if (!padded.contains(q)) return null;
      final rank = padded.contains(' $q ')
          ? 0
          : padded.contains(' $q')
              ? 1
              : 2;
      if (rank > worst) worst = rank;
    }
    return worst;
  }
}

/// Alle emoji die deze telefoon kan tekenen, per groep.
Future<Map<String, List<_Emoji>>>? _all;

Future<Map<String, List<_Emoji>>> _load(Store store) async {
  final lines = (await rootBundle.loadString('assets/emoji.txt')).split('\n');
  final missing = {
    ...await store.missingEmoji([
      for (final l in lines)
        if (l.contains('\t')) l.split('\t').first
    ])
  };
  final groups = <String, List<_Emoji>>{};
  final byChar = <String, _Emoji>{};
  var group = <_Emoji>[];
  for (final line in lines) {
    final p = line.split('\t');
    if (line.startsWith('#')) {
      groups[line.substring(1)] = group = [];
    } else if (p.length == 3 && !missing.contains(p[0])) {
      final extra = _handy[p[0]];
      final e = _Emoji(p[0], extra == null ? p[1] : '${p[1]} $extra',
          p[2].isEmpty ? const [] : p[2].split(' '));
      byChar[e.char] = e;
      group.add(e);
    }
  }
  return {
    'Handig': [
      for (final c in _handy.keys)
        if (byChar[c] case final e?) e
    ],
    ...groups,
  };
}

String _plain(String s) {
  const from = 'áàäâãåéèëêíìïîóòöôõúùüûçñ';
  const to = 'aaaaaaeeeeiiiiooooouuuucn';
  final out = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = from.indexOf(c);
    out.write(i < 0 ? c : to[i]);
  }
  return out.toString().trim();
}

Future<String?> pickEmoji(BuildContext context) {
  final store = StoreScope.of(context);
  return showBrickSheet<String>(
      context, (_) => _EmojiPicker(all: _all ??= _load(store)));
}

class _EmojiPicker extends StatefulWidget {
  const _EmojiPicker({required this.all});
  final Future<Map<String, List<_Emoji>>> all;

  @override
  State<_EmojiPicker> createState() => _EmojiPickerState();
}

class _EmojiPickerState extends State<_EmojiPicker> {
  static const _headerHeight = 44.0;
  static const _cellHeight = 52.0;

  final _scroll = ScrollController();
  String _query = '';

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  List<_Emoji> _search(Map<String, List<_Emoji>> all, String query) {
    final hits = <List<_Emoji>>[[], [], []];
    for (final group in all.entries.skip(1)) {
      for (final e in group.value) {
        final rank = e.match(query);
        if (rank != null) hits[rank].add(e);
      }
    }
    return [...hits[0], ...hits[1], ...hits[2]];
  }

  Future<void> _pickSkin(_Emoji e) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SingleChildScrollView(
            child: Wrap(children: [
              for (final s in [e.char, ...e.skins])
                SizedBox.square(
                    dimension: 56,
                    child: _tile(s, () => Navigator.pop(context, s))),
            ]),
          ),
        ),
      ),
    );
    if (choice != null && mounted) Navigator.pop(context, choice);
  }

  Widget _tile(String char, VoidCallback onTap, {VoidCallback? onLongPress}) =>
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Center(
          child: Text(char,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(fontSize: 30, height: 1.2)),
        ),
      );

  Widget _grid(List<_Emoji> list, int columns) => SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns, mainAxisExtent: _cellHeight),
        itemCount: list.length,
        itemBuilder: (context, i) => _tile(
          list[i].char,
          () => Navigator.pop(context, list[i].char),
          onLongPress:
              list[i].skins.isEmpty ? null : () => _pickSkin(list[i]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final query = _plain(_query);
    // Zelf een emoji typen of plakken kan ook: dan is het geen letter of cijfer.
    final typed = _query.trim();
    final own = typed.isNotEmpty && typed.runes.first > 0x2000
        ? typed.characters.first
        : null;
    final text = Theme.of(context).textTheme;
    final height = MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      TextField(
        decoration: const InputDecoration(
          hintText: 'Zoek, of typ zelf een emoji',
          prefixIcon: Icon(Icons.search_rounded),
        ),
        onChanged: (v) => setState(() => _query = v),
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: (height * .58).clamp(200, 640),
        child: FutureBuilder(
          future: widget.all,
          builder: (context, snapshot) {
            final all = snapshot.data;
            if (all == null) return const SizedBox.shrink();
            return LayoutBuilder(builder: (context, box) {
              final columns = (box.maxWidth / 52).floor();
              if (own != null || query.isNotEmpty) {
                final hits = own != null
                    ? [_Emoji(own, '', const [])]
                    : _search(all, query);
                if (hits.isEmpty) {
                  return Center(
                      child: Text('Niets gevonden', style: text.bodyMedium));
                }
                return CustomScrollView(slivers: [_grid(hits, columns)]);
              }
              return Column(children: [
                Row(children: [
                  for (final group in all.entries)
                    Expanded(
                      child: Semantics(
                        button: true,
                        label: 'Naar ${group.key}',
                        excludeSemantics: true,
                        onTap: () => _jumpTo(all, group.key, columns),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => _jumpTo(all, group.key, columns),
                          child: SizedBox(
                            height: 48,
                            child: Center(
                              child: Text(group.value.first.char,
                                  textScaler: TextScaler.noScaling,
                                  style: const TextStyle(fontSize: 19)),
                            ),
                          ),
                        ),
                      ),
                    ),
                ]),
                const Divider(),
                Expanded(
                  child: CustomScrollView(controller: _scroll, slivers: [
                    for (final group in all.entries) ...[
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: _headerHeight,
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(group.key,
                                  textScaler: TextScaler.noScaling,
                                  style: text.titleMedium),
                            ),
                          ),
                        ),
                      ),
                      _grid(group.value, columns),
                    ],
                  ]),
                ),
              ]);
            });
          },
        ),
      ),
    ]);
  }

  void _jumpTo(Map<String, List<_Emoji>> all, String name, int columns) {
    var offset = 0.0;
    for (final group in all.entries) {
      if (group.key == name) break;
      offset +=
          _headerHeight + (group.value.length / columns).ceil() * _cellHeight;
    }
    _scroll.jumpTo(offset.clamp(0, _scroll.position.maxScrollExtent));
  }
}

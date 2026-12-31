import 'theme.dart';
import 'ui.dart';

/// Emoji met Nederlandse zoekwoorden.
const _emoji = {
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

Future<String?> pickEmoji(BuildContext context) =>
    showBrickSheet<String>(context, (_) => const _EmojiPicker());

class _EmojiPicker extends StatefulWidget {
  const _EmojiPicker();

  @override
  State<_EmojiPicker> createState() => _EmojiPickerState();
}

class _EmojiPickerState extends State<_EmojiPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final hits = [
      for (final e in _emoji.entries)
        if (query.isEmpty || e.value.contains(query)) e.key
    ];
    // Zelf een emoji typen kan ook: dan is het geen letter of cijfer.
    final own = query.isNotEmpty && query.runes.first > 0x2000
        ? _query.trim().characters.first
        : null;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      TextField(
        decoration: const InputDecoration(
          hintText: 'Zoek, of typ zelf een emoji',
          prefixIcon: Icon(Icons.search_rounded),
        ),
        onChanged: (v) => setState(() => _query = v),
      ),
      const SizedBox(height: 14),
      SizedBox(
        height: 320,
        child: GridView.extent(
          maxCrossAxisExtent: 58,
          children: [
            for (final e in [?own, ...hits])
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.pop(context, e),
                child: Center(
                    child: Text(e, style: const TextStyle(fontSize: 30))),
              ),
          ],
        ),
      ),
    ]);
  }
}

import 'package:flutter_localizations/flutter_localizations.dart';

import 'home.dart';
import 'store.dart';
import 'theme.dart';
import 'ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(BrickApp(store: Store()..refresh()));
}

class BrickApp extends StatelessWidget {
  const BrickApp({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) => StoreScope(
        store: store,
        child: MaterialApp(
          title: 'Brick',
          debugShowCheckedModeBanner: false,
          theme: brickTheme(Brightness.light),
          darkTheme: brickTheme(Brightness.dark),
          locale: const Locale('nl'),
          supportedLocales: const [Locale('nl')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const Home(),
        ),
      );
}

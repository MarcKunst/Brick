# Brick

Een routine- en takenapp voor Android: gewoontes opbouwen, steen voor steen.

- Daglijst met gekleurde kaarten, emoji, tijd en tags
- Herhalen per dag, week of maand, met interval en einddatum
- Doelen per dag (drie glazen water) en stappen binnen een taak
- Herinneringen die je vanuit de melding afvinkt
- Widget op het startscherm waarin je direct afvinkt
- Eigen volgorde: houd een taak ingedrukt en sleep hem, dat geldt voor elke dag

Zonder account en zonder server. De app gebruikt internet alleen om bij GitHub naar een nieuwe versie te kijken. Je gegevens staan op je telefoon, en gaan mee in de gewone back-up van Android als je die aan hebt staan.

## Zo is het opgebouwd

- `lib/` is de app zelf, in Flutter. De regels voor herhalen en afvinken staan in `model.dart`, de rest van de logica in `store.dart`.
- `android/app/src/main/kotlin/` regelt opslag, widget en herinneringen.
- De app rekent 60 dagen vooruit welke taak wanneer valt en bewaart dat. Widget en herinneringen lezen dat alleen. Open je Brick 60 dagen niet, dan vraagt de widget om de app te openen en stoppen de herinneringen.

## Bijwerken

Alles wat op `main` komt wordt gebouwd, getest en uitgebracht als [release](https://github.com/MarcKunst/Brick/releases). De app ziet dat bij het openen en toont een knop om bij te werken, ook te vinden in het menu onder **Bijwerken**. De eerste keer vraagt Android of Brick apps mag installeren. Het versienummer telt vanzelf op.

Daarvoor zijn eenmalig twee secrets nodig, bij **Settings, Secrets and variables, Actions**:

- `BRICK_KEYSTORE`: de keystore als base64, met daarin een sleutel met de naam `brick`
- `BRICK_PASSWORD`: het wachtwoord van de keystore en de sleutel

Android installeert een update alleen als die met dezelfde sleutel is ondertekend als de app die er al staat.

## Bouwen en testen

```
flutter pub get
flutter test
flutter build apk --release --split-per-abi
```

Bij elke pull request bouwt GitHub Actions de app en klikt `tool/e2e.py` hem door op een Android-emulator, inclusief het bijwerken. De APK en de schermafbeeldingen staan onderaan de pagina van die run. Een APK uit een pull request zonder secrets krijgt een tijdelijke ondertekening en past niet over je eigen app heen.

## Licentie

De code valt onder de [MIT-licentie](LICENSE). De lettertypen Bricolage Grotesque en Instrument Sans vallen onder de SIL Open Font License, zie `assets/fonts/`. De emojilijst komt uit [emojibase](https://emojibase.dev) (MIT).

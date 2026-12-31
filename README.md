# Brick

Een routine- en takenapp voor Android: gewoontes opbouwen, steen voor steen.

- Daglijst met gekleurde kaarten, emoji, tijd en tags
- Herhalen per dag, week of maand, met interval en einddatum
- Doelen per dag (drie glazen water) en stappen binnen een taak
- Herinneringen die je vanuit de melding afvinkt
- Widget op het startscherm waarin je direct afvinkt

Zonder account en zonder server. Je gegevens staan op je telefoon, en gaan mee in de gewone back-up van Android als je die aan hebt staan.

## Zo is het opgebouwd

- `lib/` is de app zelf, in Flutter. De regels voor herhalen en afvinken staan in `model.dart`, de rest van de logica in `store.dart`.
- `android/app/src/main/kotlin/` regelt opslag, widget en herinneringen.
- De app rekent 60 dagen vooruit welke taak wanneer valt en bewaart dat. Widget en herinneringen lezen dat alleen. Open je Brick 60 dagen niet, dan vraagt de widget om de app te openen en stoppen de herinneringen.

## Bouwen en testen

```
flutter pub get
flutter test
flutter build apk --release --split-per-abi
```

Bij elke pull request bouwt GitHub Actions de APK en klikt `tool/e2e.py` de app door op een Android-emulator. De APK en de schermafbeeldingen staan onderaan de pagina van die run.

## Ondertekenen

Android installeert een update alleen over de app heen als die met dezelfde sleutel is ondertekend. Zet daarvoor bij **Settings, Secrets and variables, Actions** twee secrets:

- `BRICK_KEYSTORE`: de keystore als base64, met daarin een sleutel met de naam `brick`
- `BRICK_PASSWORD`: het wachtwoord van de keystore en de sleutel

Zonder die secrets krijgt de APK een tijdelijke ondertekening. Verhoog bij elke nieuwe versie het getal achter de plus bij `version` in `pubspec.yaml`.

## Licentie

De code valt onder de [MIT-licentie](LICENSE). De lettertypen Bricolage Grotesque en Instrument Sans vallen onder de SIL Open Font License, zie `assets/fonts/`.

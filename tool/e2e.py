"""Klikt de echte app door op een Android-emulator.

python3 tool/e2e.py app.apk shots updates

In de map updates staan version.json en brick.apk van een nieuwere versie. De app moet gebouwd
zijn met brickUpdates=http://10.0.2.2:8000, zie .github/workflows/app.yml.
"""
import functools
import http.server
import json
import re
import subprocess
import sys
import threading
import time
import xml.etree.ElementTree as ET
from pathlib import Path

APK, OUT, UPDATES = sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3])
OUT.mkdir(parents=True, exist_ok=True)
PKG = "nl.brick.app"
results = []


def adb(*args, check=False, binary=False, timeout=90):
    r = subprocess.run(["adb", *args], capture_output=True, timeout=timeout)
    if check and r.returncode:
        raise RuntimeError(f"adb {args}: {r.stderr.decode()}")
    return r.stdout if binary else r.stdout.decode(errors="replace")


def sh(cmd, **kw):
    return adb("shell", cmd, **kw)


class Node:
    def __init__(self, e):
        self.label = " | ".join(dict.fromkeys(
            v for v in (e.get("text"), e.get("content-desc")) if v))
        self.cls = e.get("class") or ""
        self.pkg = e.get("package") or ""
        self.enabled = e.get("enabled") == "true"
        self.box = tuple(map(int, re.findall(r"-?\d+", e.get("bounds"))))

    @property
    def center(self):
        x1, y1, x2, y2 = self.box
        return (x1 + x2) // 2, (y1 + y2) // 2


def nodes():
    for _ in range(6):
        out = sh("uiautomator dump /sdcard/ui.xml")
        if "dumped" in out:
            raw = adb("exec-out", "cat", "/sdcard/ui.xml", binary=True)
            found = [Node(e) for e in ET.fromstring(raw).iter("node")]
            # Een trage emulator meldt soms dat het startscherm hangt. Dat venster moet weg.
            hangs = any("isn't responding" in n.label for n in found)
            wait = next((n for n in found if n.label == "Wait"), None)
            if not (hangs and wait):
                return found
            print("emulator hangt even, doorgaan", flush=True)
            sh("input tap {} {}".format(*wait.center))
        time.sleep(1)
    return []


def find(label, cls="", exact=False, last=False):
    everything = [n for n in nodes() if cls in n.cls]
    # Liever precies dit label dan een label waar het in voorkomt.
    hits = [n for n in everything if n.label == label]
    if not hits and not exact:
        hits = [n for n in everything if label.lower() in n.label.lower()]
    if not hits:
        return None
    # De kleinste treffer is de knop zelf, niet het blok eromheen.
    if last:
        return hits[-1]
    return min(hits, key=lambda n: (n.box[2] - n.box[0]) * (n.box[3] - n.box[1]))


def see(label, timeout=12, **kw):
    end = time.time() + timeout
    while time.time() < end:
        n = find(label, **kw)
        if n:
            return n
        time.sleep(.5)
    raise AssertionError(f"niet op het scherm: {label!r}")


def gone(label, timeout=8, **kw):
    end = time.time() + timeout
    while time.time() < end:
        if not find(label, **kw):
            return
        time.sleep(.5)
    raise AssertionError(f"staat er nog: {label!r}")


def tap_at(x, y):
    sh(f"input tap {x} {y}")
    time.sleep(.8)


def tap(label, **kw):
    n = see(label, **kw)
    tap_at(*n.center)
    return n


def tap_field(last=False):
    """Lege velden tonen hun hint niet in de dump, dus zoeken op soort."""
    see("", cls="EditText")
    fields = [n for n in nodes() if "EditText" in n.cls]
    tap_at(*fields[-1 if last else 0].center)


def write(text):
    sh("input text " + text.replace(" ", "%s"))
    time.sleep(.6)


def hide_keyboard():
    if "mInputShown=true" in sh("dumpsys input_method"):
        sh("input keyevent 4")
        time.sleep(.8)


def swipe(x1, y1, x2, y2, ms=300):
    sh(f"input swipe {x1} {y1} {x2} {y2} {ms}")
    time.sleep(1)


def drag(x, y1, y2):
    """Ingedrukt houden en dan slepen."""
    sh(f"input motionevent DOWN {x} {y1}")
    time.sleep(1)
    step_size = 30 if y2 > y1 else -30
    for y in range(y1, y2, step_size):
        sh(f"input motionevent MOVE {x} {y}")
    sh(f"input motionevent MOVE {x} {y2}")


def drop(x, y):
    sh(f"input motionevent UP {x} {y}")
    time.sleep(1.5)


def shot(name):
    time.sleep(.6)
    (OUT / f"{name}.png").write_bytes(adb("exec-out", "screencap", "-p", binary=True))


def open_app():
    sh(f"am start -W -n {PKG}/.MainActivity")
    time.sleep(2)


def home():
    sh("input keyevent 3")
    time.sleep(1.5)


def become_root():
    for _ in range(10):
        adb("root")
        time.sleep(3)
        adb("wait-for-device")
        if sh("id -u").strip() == "0":
            return
    sys.exit("Geen root op de emulator")


def set_clock(text):
    """text: MMDDhhmmYYYY.ss"""
    for _ in range(5):
        sh(f"date {text}")
        # Zonder root weigert Android dit stilletjes, en dan klopt geen enkele datum in de test.
        if sh("date +%m%d%H%M%Y").strip()[:6] == text[:6]:
            break
        become_root()
    else:
        sys.exit("De klok van de emulator is niet te zetten")
    # Zelf zetten stuurt geen bericht, zoals een echte klokwijziging dat wel doet.
    sh("am broadcast -a android.intent.action.TIME_SET")
    time.sleep(2)


def step(name):
    def wrap(fn):
        n = len(results) + 1
        try:
            fn()
            results.append((name, True, ""))
        except Exception as e:  # noqa: BLE001 - alles melden en doorgaan
            results.append((name, False, f"{type(e).__name__}: {e}"))
            try:
                shot(f"FOUT-{n:02}")
                (OUT / f"FOUT-{n:02}.txt").write_text(
                    "\n".join(f"{x.box} {x.cls} {x.label!r}" for x in nodes()))
                # Schone lei voor de volgende stap.
                sh("cmd statusbar collapse")
                sh(f"am force-stop {PKG}")
                open_app()
            except Exception:  # noqa: BLE001
                pass
        print(("OK   " if results[-1][1] else "FOUT ") + name, results[-1][2], flush=True)
        return fn
    return wrap


def check_button(title):
    return see(f"Afvinken: {title}")


become_root()
sh("settings put global auto_time 0")
sh("settings put global hide_error_dialogs 1")
sh("settings put system time_12_24 24")
set_clock("010410002027.00")  # maandag 4 januari 2027, 10:00
sh("settings put secure immersive_mode_confirmations confirmed")
adb("install", "-r", APK, check=True)


@step("Eerste start toont een leeg begin")
def _():
    # Een net gestarte emulator is soms nog zo druk dat de app niet meteen in beeld komt.
    for _ in range(3):
        open_app()
        try:
            see("Leg je eerste steen", timeout=40)
            break
        except AssertionError:
            print([n.label for n in nodes() if n.label][:20], flush=True)
            sh(f"am force-stop {PKG}")
    see("Leg je eerste steen")
    shot("01-leeg")


@step("Voorstel toevoegen: Bed opmaken")
def _():
    tap("Bed opmaken")
    see("Toevoegen")
    see("Elke dag")
    shot("02-bewerken")
    tap("Toevoegen")
    check_button("Bed opmaken")


@step("Afvinken en weer openzetten")
def _():
    tap("Afvinken: Bed opmaken")
    see("Weer openzetten: Bed opmaken")
    see("Alles klaar")
    see("1 dag op rij")
    tap("Weer openzetten: Bed opmaken")
    check_button("Bed opmaken")


@step("Taak met doel: 3 glazen water")
def _():
    tap("Nieuwe taak")
    see("", cls="EditText")
    write("Glas water")
    hide_keyboard()
    tap("\U0001F9F1")  # de standaardemoji
    tap_field()
    write("water")
    shot("03-emoji")
    hide_keyboard()
    tap("\U0001F4A7")
    tap("Kleur lucht")
    tap("Doel")
    tap("Meer", exact=True)
    tap_field()
    write("glazen")
    hide_keyboard()
    shot("04-doel")
    tap("Instellen")
    see("3 glazen")
    tap("Toevoegen")
    for n in (1, 2):
        tap("Eentje erbij: Glas water")
        see(f"{n}/3 glazen")
    shot("05-doel-bezig")
    tap("Eentje erbij: Glas water")
    see("Weer openzetten: Glas water")


@step("Wekelijkse taak met tag en stappen")
def _():
    tap("Nieuwe taak")
    write("Badkamer")
    hide_keyboard()
    tap("Herhalen")
    tap("Herhalen", cls="Switch")
    tap("Week", exact=True)
    tap("donderdag")
    see("op ma en do")
    tap("Langer interval")
    see("Elke 2 weken op ma en do")
    shot("06-herhalen")
    sh("input keyevent 4")
    time.sleep(1)
    tap("Tag")
    tap_field()
    write("Schoonmaken")
    hide_keyboard()
    tap("Tag maken")
    see("Schoonmaken")
    swipe(540, 1700, 540, 600)
    tap_field(last=True)
    write("Wastafel")
    sh("input keyevent 66")
    time.sleep(.6)
    write("Spiegel")
    sh("input keyevent 66")
    time.sleep(.6)
    hide_keyboard()
    shot("07-stappen")
    tap("Toevoegen", exact=True)
    see("0 van 2 stappen")


@step("Stappen afvinken maakt de taak klaar")
def _():
    tap_at(400, see("Badkamer").center[1])
    see("Wastafel")
    tap("Wastafel")
    shot("08-detail")
    tap("Spiegel")
    see("Weer openzetten")
    sh("input keyevent 4")
    time.sleep(1)
    see("2 van 2 stappen")


@step("Filteren op tag")
def _():
    tap("Schoonmaken", exact=False)
    gone("Bed opmaken")
    see("Badkamer")
    tap("Alles", exact=True)
    see("Bed opmaken")


@step("Ingedrukt houden en slepen, ook voor morgen")
def _():
    def order(a, b):
        return see(a).center[1] < see(b).center[1]

    tap("Nieuwe taak")
    write("Vitamine")
    hide_keyboard()
    tap("Herhalen")
    tap("Herhalen", cls="Switch")
    see("Elke dag")
    sh("input keyevent 4")
    time.sleep(1)
    tap("Toevoegen", exact=True)
    check_button("Vitamine")
    assert order("Bed opmaken", "Vitamine")
    y = see("Bed opmaken").center[1] - 60
    drag(400, see("Vitamine").center[1], y)
    shot("08b-slepen")
    drop(400, y)
    assert order("Vitamine", "Bed opmaken"), "niet versleept"
    assert order("Bed opmaken", "Glas water") and order("Glas water", "Badkamer")
    tap("dinsdag 5 januari")
    see("Morgen")
    assert order("Vitamine", "Bed opmaken"), "morgen niet dezelfde volgorde"
    shot("08c-morgen")
    tap("Naar vandaag")
    sh(f"am force-stop {PKG}")
    open_app()
    see("Bed opmaken", timeout=30)
    assert order("Vitamine", "Bed opmaken"), "volgorde niet bewaard"
    tap_at(400, see("Vitamine").center[1])
    tap("Verwijderen", exact=True)
    see("Annuleren")
    tap("Verwijderen", exact=True)
    gone("Vitamine")


@step("Vegen: overslaan en terug, daarna klaar")
def _():
    y = check_button("Bed opmaken").center[1]
    swipe(950, y, 100, y)
    see("Overgeslagen")
    see("De muur staat")  # de rest is klaar, overslaan telt niet mee
    see("1 dag op rij")
    shot("09-overgeslagen")
    swipe(950, y, 100, y)
    check_button("Bed opmaken")
    swipe(100, y, 950, y)
    see("Weer openzetten: Bed opmaken")
    see("De muur staat")
    shot("10-muur-staat")
    tap("Weer openzetten: Bed opmaken")


@step("Morgen bekijken kan, afvinken niet")
def _():
    tap("dinsdag 5 januari")
    see("Morgen")
    gone("Badkamer")
    tap("Afvinken: Bed opmaken")
    see("Afvinken kan op de dag zelf")
    check_button("Bed opmaken")
    tap("Naar vandaag")
    see("Vandaag")


@step("Week vooruit vegen: om de week klopt")
def _():
    n = see("woensdag 6 januari")
    swipe(950, n.center[1], 100, n.center[1])
    tap("maandag 11 januari")
    gone("Badkamer")
    swipe(950, n.center[1], 100, n.center[1])
    tap("maandag 18 januari")
    see("Badkamer")
    tap("Naar vandaag")


@step("Losse taak met tijd en herinnering")
def _():
    tap("Nieuwe taak")
    write("Mama bellen")
    hide_keyboard()
    tap("\U0001F9F1")
    see("Handig")
    shot("10b-alle-emoji")
    tap("Naar Vlaggen")
    see("\U0001F3C1")
    shot("10c-vlaggen")
    tap_field()
    write("eenhoorn")
    hide_keyboard()
    tap("\U0001F984")
    see("\U0001F984")
    tap("Tijd")
    see("OK", exact=True)
    shot("11-tijd")
    tap("OK", exact=True)
    see("09:00")
    tap("Datum")
    see("OK", exact=True)
    shot("12-datum")
    tap("5", exact=False) if find("5, dinsdag") is None else tap("5, dinsdag")
    tap("OK", exact=True)
    see("Morgen")
    tap("Herinnering")
    tap("Op tijd")
    tap("Allow", exact=True)
    see("Op tijd")
    shot("13-ingevuld")
    tap("Toevoegen", exact=True)
    gone("Toevoegen", exact=True)
    assert "granted=true" in sh(f"dumpsys package {PKG} | grep POST_NOTIFICATIONS")


@step("Widget op het startscherm zetten")
def _():
    tap("Meer", exact=True)
    shot("14-menu")
    tap("Widget", exact=True)
    see("Als telefoon")
    shot("14b-widget-paneel")
    tap("Op startscherm zetten")
    time.sleep(2)
    shot("15-widget-dialoog")
    tap("Add to home screen")
    time.sleep(2)
    home()
    see("Bed opmaken", timeout=20)
    shot("16-widget")
    assert "BrickWidget" in sh("dumpsys appwidget")


@step("Overgeslagen taak telt niet mee in de widget")
def _():
    see("2 van 3 klaar", exact=True)
    open_app()
    y = check_button("Bed opmaken").center[1]
    swipe(950, y, 100, y)
    see("Overgeslagen")
    home()
    see("2 van 2 klaar", exact=True)
    shot("16b-widget-overgeslagen")
    open_app()
    swipe(950, y, 100, y)
    check_button("Bed opmaken")
    home()
    see("2 van 3 klaar", exact=True)


@step("Kleur van de widget kiezen")
def _():
    for choice, name in (("Licht", "licht"), ("Als telefoon", "telefoon"), ("Donker", "donker")):
        open_app()
        tap("Meer", exact=True)
        tap("Widget", exact=True)
        tap(choice)
        sh("input keyevent 4")
        home()
        see("2 van 3 klaar", exact=True)
        shot(f"16c-widget-{name}")
        if choice == "Als telefoon":
            sh("cmd uimode night yes")
            time.sleep(3)
            shot("16c-widget-telefoon-nacht")
            sh("cmd uimode night no")
            time.sleep(2)


@step("Afvinken in de widget komt in de app")
def _():
    tap("Bed opmaken")
    time.sleep(2)
    shot("17-widget-klaar")
    open_app()
    see("Weer openzetten: Bed opmaken")
    shot("18-na-widget")


@step("Alles blijft bewaard na afsluiten")
def _():
    sh(f"am force-stop {PKG}")
    open_app()
    see("Weer openzetten: Bed opmaken", timeout=30)
    see("Badkamer")


@step("Middernacht: widget springt naar de nieuwe dag")
def _():
    home()
    set_clock("010423592027.52")
    time.sleep(16)
    see("Mama bellen", timeout=30)
    gone("Badkamer")
    shot("19-widget-nieuwe-dag")


@step("Herinnering komt op tijd, zonder dat de app open is")
def _():
    sh(f"am kill {PKG}")
    set_clock("010508592027.52")
    time.sleep(16)
    dump = sh("dumpsys notification --noredact")
    assert "Mama bellen" in dump, "geen melding"
    sh("cmd statusbar expand-notifications")
    time.sleep(2)
    shot("20-melding")


@step("Klaar in de melding vinkt af")
def _():
    if not find("Klaar", exact=True):
        n = see("Mama bellen")
        swipe(n.center[0], n.center[1], n.center[0], n.center[1] + 500)
    tap("Klaar", exact=True)
    time.sleep(2)
    sh("cmd statusbar collapse")
    open_app()
    see("Weer openzetten: Mama bellen")
    see("dinsdag 5 januari")
    shot("21-dinsdag")


@step("Na herstart staat de wekker er weer")
def _():
    sh(f"am broadcast -a android.intent.action.BOOT_COMPLETED -p {PKG}")
    time.sleep(3)
    assert "nl.brick.app.ALARM" in sh("dumpsys alarm")


@step("Losse taak die bleef liggen naar vandaag halen")
def _():
    tap("Weer openzetten: Mama bellen")
    check_button("Mama bellen")
    home()
    set_clock("010610002027.00")
    open_app()
    see("is blijven liggen")
    shot("22-blijven-liggen")
    tap("Naar vandaag")
    check_button("Mama bellen")
    gone("is blijven liggen")


@step("Bewerken: naam en ritme aanpassen")
def _():
    tap_at(400, check_button("Bed opmaken").center[1])
    tap("Bewerken")
    n = see("Bed opmaken", cls="EditText")
    tap_at(n.box[2] - 20, n.center[1])
    sh("input keyevent 123")
    write(" netjes")
    hide_keyboard()
    tap("Bewaren")
    check_button("Bed opmaken netjes")


@step("Sluiten met wijzigingen vraagt eerst")
def _():
    tap_at(400, check_button("Bed opmaken netjes").center[1])
    tap("Bewerken")
    tap("Kleur roze")
    tap("Sluiten")
    see("Wijzigingen weggooien?")
    shot("23-weggooien")
    tap("Weggooien", exact=True)
    check_button("Bed opmaken netjes")


@step("Alle taken: slepen en stoppen")
def _():
    tap("Meer", exact=True)
    tap("Alle taken")
    see("Sleep om de volgorde")
    shot("24-alle-taken")
    a, b = see("Bed opmaken netjes").center[1], see("Badkamer").center[1]
    assert a < b
    sh(f"input motionevent DOWN 952 {a}")
    for y in range(a, b + 61, 30):
        sh(f"input motionevent MOVE 952 {y}")
    shot("24b-slepen")
    sh(f"input motionevent UP 952 {b + 60}")
    time.sleep(1.5)
    assert see("Bed opmaken netjes").center[1] > see("Badkamer").center[1], "niet versleept"
    tap("Verwijderen: Bed opmaken netjes")
    see("Stoppen")
    shot("25-verwijderen")
    tap("Stoppen")
    gone("Bed opmaken netjes")
    sh("input keyevent 4")
    time.sleep(1)
    gone("Bed opmaken netjes")
    tap("maandag 4 januari")
    see("Bed opmaken")
    tap("Naar vandaag")


@step("Donkere modus en grote letters")
def _():
    sh("cmd uimode night yes")
    time.sleep(3)
    open_app()
    shot("26-donker")
    home()
    shot("27-widget-donker")
    sh("settings put system font_scale 1.5")
    time.sleep(3)
    open_app()
    shot("28-donker-groot")
    sh("cmd uimode night no")
    time.sleep(2)
    tap("Nieuwe taak")
    hide_keyboard()
    shot("29-bewerken-groot")
    sh("settings put system font_scale 1.0")
    tap("Sluiten")


@step("Zonder verbinding: rustig melden")
def _():
    open_app()
    gone("nieuwe versie klaar")
    tap("Meer", exact=True)
    tap("Bijwerken")
    see("Zoeken lukt nu niet")
    shot("30-geen-verbinding")
    sh("input keyevent 4")


@step("Bijwerken met de knop in de app")
def _():
    new = json.loads((UPDATES / "version.json").read_text())
    handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=UPDATES)
    server = http.server.ThreadingHTTPServer(("0.0.0.0", 8000), handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    sh(f"am force-stop {PKG}")
    open_app()
    see("Er staat een nieuwe versie klaar", timeout=30)
    shot("31-update-klaar")
    tap("Bijwerken")
    see(f"Versie {new['name']} staat klaar")
    shot("32-bijwerken")
    tap("Nu bijwerken")
    # Alleen de eerste keer: toestaan dat Brick apps installeert.
    tap("Allow from this source")
    shot("33-toestaan")
    sh("input keyevent 4")
    for _ in range(40):
        if f"versionName={new['name']}" in sh(f"dumpsys package {PKG}"):
            break
        time.sleep(1)
    else:
        raise AssertionError("niet bijgewerkt")
    time.sleep(3)
    assert "Brick is bijgewerkt" in sh("dumpsys notification --noredact"), "geen melding"
    open_app()
    see("Afvinken: Mama bellen", timeout=30)
    gone("nieuwe versie klaar")
    tap("Meer", exact=True)
    tap("Bijwerken")
    see("Je hebt de nieuwste versie")
    see(f"Je hebt nu versie {new['name']}")
    shot("34-bijgewerkt")
    sh("input keyevent 4")


@step("Geen crashes")
def _():
    log = sh("logcat -d -b crash")
    (OUT / "crash.log").write_text(log)
    assert PKG not in log, log[:600]
    errors = [x for x in sh("logcat -d -s flutter").splitlines() if "EXCEPTION" in x or "Error" in x]
    assert not errors, errors[:3]


ok = sum(r[1] for r in results)
lines = [f"{ok} van {len(results)} stappen goed", ""]
lines += [f"{'OK  ' if good else 'FOUT'} {name} {why}" for name, good, why in results]
(OUT / "resultaat.txt").write_text("\n".join(lines))
print("\n".join(lines))
bad = [f"{n}: {w}" for n, g, w in results if not g]
if bad:
    text = "%0A".join(x.replace("%", "%25").replace("\n", " ") for x in bad)
    print(f"::error title=e2e::{text[:3500]}")
    sys.exit(1)

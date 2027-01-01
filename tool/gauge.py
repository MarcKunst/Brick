"""Maakt res/drawable/widget_gauge.xml, het voorbeeld in de widgetkiezer.

Zelfde vorm als Gauge.brick in BrickWidget.kt: python3 tool/gauge.py
"""
from math import asin, cos, degrees, radians, sin
from pathlib import Path

MIDDLE, OUTER, INNER, START, SWEEP = 210, 206, 166, 135, 270


def brick(i, count):
    step = SWEEP / count
    a, b = START + i * step, START + (i + 1) * step
    width = INNER * radians(step)
    gap = min(10, width * .25)
    r = min(8, (width - gap) * .25)
    outer = degrees(asin((gap / 2 + r) / (OUTER - r)))
    inner = degrees(asin((gap / 2 + r) / (INNER + r)))

    def at(distance, angle, direction=0, radius=0):
        return "{:.2f},{:.2f}".format(*(
            MIDDLE + distance * f(radians(angle)) + radius * f(radians(direction)) for f in (cos, sin)))

    big = int(step - 2 * outer > 180)
    small = int(step - 2 * inner > 180)
    return (
        f"M{at(OUTER, a + outer)}A{OUTER},{OUTER} 0 {big} 1 {at(OUTER, b - outer)}"
        f"A{r},{r} 0 0 1 {at(OUTER - r, b - outer, b + 90, r)}"
        f"L{at(INNER + r, b - inner, b + 90, r)}A{r},{r} 0 0 1 {at(INNER, b - inner)}"
        f"A{INNER},{INNER} 0 {small} 0 {at(INNER, a + inner)}"
        f"A{r},{r} 0 0 1 {at(INNER + r, a + inner, a - 90, r)}"
        f"L{at(OUTER - r, a + outer, a - 90, r)}A{r},{r} 0 0 1 {at(OUTER, a + outer)}z")


if __name__ == "__main__":
    shapes = [(c, brick(i, 3)) for i, c in enumerate(["#FF8A6E", "#2B3845", "#2B3845"])]
    pile = iter(["#FF9CCB", "#4FD8B0", "#6DBBFF", "#FF8A6E", "#FFC233"])
    for y, widths in enumerate([[56], [34, 56], [56, 34]]):
        x = 163
        for w in widths:
            shapes.append((next(pile), f"M{x + 6},{330 + y * 28}h{w - 12}a6,6 0 0 1 6,6v12a6,6 0 0 1 -6,6"
                                       f"h-{w - 12}a6,6 0 0 1 -6,-6v-12a6,6 0 0 1 6,-6z"))
            x += w + 4
    body = "".join(f'    <path android:fillColor="{c}" android:pathData="{d}" />\n' for c, d in shapes)
    out = Path(__file__).parent.parent / "android/app/src/main/res/drawable/widget_gauge.xml"
    out.write_text(f"""<?xml version="1.0" encoding="utf-8"?>
<!-- Voorbeeld van de boog in de widgetkiezer. Gemaakt met tool/gauge.py. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="160dp"
    android:height="160dp"
    android:viewportWidth="420"
    android:viewportHeight="420">
{body}</vector>
""")

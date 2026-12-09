#!/usr/bin/env python3
"""Regenerate x00-splash-Logo.qml (the boot splash / login screen logo) from
the x00 pixel art, ~/.config/x00/branding/x00.pbm (make-x00-art.py writes it).
Each run of lit pixels in a row becomes one rectangle of the SVG path.

    ./make-splash-logo.py        then: ./install-system.sh
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
PBM = os.path.expanduser("~/.config/x00/branding/x00.pbm")
TEMPLATE = 'import QtQuick\nimport QtQuick.Shapes\n\n// x00: the boot splash and login screen wordmark, "x00" instead of\n// "omarchy". Installed over /usr/share/omarchy/default/splash/ui/Logo.qml by\n// x00-boot-brand (a pacman hook re-applies it after every Omarchy update and\n// rebuilds the boot images). Same interface as Omarchy\'s Logo.qml: a `color`\n// (the theme accent) and a size; the 35x16 pixel mark keeps its proportions,\n// centred in whatever box the splash gives it, and is shaded into the same\n// five bands from the accent as Omarchy\'s wordmark.\nItem {\n  id: logo\n\n  property color color\n\n  width: 810\n  height: 190\n\n  readonly property real unit: Math.min(width / 35, height / 16)\n  readonly property real markWidth: unit * 35\n  readonly property real markHeight: unit * 16\n\n  readonly property string wordmarkPath: "@PATH@"\n\n  // Omarchy\'s five-step lightness curve, on this mark\'s 16 rows.\n  readonly property var bands: {\n    const hue = color.hslHue < 0 ? 0 : color.hslHue\n    const l = color.hslLightness\n    const s = color.hslSaturation\n    const mid = Math.max(0.45, Math.min(0.72, l))\n    return [\n      { start: 0, end: 4, color: Qt.hsla(hue, s, Math.min(0.92, mid + (1 - mid) * 0.62), 1) },\n      { start: 4, end: 6, color: Qt.hsla(hue, s, Math.min(0.84, mid + (1 - mid) * 0.30), 1) },\n      { start: 6, end: 9, color: Qt.hsla(hue, s, mid, 1) },\n      { start: 9, end: 12, color: Qt.hsla(hue, s * 0.65, Math.max(0.28, mid * 0.66), 1) },\n      { start: 12, end: 16, color: Qt.hsla(hue, s * 0.50, Math.max(0.18, mid * 0.38), 1) }\n    ]\n  }\n\n  Item {\n    id: mark\n    width: logo.markWidth\n    height: logo.markHeight\n    anchors.centerIn: parent\n\n    Repeater {\n      model: logo.bands\n\n      Item {\n        required property var modelData\n\n        x: 0\n        y: mark.height * modelData.start / 16\n        width: mark.width\n        height: mark.height * modelData.end / 16 - y\n        clip: true\n\n        Shape {\n          y: -parent.y\n          width: mark.width\n          height: mark.height\n\n          ShapePath {\n            fillColor: modelData.color\n            strokeColor: "transparent"\n            fillRule: ShapePath.OddEvenFill\n            scale: Qt.size(logo.unit, logo.unit)\n\n            PathSvg {\n              path: logo.wordmarkPath\n            }\n          }\n        }\n      }\n    }\n  }\n}\n'


def main():
    tok = open(PBM).read().split()
    assert tok[0] == "P1", "x00.pbm must be a plain (P1) PBM"
    w, h = int(tok[1]), int(tok[2])
    bits = list(map(int, tok[3:3 + w * h]))
    parts = []
    for y in range(h):
        x = 0
        while x < w:
            if bits[y * w + x]:
                s = x
                while x < w and bits[y * w + x]:
                    x += 1
                parts.append(f"M{s} {y}h{x - s}v1h-{x - s}z")
            else:
                x += 1
    if (w, h) != (35, 16):
        raise SystemExit(f"x00.pbm is {w}x{h}; update the 35/16 sizes in the template")
    out = os.path.join(HERE, "x00-splash-Logo.qml")
    open(out, "w").write(TEMPLATE.replace("@PATH@", " ".join(parts)))
    print("wrote", out)


main()

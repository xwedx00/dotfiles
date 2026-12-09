import QtQuick
import QtQuick.Shapes

// x00: the boot splash and login screen wordmark, "x00" instead of
// "omarchy". Installed over /usr/share/omarchy/default/splash/ui/Logo.qml by
// x00-boot-brand (a pacman hook re-applies it after every Omarchy update and
// rebuilds the boot images). Same interface as Omarchy's Logo.qml: a `color`
// (the theme accent) and a size; the 35x16 pixel mark keeps its proportions,
// centred in whatever box the splash gives it, and is shaded into the same
// five bands from the accent as Omarchy's wordmark.
Item {
  id: logo

  property color color

  width: 810
  height: 190

  readonly property real unit: Math.min(width / 35, height / 16)
  readonly property real markWidth: unit * 35
  readonly property real markHeight: unit * 16

  readonly property string wordmarkPath: "M15 0h6v1h-6z M27 0h6v1h-6z M14 1h8v1h-8z M26 1h8v1h-8z M13 2h3v1h-3z M20 2h3v1h-3z M25 2h3v1h-3z M32 2h3v1h-3z M13 3h3v1h-3z M20 3h3v1h-3z M25 3h3v1h-3z M32 3h3v1h-3z M13 4h3v1h-3z M20 4h3v1h-3z M25 4h3v1h-3z M32 4h3v1h-3z M0 5h3v1h-3z M8 5h3v1h-3z M13 5h3v1h-3z M20 5h3v1h-3z M25 5h3v1h-3z M32 5h3v1h-3z M1 6h3v1h-3z M7 6h3v1h-3z M13 6h3v1h-3z M20 6h3v1h-3z M25 6h3v1h-3z M32 6h3v1h-3z M2 7h3v1h-3z M6 7h3v1h-3z M13 7h3v1h-3z M20 7h3v1h-3z M25 7h3v1h-3z M32 7h3v1h-3z M3 8h5v1h-5z M13 8h3v1h-3z M20 8h3v1h-3z M25 8h3v1h-3z M32 8h3v1h-3z M4 9h3v1h-3z M13 9h3v1h-3z M20 9h3v1h-3z M25 9h3v1h-3z M32 9h3v1h-3z M4 10h3v1h-3z M13 10h3v1h-3z M20 10h3v1h-3z M25 10h3v1h-3z M32 10h3v1h-3z M3 11h5v1h-5z M13 11h3v1h-3z M20 11h3v1h-3z M25 11h3v1h-3z M32 11h3v1h-3z M2 12h3v1h-3z M6 12h3v1h-3z M13 12h3v1h-3z M20 12h3v1h-3z M25 12h3v1h-3z M32 12h3v1h-3z M1 13h3v1h-3z M7 13h3v1h-3z M13 13h3v1h-3z M20 13h3v1h-3z M25 13h3v1h-3z M32 13h3v1h-3z M0 14h3v1h-3z M8 14h3v1h-3z M14 14h8v1h-8z M26 14h8v1h-8z M15 15h6v1h-6z M27 15h6v1h-6z"

  // Omarchy's five-step lightness curve, on this mark's 16 rows.
  readonly property var bands: {
    const hue = color.hslHue < 0 ? 0 : color.hslHue
    const l = color.hslLightness
    const s = color.hslSaturation
    const mid = Math.max(0.45, Math.min(0.72, l))
    return [
      { start: 0, end: 4, color: Qt.hsla(hue, s, Math.min(0.92, mid + (1 - mid) * 0.62), 1) },
      { start: 4, end: 6, color: Qt.hsla(hue, s, Math.min(0.84, mid + (1 - mid) * 0.30), 1) },
      { start: 6, end: 9, color: Qt.hsla(hue, s, mid, 1) },
      { start: 9, end: 12, color: Qt.hsla(hue, s * 0.65, Math.max(0.28, mid * 0.66), 1) },
      { start: 12, end: 16, color: Qt.hsla(hue, s * 0.50, Math.max(0.18, mid * 0.38), 1) }
    ]
  }

  Item {
    id: mark
    width: logo.markWidth
    height: logo.markHeight
    anchors.centerIn: parent

    Repeater {
      model: logo.bands

      Item {
        required property var modelData

        x: 0
        y: mark.height * modelData.start / 16
        width: mark.width
        height: mark.height * modelData.end / 16 - y
        clip: true

        Shape {
          y: -parent.y
          width: mark.width
          height: mark.height

          ShapePath {
            fillColor: modelData.color
            strokeColor: "transparent"
            fillRule: ShapePath.OddEvenFill
            scale: Qt.size(logo.unit, logo.unit)

            PathSvg {
              path: logo.wordmarkPath
            }
          }
        }
      }
    }
  }
}

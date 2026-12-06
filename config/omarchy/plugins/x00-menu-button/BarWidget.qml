import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// x00: Omarchy 4.6's menu button (omarchy.menu BarWidget.qml), wearing "x00"
// instead of the logo glyph. Same actions: left click toggles the menu, right
// click opens a terminal.
BarWidget {
  id: root
  moduleName: "x00.menu-button"

  implicitWidth: vertical ? barSize : label.implicitWidth + Style.space(16)
  implicitHeight: vertical ? label.implicitHeight + Style.space(12) : barSize

  Text {
    id: label
    anchors.centerIn: parent
    textFormat: Text.PlainText
    text: root.vertical ? "x\n0\n0" : "x00"
    horizontalAlignment: Text.AlignHCenter
    color: root.bar ? root.bar.barForeground : Commons.Color.foreground
    font.family: root.bar ? root.bar.fontFamily : Style.font.family
    font.pixelSize: Style.font.body
    font.bold: true
    opacity: mouse.containsMouse ? 1 : 0.9
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: function(m) {
      if (!root.bar) return
      if (m.button === Qt.RightButton) root.bar.run("xdg-terminal-exec")
      else if (!root.bar.shell || typeof root.bar.shell.toggle !== "function" || !root.bar.shell.toggle("omarchy.menu", JSON.stringify({ menu: "root" })))
        root.bar.run("omarchy-shell shell toggle omarchy.menu '{\"menu\":\"root\"}'")
    }
  }
}

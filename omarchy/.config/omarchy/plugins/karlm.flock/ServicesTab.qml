import QtQuick
import qs.Commons
import qs.Ui

// The Services tab: Flock's installed services, grouped as Flock groups them.
// Databases and the like start and stop with a switch; the core ones (web
// server, DNS, mail) cannot be stopped and only show whether they are up.
Column {
  id: tab

  required property var t
  property int cursor: -1

  function move(step) {
    if (t.services.length === 0) return
    cursor = cursor < 0 ? 0 : Math.max(0, Math.min(t.services.length - 1, cursor + step))
  }
  function activate() {
    if (cursor >= 0 && cursor < t.services.length) t.toggleService(t.services[cursor])
  }

  onVisibleChanged: if (!visible) cursor = -1
  spacing: Style.space(2)

  Repeater {
    model: tab.t.services

    Column {
      id: entry
      required property var modelData
      required property int index
      readonly property bool firstOfCategory: index === 0
        || tab.t.services[index - 1].category !== modelData.category

      width: tab.width
      spacing: Style.space(2)

      PanelSectionHeader {
        visible: entry.firstOfCategory
        topPadding: entry.index === 0 ? 0 : Style.space(8)
        text: entry.modelData.category
        foreground: tab.t.bar.foreground
        fontFamily: tab.t.bar.fontFamily
      }

      Rectangle {
        id: row
        readonly property bool hot: tab.cursor === entry.index || rowMouse.containsMouse
        readonly property bool up: entry.modelData.running

        width: parent.width
        implicitHeight: labels.implicitHeight + Style.space(10)
        radius: Style.cornerRadius > 0 ? Style.space(6) : 0
        color: hot ? Style.selectedFillFor(tab.t.bar.foreground, Color.accent) : "transparent"

        MouseArea {
          id: rowMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: entry.modelData.stoppable ? Qt.PointingHandCursor : Qt.ArrowCursor
          onEntered: tab.cursor = entry.index
          onClicked: tab.t.toggleService(entry.modelData)
        }

        Rectangle {
          id: dot
          width: Style.space(7)
          height: width
          radius: width / 2
          anchors.left: parent.left
          anchors.leftMargin: Style.space(6)
          anchors.verticalCenter: parent.verticalCenter
          color: row.up ? Color.accent
            : (entry.modelData.enabled ? tab.t.bar.urgent : "transparent")
          border.width: row.up || entry.modelData.enabled ? 0 : 1
          border.color: Qt.darker(tab.t.bar.foreground, 1.6)
        }

        Column {
          id: labels
          anchors.left: dot.right
          anchors.leftMargin: Style.space(8)
          anchors.right: control.left
          anchors.rightMargin: Style.space(6)
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(1)

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: entry.modelData.version !== ""
              ? entry.modelData.name + " " + entry.modelData.version : entry.modelData.name
            color: tab.t.bar.foreground
            opacity: row.up ? 1.0 : 0.6
            font.family: tab.t.bar.fontFamily
            font.pixelSize: Style.font.body
            elide: Text.ElideRight
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: {
              var state = !entry.modelData.stoppable ? tab.t.tr("services.alwaysOn")
                : (row.up ? tab.t.tr("services.running") : tab.t.tr("services.stopped"))
              return entry.modelData.port > 0
                ? state + " · " + tab.t.tr("services.port").arg(entry.modelData.port) : state
            }
            color: Qt.darker(tab.t.bar.foreground, 1.4)
            font.family: tab.t.bar.fontFamily
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
          }
        }

        ToggleSwitch {
          id: control
          visible: entry.modelData.stoppable
          anchors.right: parent.right
          anchors.rightMargin: Style.space(8)
          anchors.verticalCenter: parent.verticalCenter
          checked: row.up
          busy: tab.t.busyService === entry.modelData.id
          foreground: tab.t.bar.foreground
          onToggled: tab.t.toggleService(entry.modelData)
        }
      }
    }
  }
}

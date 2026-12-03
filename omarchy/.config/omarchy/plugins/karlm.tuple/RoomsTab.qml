import QtQuick
import Quickshell
import qs.Commons
import qs.Ui

// The Rooms tab: your personal room and your team's rooms, to join, copy a
// link to or favorite, and a field to create a team room.
Column {
  id: tab

  required property var t
  readonly property bool capturingKeys: createField.activeFocus
  property int cursor: -1

  function roomName(r) {
    if (r.name) return String(r.name)
    return r.kind === "personal" ? "Personal room" : String(r.slug)
  }
  function move(step) {
    if (t.rooms.length === 0) return
    cursor = cursor < 0 ? 0 : Math.max(0, Math.min(t.rooms.length - 1, cursor + step))
  }
  function activate() {
    if (cursor >= 0 && cursor < t.rooms.length) t.joinRoom(t.rooms[cursor])
  }
  function key(k) {
    if (k === "f" && cursor >= 0 && cursor < t.rooms.length) {
      var r = t.rooms[cursor]
      t.setFavorite("rooms", r.http_value || r.slug, !r.favorited)
    }
  }

  onVisibleChanged: if (!visible) cursor = -1

  spacing: Style.space(10)

  Text {
    visible: tab.t.rooms.length === 0
    width: parent.width
    textFormat: Text.PlainText
    text: "No rooms."
    color: Qt.darker(tab.t.bar.foreground, 1.4)
    font.family: tab.t.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
  }

  Column {
    id: list
    visible: tab.t.rooms.length > 0
    width: parent.width
    spacing: Style.space(2)

    Repeater {
      model: tab.t.rooms

      Rectangle {
        id: row
        required property var modelData
        required property int index
        readonly property bool current: tab.cursor === index || rowMouse.containsMouse
        readonly property int memberCount: modelData.members ? modelData.members.length : 0

        width: list.width
        implicitHeight: labels.implicitHeight + Style.space(10)
        radius: Style.cornerRadius > 0 ? Style.space(6) : 0
        color: current ? Style.selectedFillFor(tab.t.bar.foreground, Color.accent) : "transparent"

        MouseArea {
          id: rowMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onEntered: tab.cursor = row.index
          onClicked: tab.t.joinRoom(row.modelData)
        }

        Rectangle {
          id: activeDot
          width: Style.space(7)
          height: width
          radius: width / 2
          anchors.left: parent.left
          anchors.leftMargin: Style.space(6)
          anchors.verticalCenter: parent.verticalCenter
          color: row.modelData.active_call ? tab.t.bar.urgent : "transparent"
          border.width: row.modelData.active_call ? 0 : 1
          border.color: Qt.darker(tab.t.bar.foreground, 1.6)
        }

        Column {
          id: labels
          anchors.left: activeDot.right
          anchors.leftMargin: Style.space(8)
          anchors.right: actions.left
          anchors.rightMargin: Style.space(6)
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(1)

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: tab.roomName(row.modelData)
            color: tab.t.bar.foreground
            font.family: tab.t.bar.fontFamily
            font.pixelSize: Style.font.body
            elide: Text.ElideRight
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: {
              var parts = [row.modelData.kind === "personal" ? "personal" : "team"]
              if (row.modelData.active_call) parts.push("call in progress")
              if (row.memberCount > 0) parts.push(row.memberCount + " in the room")
              return parts.join(" · ")
            }
            color: Qt.darker(tab.t.bar.foreground, 1.4)
            font.family: tab.t.bar.fontFamily
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
          }
        }

        Row {
          id: actions
          anchors.right: parent.right
          anchors.rightMargin: Style.space(4)
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(2)

          Button {
            text: "Copy link"
            fontSize: Style.font.caption
            foreground: tab.t.bar.foreground
            fontFamily: tab.t.bar.fontFamily
            onClicked: {
              Quickshell.execDetached(["wl-copy", String(row.modelData.http_value || "")])
              tab.t.say("Room link copied")
            }
          }

          Button {
            text: String.fromCodePoint(row.modelData.favorited ? 0xF04CE : 0xF04D2)
            tooltipText: row.modelData.favorited ? "Unfavorite" : "Favorite"
            fontSize: Style.font.body
            foreground: tab.t.bar.foreground
            fontFamily: tab.t.bar.fontFamily
            onClicked: tab.t.setFavorite("rooms", row.modelData.http_value || row.modelData.slug, !row.modelData.favorited)
          }
        }
      }
    }
  }

  TextField {
    id: createField
    width: parent.width
    placeholderText: "New team room name, then Enter"
    foreground: tab.t.bar.foreground
    font.family: tab.t.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
    onAccepted: { tab.t.createRoom(text); text = ""; focus = false }
    Keys.onEscapePressed: focus = false
  }
}

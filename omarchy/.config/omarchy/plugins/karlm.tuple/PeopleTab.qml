import QtQuick
import qs.Commons
import qs.Ui

// The People tab: contacts with their presence, to call, favorite or remove,
// an invite by email, and your own other machines to call.
Column {
  id: tab

  required property var t
  readonly property bool capturingKeys: inviteField.activeFocus
  property int cursor: -1
  // Removing asks twice: the first click arms it for a few seconds.
  property string armedRemove: ""

  function move(step) {
    if (t.contacts.length === 0) return
    cursor = cursor < 0 ? 0 : Math.max(0, Math.min(t.contacts.length - 1, cursor + step))
  }
  function activate() {
    if (cursor >= 0 && cursor < t.contacts.length) callContact(t.contacts[cursor])
  }
  function key(k) {
    if (k === "f" && cursor >= 0 && cursor < t.contacts.length) {
      var c = t.contacts[cursor]
      t.setFavorite("contacts", c.email || c.name, !c.favorite)
    }
  }
  // Someone in a call is joined; anyone else is called, or added to the
  // call you are in.
  function callContact(c) {
    if (c.status === "in call") t.join(c.email || c.name)
    else if (t.inCall) t.addParticipant(c.email || c.name)
    else t.callPerson(c.email || c.name, c.name)
  }

  onVisibleChanged: if (!visible) cursor = -1

  spacing: Style.space(10)

  Timer {
    id: disarm
    interval: 3000
    onTriggered: tab.armedRemove = ""
  }

  Text {
    visible: tab.t.contacts.length === 0
    width: parent.width
    textFormat: Text.PlainText
    text: "No contacts yet."
    color: Qt.darker(tab.t.bar.foreground, 1.4)
    font.family: tab.t.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
  }

  Column {
    id: list
    visible: tab.t.contacts.length > 0
    width: parent.width
    spacing: Style.space(2)

    Repeater {
      model: tab.t.contacts

      Rectangle {
        id: row
        required property var modelData
        required property int index
        readonly property bool current: tab.cursor === index || rowMouse.containsMouse
        readonly property bool reachable: modelData.status === "available" || modelData.status === "idle"
          || modelData.status === "in call"

        width: list.width
        implicitHeight: labels.implicitHeight + Style.space(10)
        radius: Style.cornerRadius > 0 ? Style.space(6) : 0
        color: current ? Style.selectedFillFor(tab.t.bar.foreground, Color.accent) : "transparent"

        MouseArea {
          id: rowMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: row.reachable ? Qt.PointingHandCursor : Qt.ArrowCursor
          onEntered: tab.cursor = row.index
          onClicked: if (row.reachable) tab.callContact(row.modelData)
        }

        Rectangle {
          id: presenceDot
          width: Style.space(7)
          height: width
          radius: width / 2
          anchors.left: parent.left
          anchors.leftMargin: Style.space(6)
          anchors.verticalCenter: parent.verticalCenter
          color: row.modelData.status === "available" ? Color.accent
            : (row.modelData.status === "in call" ? tab.t.bar.urgent : "transparent")
          border.width: row.modelData.status === "available" || row.modelData.status === "in call" ? 0 : 1
          border.color: Qt.darker(tab.t.bar.foreground, 1.6)
        }

        Column {
          id: labels
          anchors.left: presenceDot.right
          anchors.leftMargin: Style.space(8)
          anchors.right: actions.left
          anchors.rightMargin: Style.space(6)
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(1)

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: row.modelData.name
            color: tab.t.bar.foreground
            font.family: tab.t.bar.fontFamily
            font.pixelSize: Style.font.body
            opacity: row.reachable ? 1.0 : 0.6
            elide: Text.ElideRight
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: row.modelData.status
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
            // Material Design star / star-outline, one glyph pair from one font.
            text: String.fromCodePoint(row.modelData.favorite ? 0xF04CE : 0xF04D2)
            tooltipText: row.modelData.favorite ? "Unfavorite" : "Favorite"
            fontSize: Style.font.body
            foreground: tab.t.bar.foreground
            fontFamily: tab.t.bar.fontFamily
            onClicked: tab.t.setFavorite("contacts", row.modelData.email || row.modelData.name, !row.modelData.favorite)
          }

          Button {
            // Hidden but still in the row, so the star never moves.
            opacity: row.current || tab.armedRemove === row.modelData.id ? 1 : 0
            enabled: opacity > 0
            text: tab.armedRemove === row.modelData.id ? "Remove?" : "✕"
            tooltipText: "Remove contact"
            fontSize: Style.font.caption
            foreground: tab.armedRemove === row.modelData.id ? tab.t.bar.urgent : tab.t.bar.foreground
            fontFamily: tab.t.bar.fontFamily
            onClicked: {
              if (tab.armedRemove === row.modelData.id) {
                tab.armedRemove = ""
                tab.t.removeContact(row.modelData)
              } else {
                tab.armedRemove = row.modelData.id
                disarm.restart()
              }
            }
          }
        }
      }
    }
  }

  TextField {
    id: inviteField
    width: parent.width
    placeholderText: "Invite someone by email, then Enter"
    foreground: tab.t.bar.foreground
    font.family: tab.t.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
    onAccepted: { tab.t.invite(text); text = ""; focus = false }
    Keys.onEscapePressed: focus = false
  }

  PanelSectionHeader {
    visible: tab.t.machines.length > 0
    text: "Your machines"
    foreground: tab.t.bar.foreground
    fontFamily: tab.t.bar.fontFamily
  }

  Flow {
    visible: tab.t.machines.length > 0
    width: parent.width
    spacing: Style.space(6)

    Repeater {
      model: tab.t.machines

      Button {
        required property var modelData
        readonly property string machineId: String(modelData.id || modelData.machine_id || "")
        text: String(modelData.name || modelData.hostname || modelData.platform || machineId)
        tooltipText: "Call this machine"
        fontSize: Style.font.bodySmall
        foreground: tab.t.bar.foreground
        fontFamily: tab.t.bar.fontFamily
        bordered: true
        onClicked: tab.t.callPerson(machineId, text)
      }
    }
  }
}

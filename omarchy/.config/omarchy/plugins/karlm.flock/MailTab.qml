import QtQuick
import qs.Commons
import qs.Ui

// The Mail tab: the mail Flock caught, newest first. Opening one shows its
// plain text here; its HTML opens in the browser.
Column {
  id: tab

  required property var t
  property int cursor: -1
  property bool armedClear: false

  function move(step) {
    if (t.mails.length === 0) return
    cursor = cursor < 0 ? 0 : Math.max(0, Math.min(t.mails.length - 1, cursor + step))
    var row = rows.itemAt(cursor)
    if (row) flick.ensureVisible(row)
  }
  function activate() {
    if (!t.mailOpen && cursor >= 0 && cursor < t.mails.length) t.openMail(t.mails[cursor])
  }
  function key(k) {
    if (t.mailOpen && k === "h") t.openMailHtml()
  }

  onVisibleChanged: if (!visible) { cursor = -1; armedClear = false }
  spacing: Style.space(10)

  Timer {
    id: disarm
    interval: 3000
    onTriggered: tab.armedClear = false
  }

  Text {
    visible: tab.t.mails.length === 0 && !tab.t.mailOpen
    width: parent.width
    textFormat: Text.PlainText
    text: tab.t.tr("mail.empty")
    color: Qt.darker(tab.t.bar.foreground, 1.4)
    font.family: tab.t.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
  }

  // --- The list -----------------------------------------------------------------
  Flickable {
    id: flick
    visible: tab.t.mails.length > 0 && !tab.t.mailOpen
    width: parent.width
    height: Math.min(list.implicitHeight, Style.space(380))
    contentHeight: list.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    function ensureVisible(item) {
      if (item.y < contentY) contentY = item.y
      else if (item.y + item.height > contentY + height) contentY = item.y + item.height - height
    }

    Column {
      id: list
      width: flick.width
      spacing: Style.space(2)

      Repeater {
        id: rows
        model: tab.t.mails

        Rectangle {
          id: row
          required property var modelData
          required property int index
          readonly property bool hot: tab.cursor === index || rowMouse.containsMouse

          width: list.width
          implicitHeight: labels.implicitHeight + Style.space(10)
          radius: Style.cornerRadius > 0 ? Style.space(6) : 0
          color: hot ? Style.selectedFillFor(tab.t.bar.foreground, Color.accent) : "transparent"

          MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: tab.cursor = row.index
            onClicked: tab.t.openMail(row.modelData)
          }

          Column {
            id: labels
            anchors.left: parent.left
            anchors.leftMargin: Style.space(8)
            anchors.right: parent.right
            anchors.rightMargin: Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(1)

            Item {
              width: parent.width
              implicitHeight: subject.implicitHeight

              Text {
                id: subject
                anchors.left: parent.left
                anchors.right: when.left
                anchors.rightMargin: Style.space(8)
                textFormat: Text.PlainText
                text: row.modelData.subject
                color: tab.t.bar.foreground
                font.family: tab.t.bar.fontFamily
                font.pixelSize: Style.font.body
                elide: Text.ElideRight
              }

              Text {
                id: when
                anchors.right: parent.right
                anchors.baseline: subject.baseline
                textFormat: Text.PlainText
                text: tab.t.formatDate(row.modelData.date)
                color: Qt.darker(tab.t.bar.foreground, 1.4)
                font.family: tab.t.bar.fontFamily
                font.pixelSize: Style.font.caption
              }
            }

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: row.modelData.inbox !== "" ? row.modelData.inbox + " · " + row.modelData.from : row.modelData.from
              color: Qt.darker(tab.t.bar.foreground, 1.4)
              font.family: tab.t.bar.fontFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
            }
          }
        }
      }
    }
  }

  Button {
    visible: tab.t.mails.length > 0 && !tab.t.mailOpen
    anchors.right: parent.right
    text: tab.armedClear ? tab.t.tr("mail.clearConfirm") : tab.t.tr("mail.clear")
    fontSize: Style.font.bodySmall
    foreground: tab.armedClear ? tab.t.bar.urgent : tab.t.bar.foreground
    fontFamily: tab.t.bar.fontFamily
    bordered: true
    onClicked: {
      if (tab.armedClear) { tab.armedClear = false; tab.t.clearMail() }
      else { tab.armedClear = true; disarm.restart() }
    }
  }

  // --- One message --------------------------------------------------------------
  Column {
    visible: !!tab.t.mailOpen
    width: parent.width
    spacing: Style.space(8)

    Text {
      width: parent.width
      wrapMode: Text.Wrap
      textFormat: Text.PlainText
      text: tab.t.mailOpen ? tab.t.mailOpen.subject : ""
      color: tab.t.bar.foreground
      font.family: tab.t.bar.fontFamily
      font.pixelSize: Style.font.subtitle
      font.bold: true
    }

    Text {
      width: parent.width
      wrapMode: Text.Wrap
      textFormat: Text.PlainText
      text: tab.t.mailOpen
        ? tab.t.mailOpen.from + " → " + tab.t.mailOpen.to + " · " + tab.t.formatDate(tab.t.mailOpen.date) : ""
      color: Qt.darker(tab.t.bar.foreground, 1.4)
      font.family: tab.t.bar.fontFamily
      font.pixelSize: Style.font.caption
    }

    PanelSeparator { width: parent.width }

    Flickable {
      width: parent.width
      height: Math.min(body.implicitHeight, Style.space(320))
      contentHeight: body.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      interactive: contentHeight > height

      Text {
        id: body
        width: parent.width
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        text: tab.t.mailOpen ? (tab.t.mailOpen.text.trim() || tab.t.tr("mail.noText")) : ""
        color: tab.t.bar.foreground
        font.family: tab.t.bar.fontFamily
        font.pixelSize: Style.font.bodySmall
      }
    }

    Row {
      anchors.right: parent.right
      spacing: Style.space(6)

      Button {
        text: tab.t.tr("mail.back")
        fontSize: Style.font.bodySmall
        foreground: tab.t.bar.foreground
        fontFamily: tab.t.bar.fontFamily
        bordered: true
        onClicked: tab.t.mailOpen = null
      }

      Button {
        visible: !!tab.t.mailOpen && tab.t.mailOpen.html !== ""
        text: tab.t.tr("mail.html")
        fontSize: Style.font.bodySmall
        foreground: tab.t.bar.foreground
        fontFamily: tab.t.bar.fontFamily
        bordered: true
        onClicked: tab.t.openMailHtml()
      }
    }
  }
}

import QtQuick
import qs.Commons
import qs.Ui

// The Sites tab: every linked and parked site, to open in the browser, copy,
// open the folder of, or move to another installed PHP version.
Column {
  id: tab

  required property var t
  property int cursor: -1
  property int dropdownsOpen: 0
  readonly property bool capturingKeys: dropdownsOpen > 0

  function current() { return cursor >= 0 && cursor < t.sites.length ? t.sites[cursor] : null }
  function move(step) {
    if (t.sites.length === 0) return
    cursor = cursor < 0 ? 0 : Math.max(0, Math.min(t.sites.length - 1, cursor + step))
    var row = rows.itemAt(cursor)
    if (row) flick.ensureVisible(row)
  }
  function activate() { var s = current(); if (s) t.openSite(s) }
  function key(k) {
    var s = current()
    if (!s) return
    if (k === "y") t.copyUrl(s)
    else if (k === "f") t.openFolder(s)
  }

  onVisibleChanged: if (!visible) cursor = -1
  spacing: Style.space(10)

  Text {
    visible: tab.t.sites.length === 0
    width: parent.width
    wrapMode: Text.WordWrap
    textFormat: Text.PlainText
    text: tab.t.tr("sites.empty")
    color: Qt.darker(tab.t.bar.foreground, 1.4)
    font.family: tab.t.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
  }

  Flickable {
    id: flick
    visible: tab.t.sites.length > 0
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
        model: tab.t.sites

        Rectangle {
          id: row
          required property var modelData
          required property int index
          readonly property bool hot: tab.cursor === index || rowMouse.containsMouse

          width: list.width
          implicitHeight: Math.max(labels.implicitHeight, actions.implicitHeight) + Style.space(10)
          radius: Style.cornerRadius > 0 ? Style.space(6) : 0
          color: hot ? Style.selectedFillFor(tab.t.bar.foreground, Color.accent) : "transparent"

          MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: row.modelData.url !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
            onEntered: tab.cursor = row.index
            onClicked: tab.t.openSite(row.modelData)
          }

          Text {
            id: lock
            anchors.left: parent.left
            anchors.leftMargin: Style.space(6)
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(16)
            textFormat: Text.PlainText
            // md-lock / md-lock-open-variant
            text: String.fromCodePoint(row.modelData.secured ? 0xF033E : 0xF0FC6)
            color: row.modelData.secured ? Color.accent : Qt.darker(tab.t.bar.foreground, 1.6)
            font.family: tab.t.bar.fontFamily
            font.pixelSize: Style.font.bodySmall
          }

          Column {
            id: labels
            anchors.left: lock.right
            anchors.leftMargin: Style.space(6)
            anchors.right: actions.left
            anchors.rightMargin: Style.space(6)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(1)

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: row.modelData.domain || row.modelData.name
              color: tab.t.bar.foreground
              font.family: tab.t.bar.fontFamily
              font.pixelSize: Style.font.body
              elide: Text.ElideRight
            }

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: {
                var bits = []
                if (row.modelData.type !== "node" && row.modelData.php !== "")
                  bits.push(tab.t.tr("sites.php").arg(row.modelData.php))
                if (row.modelData.node !== "") bits.push(tab.t.tr("sites.node").arg(row.modelData.node))
                return bits.join(" · ")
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

            // Only worth showing with more than one PHP installed.
            Dropdown {
              id: phpPick
              visible: row.modelData.type !== "node" && tab.t.phpVersions.length > 1
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(120)
              showLabel: false
              value: row.modelData.phpPinned ? row.modelData.php : ""
              options: {
                var o = [{ value: "", label: tab.t.tr("sites.defaultPhp").arg(tab.t.defaultPhp) }]
                for (var i = 0; i < tab.t.phpVersions.length; i++)
                  o.push({ value: tab.t.phpVersions[i], label: tab.t.tr("sites.php").arg(tab.t.phpVersions[i]) })
                return o
              }
              foreground: tab.t.bar.foreground
              fontFamily: tab.t.bar.fontFamily
              onPopupOpenChanged: tab.dropdownsOpen += popupOpen ? 1 : -1
              onChanged: function(v) { tab.t.setSitePhp(row.modelData, v) }
            }

            Button {
              text: String.fromCodePoint(0xF018F) // md-content-copy
              tooltipText: tab.t.tr("sites.copy")
              fontSize: Style.font.body
              foreground: tab.t.bar.foreground
              fontFamily: tab.t.bar.fontFamily
              onClicked: tab.t.copyUrl(row.modelData)
            }

            Button {
              text: String.fromCodePoint(0xF0770) // md-folder-open
              tooltipText: tab.t.tr("sites.folder")
              fontSize: Style.font.body
              foreground: tab.t.bar.foreground
              fontFamily: tab.t.bar.fontFamily
              onClicked: tab.t.openFolder(row.modelData)
            }
          }
        }
      }
    }
  }
}

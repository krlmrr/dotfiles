import QtQuick
import qs.Commons
import qs.Ui

// The Settings tab: Tuple's own settings (`tuple settings` / `tuple set`, the
// only way to change them on Linux), the account, and the daemon.
Column {
  id: tab

  required property var t
  readonly property bool capturingKeys: false

  spacing: Style.space(10)

  Toggle {
    width: parent.width
    label: "Start calls muted"
    description: "Join every call with your microphone off"
    checked: tab.t.settings["start-calls-muted"] === "1"
    foreground: tab.t.bar.foreground
    fontFamily: tab.t.bar.fontFamily
    titleSize: Style.font.bodySmall
    onClicked: tab.t.setSetting("start-calls-muted", checked ? "0" : "1")
  }

  Toggle {
    width: parent.width
    label: "Annotation overlay"
    description: "Draw annotations over your screen while you share it"
    checked: tab.t.settings["overlay"] === "1"
    foreground: tab.t.bar.foreground
    fontFamily: tab.t.bar.fontFamily
    titleSize: Style.font.bodySmall
    onClicked: tab.t.setSetting("overlay", checked ? "0" : "1")
  }

  PanelSectionHeader {
    text: "Screen capture"
    foreground: tab.t.bar.foreground
    fontFamily: tab.t.bar.fontFamily
  }

  ButtonGroup {
    width: parent.width
    options: [
      { value: "auto", label: "Auto" },
      { value: "portal", label: "Portal", tooltip: "PipeWire through the desktop portal (Wayland)" },
      { value: "x11", label: "X11" }
    ]
    value: tab.t.settings["capture"] || "auto"
    fontSize: Style.font.bodySmall
    foreground: tab.t.bar.foreground
    fontFamily: tab.t.bar.fontFamily
    focusable: false
    onChanged: function(v) { tab.t.setSetting("capture", v) }
  }

  PanelSectionHeader {
    text: "On someone else's screen"
    foreground: tab.t.bar.foreground
    fontFamily: tab.t.bar.fontFamily
  }

  ButtonGroup {
    width: parent.width
    options: [
      { value: "annotation", label: "Draw" },
      { value: "control", label: "Control" }
    ]
    value: tab.t.settings["guest-mode"] || "annotation"
    fontSize: Style.font.bodySmall
    foreground: tab.t.bar.foreground
    fontFamily: tab.t.bar.fontFamily
    focusable: false
    onChanged: function(v) { tab.t.setSetting("guest-mode", v) }
  }

  PanelSeparator {
    foreground: tab.t.bar.foreground
  }

  Text {
    width: parent.width
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    text: {
      var lines = []
      if (tab.t.user.email) lines.push("Signed in as " + tab.t.user.email)
      if (tab.t.appVersion) lines.push("Tuple " + tab.t.appVersion
        + (tab.t.updateVersion ? " · " + tab.t.updateVersion + " available, run dot update" : ""))
      return lines.join("\n")
    }
    color: Qt.darker(tab.t.bar.foreground, 1.4)
    font.family: tab.t.bar.fontFamily
    font.pixelSize: Style.font.caption
  }

  Flow {
    width: parent.width
    spacing: Style.space(6)

    Button {
      text: "Restart Tuple"
      fontSize: Style.font.bodySmall
      foreground: tab.t.bar.foreground
      fontFamily: tab.t.bar.fontFamily
      bordered: true
      onClicked: tab.t.restartDaemon()
    }

    Button {
      text: "Stop Tuple"
      fontSize: Style.font.bodySmall
      foreground: tab.t.bar.foreground
      fontFamily: tab.t.bar.fontFamily
      bordered: true
      onClicked: tab.t.stopDaemon()
    }

    Button {
      visible: !tab.t.signedOut
      text: "Sign out"
      fontSize: Style.font.bodySmall
      foreground: tab.t.bar.urgent
      fontFamily: tab.t.bar.fontFamily
      bordered: true
      onClicked: tab.t.signOut()
    }
  }
}

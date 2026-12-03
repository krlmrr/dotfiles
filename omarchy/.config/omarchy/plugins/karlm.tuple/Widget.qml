import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

Panel {
  id: root
  moduleName: "karlm.tuple"
  ipcTarget: "karlm.tuple"

  readonly property string phoneIcon: String.fromCodePoint(0xF03F2)
  readonly property string mutedIcon: String.fromCodePoint(0xF036D)
  readonly property string sharingIcon: String.fromCodePoint(0xF1483)

  property bool daemonRunning: false
  property bool signedOut: false
  property bool inCall: false
  property bool muted: false
  property bool sharing: false
  property bool holdingIdle: false
  property string callUrl: ""
  property string notice: ""
  property var contacts: []
  property var sinks: []
  property var sources: []
  property string defaultSink: ""
  property string defaultSource: ""
  property bool cursorActive: false
  property int cursorIndex: 0

  readonly property bool showLogo: !inCall || (!muted && !sharing)
  readonly property string barIcon:!inCall ? phoneIcon : (sharing ? sharingIcon : (muted ? mutedIcon : phoneIcon))
  readonly property string statusText: {
    if (!daemonRunning) return "Offline"
    if (signedOut) return "Signed out"
    if (!inCall) return "Available"
    var parts = ["In a call"]
    if (muted) parts.push("muted")
    if (sharing) parts.push("sharing")
    return parts.join(" · ")
  }

  onInCallChanged: {
    if (inCall) {
      if (!idleHoldProc.running) idleHoldProc.running = true
    } else if (holdingIdle) {
      releaseIdle()
    }
  }

  function releaseIdle() {
    holdingIdle = false
    Quickshell.execDetached(["omarchy-shell", "idle", "enable"])
  }

  function tuple(args) {
    Quickshell.execDetached(["tuple"].concat(args))
    refreshSoon.restart()
  }

  function say(text) {
    notice = text
    noticeTimer.restart()
  }

  function refresh() {
    if (!statusProc.running) statusProc.running = true
    if (!callStateProc.running) callStateProc.running = true
    if (root.opened && root.daemonRunning && !root.signedOut && !contactsProc.running) contactsProc.running = true
    if (root.opened && !audioProc.running) audioProc.running = true
  }

  function parseAudio(text) {
    var outputs = []
    var inputs = []
    var lines = String(text || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var f = lines[i].split("\t")
      if (f[0] === "default-sink") defaultSink = f[1] || ""
      else if (f[0] === "default-source") defaultSource = f[1] || ""
      else if (f[0] === "sink" && f.length >= 3) outputs.push({ name: f[1], label: f[2] })
      else if (f[0] === "source" && f.length >= 3) inputs.push({ name: f[1], label: f[2] })
    }
    sinks = outputs
    sources = inputs
  }

  function setSink(name) {
    defaultSink = name
    Quickshell.execDetached(["bash", "-c", "pactl set-default-sink \"$1\"; pactl list sink-inputs | awk '/^Sink Input #/{id=substr($3,2)} /application\\.(process\\.binary|name) = \"[Tt]uple/{print id}' | while read -r i; do pactl move-sink-input \"$i\" \"$1\"; done", "_", name])
  }

  function setSource(name) {
    defaultSource = name
    Quickshell.execDetached(["bash", "-c", "pactl set-default-source \"$1\"; pactl list source-outputs | awk '/^Source Output #/{id=substr($3,2)} /application\\.(process\\.binary|name) = \"[Tt]uple/{print id}' | while read -r i; do pactl move-source-output \"$i\" \"$1\"; done", "_", name])
  }

  function contactStatus(contact) {
    var status = String(contact.status || "").replace(/_/g, " ")
    if (status === "online" || status === "available") return contact.idle ? "idle" : "available"
    if (status === "busy" || status === "in call") return "in call"
    return status || "unavailable"
  }

  function parseContacts(text) {
    var list = []
    var parsed = []
    try {
      parsed = JSON.parse(String(text || "[]"))
    } catch (e) {
      parsed = []
    }
    for (var i = 0; i < parsed.length; i++) {
      var c = parsed[i]
      list.push({ id: String(c.id), email: c.email, name: c.full_name || c.short_name || c.email, status: contactStatus(c), favorite: !!c.favorited })
    }
    list.sort(function(a, b) {
      if (a.favorite !== b.favorite) return a.favorite ? -1 : 1
      var rank = { "available": 0, "in call": 1 }
      var ra = rank[a.status] !== undefined ? rank[a.status] : 2
      var rb = rank[b.status] !== undefined ? rank[b.status] : 2
      if (ra !== rb) return ra - rb
      return a.name.localeCompare(b.name)
    })
    contacts = list
    cursorIndex = Math.min(cursorIndex, Math.max(0, list.length - 1))
  }

  function startDaemon() {
    Quickshell.execDetached(["tuple", "start"])
    say("Starting Tuple…")
    refreshSoon.restart()
  }

  function signIn() {
    Quickshell.execDetached(["tuple", "login"])
    say("Finish signing in in your browser…")
    refreshSoon.restart()
  }

  function newCall() {
    if (!newProc.running) newProc.running = true
    say("Starting a call…")
  }

  function joinFromClipboard() {
    if (!clipboardProc.running) clipboardProc.running = true
  }

  function joinUrl(text) {
    var m = String(text || "").match(/https?:\/\/\S*tuple\S*/)
    if (!m) {
      say("No Tuple link on your clipboard")
      return
    }
    tuple(["call", "join", m[0]])
    inCall = true
    say("Joining…")
  }

  function callContact(contact) {
    tuple(["call", "start", contact.email || contact.name])
    inCall = true
    say("Calling " + contact.name + "…")
  }

  function toggleMute() {
    if (!inCall) return
    tuple(["call", muted ? "unmute" : "mute"])
    muted = !muted
  }

  function toggleShare() {
    if (!inCall) return
    tuple([sharing ? "unshare" : "share"])
    say(sharing ? "Stopping share…" : "Pick a screen to share…")
  }

  function endCall() {
    tuple(["call", "leave"])
    inCall = false
    muted = false
    sharing = false
    callUrl = ""
    say("Call ended")
  }

  function copyCallUrl() {
    if (!callUrl) return
    Quickshell.execDetached(["wl-copy", callUrl])
    say("Call link copied")
  }

  onOpenedChanged: {
    if (!opened) return
    cursorActive = false
    cursorIndex = 0
    refresh()
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Process {
    id: statusProc
    command: ["pgrep", "-x", "tuple"]
    onExited: function(exitCode) {
      root.daemonRunning = exitCode === 0
      if (!root.daemonRunning) {
        root.signedOut = false
        root.inCall = false
        root.muted = false
        root.sharing = false
      }
    }
  }

  Process {
    id: callStateProc
    command: ["bash", "-c", "tuple state --format json 2>/dev/null | jq -r 'if .in_call == true then \"in-call\" else empty end, if (.user.id // 0) == 0 then \"signed-out\" else empty end'; pw-link -l 2>/dev/null | grep -q 'tuple:input' && echo sharing; true"]
    stdout: StdioCollector {
      onStreamFinished: {
        var out = String(text || "")
        var connected = out.indexOf("in-call") !== -1
        root.signedOut = out.indexOf("signed-out") !== -1
        if (root.signedOut) root.contacts = []
        root.sharing = connected && out.indexOf("sharing") !== -1
        if (connected === root.inCall) return
        root.inCall = connected
        if (!connected) {
          root.muted = false
          root.callUrl = ""
        }
      }
    }
  }

  Process {
    id: idleHoldProc
    command: ["bash", "-c", "omarchy-shell idle status 2>/dev/null | grep -q '\"stayAwake\":false' && omarchy-shell idle disable >/dev/null && echo held"]
    stdout: StdioCollector {
      onStreamFinished: {
        if (String(text || "").indexOf("held") === -1) return
        root.holdingIdle = true
        if (!root.inCall) root.releaseIdle()
      }
    }
  }

  Process {
    id: contactsProc
    command: ["tuple", "contacts", "list", "--format", "json"]
    stdout: StdioCollector {
      onStreamFinished: root.parseContacts(text)
    }
  }

  Process {
    id: audioProc
    command: ["bash", "-c", "printf 'default-sink\\t%s\\n' \"$(pactl get-default-sink)\"; printf 'default-source\\t%s\\n' \"$(pactl get-default-source)\"; pactl list sinks | awk -F': ' '/^[ \\t]+Name:/{n=$2} /^[ \\t]+Description:/{print \"sink\\t\" n \"\\t\" $2}'; pactl list sources | awk -F': ' '/^[ \\t]+Name:/{n=$2} /^[ \\t]+Description:/{if (n !~ /\\.monitor$/) print \"source\\t\" n \"\\t\" $2}'"]
    stdout: StdioCollector {
      onStreamFinished: root.parseAudio(text)
    }
  }

  Process {
    id: clipboardProc
    command: ["wl-paste", "--no-newline"]
    stdout: StdioCollector {
      onStreamFinished: root.joinUrl(text)
    }
  }

  Process {
    id: newProc
    command: ["bash", "-c", "out=$(tuple new 2>&1); if [[ $out == *'already joining'* ]]; then tuple call leave >/dev/null 2>&1; sleep 1; out=$(tuple new 2>&1); fi; printf '%s\\n' \"$out\""]
    stdout: StdioCollector {
      onStreamFinished: {
        var output = String(text || "")
        var m = output.match(/https?:\/\/\S+/)
        if (!m) {
          root.say(output.trim().split("\n")[0] || "Couldn't start a call")
          return
        }
        root.callUrl = m[0]
        root.inCall = true
        Quickshell.execDetached(["wl-copy", root.callUrl])
        root.say("Call started, link copied")
      }
    }
  }

  Timer {
    interval: root.opened ? 3000 : 10000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  Timer {
    id: refreshSoon
    interval: 800
    onTriggered: root.refresh()
  }

  Timer {
    id: noticeTimer
    interval: 4000
    onTriggered: root.notice = ""
  }

  Component {
    id: logoIcon
    Item {
      TupleLogo {
        x: (parent.width - width) / 2
        y: (parent.height - height) / 2
        iconSize: button.iconSize
        color: button.active && button.useActiveColor ? button.activeColor : button.foreground
      }
    }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.barIcon
    // The Tuple logo, except while muted or sharing in a call: those glyphs
    // show a state worth seeing at a glance.
    iconComponent: root.showLogo ? logoIcon : null
    active: root.inCall
    tooltipText: "Tuple: " + root.statusText
    onPressed: function(b) {
      if (b === Qt.RightButton && root.inCall) root.toggleMute()
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(380))
    contentHeight: panel.fittedContentHeight(column.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onMoveRequested: function(dx, dy) {
        if (root.contacts.length === 0) return
        if (!root.cursorActive) { root.cursorActive = true; return }
        var step = dy !== 0 ? dy : dx
        root.cursorIndex = Math.max(0, Math.min(root.contacts.length - 1, root.cursorIndex + step))
      }
      onActivateRequested: {
        if (root.cursorActive && root.cursorIndex < root.contacts.length) root.callContact(root.contacts[root.cursorIndex])
      }
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t) {
        var k = String(t).toLowerCase()
        if (!root.daemonRunning) {
          if (k === "o") root.startDaemon()
          return
        }
        if (root.signedOut) {
          if (k === "l") root.signIn()
          return
        }
        if (k === "n") root.newCall()
        if (k === "j") root.joinFromClipboard()
        if (k === "m") root.toggleMute()
        if (k === "s") root.toggleShare()
        if (k === "e") root.endCall()
        if (k === "c") root.copyCallUrl()
      }

      Column {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.space(14)

        Item {
          width: parent.width
          implicitHeight: Math.max(heroIcon.implicitHeight, heroLabels.implicitHeight)

          TupleLogo {
            visible: root.showLogo
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            iconSize: Style.font.display
            color: root.bar.foreground
            opacity: root.daemonRunning ? 1.0 : 0.5
          }

          Text {
            id: heroIcon
            visible: !root.showLogo
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: root.barIcon
            color: root.bar.foreground
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.display
            opacity: root.daemonRunning ? 1.0 : 0.5
          }

          Column {
            id: heroLabels
            anchors.left: heroIcon.right
            anchors.leftMargin: Style.space(14)
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            Text {
              text: "Tuple"
              color: root.bar.foreground
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
              elide: Text.ElideRight
              width: parent.width
            }

            Text {
              textFormat: Text.PlainText
              text: root.notice || root.statusText
              color: Qt.darker(root.bar.foreground, 1.4)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              font.letterSpacing: 1.2
              font.capitalization: Font.AllUppercase
              elide: Text.ElideRight
              width: parent.width
            }
          }
        }

        Button {
          visible: !root.daemonRunning
          text: "Start Tuple"
          fontSize: Style.font.bodySmall
          foreground: root.bar.foreground
          fontFamily: root.bar.fontFamily
          bordered: true
          onClicked: root.startDaemon()
        }

        Button {
          visible: root.daemonRunning && root.signedOut
          text: "Sign in"
          fontSize: Style.font.bodySmall
          foreground: root.bar.foreground
          fontFamily: root.bar.fontFamily
          bordered: true
          onClicked: root.signIn()
        }

        Flow {
          visible: root.daemonRunning && !root.signedOut
          width: parent.width
          spacing: Style.space(6)

          Button {
            visible: !root.inCall
            text: "New call"
            fontSize: Style.font.bodySmall
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
            bordered: true
            onClicked: root.newCall()
          }

          Button {
            visible: !root.inCall
            text: "Join link"
            fontSize: Style.font.bodySmall
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
            bordered: true
            onClicked: root.joinFromClipboard()
          }

          Button {
            visible: root.inCall
            text: root.muted ? "Unmute" : "Mute"
            fontSize: Style.font.bodySmall
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
            bordered: true
            onClicked: root.toggleMute()
          }

          Button {
            visible: root.inCall
            text: root.sharing ? "Stop sharing" : "Share screen"
            fontSize: Style.font.bodySmall
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
            bordered: true
            onClicked: root.toggleShare()
          }

          Button {
            visible: root.inCall && root.callUrl !== ""
            text: "Copy link"
            fontSize: Style.font.bodySmall
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
            bordered: true
            onClicked: root.copyCallUrl()
          }

          Button {
            visible: root.inCall
            text: "End call"
            fontSize: Style.font.bodySmall
            foreground: root.bar.urgent
            fontFamily: root.bar.fontFamily
            bordered: true
            onClicked: root.endCall()
          }
        }

        PanelSeparator {
          visible: root.daemonRunning
          foreground: root.bar.foreground
        }

        Column {
          visible: root.daemonRunning && root.sinks.length > 0
          width: parent.width
          spacing: Style.space(2)

          Text {
            text: "Output"
            color: Qt.darker(root.bar.foreground, 1.4)
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.caption
            font.bold: true
            font.letterSpacing: 1.2
            font.capitalization: Font.AllUppercase
          }

          Repeater {
            model: root.sinks

            Rectangle {
              id: sinkRow
              required property var modelData
              readonly property bool selected: modelData.name === root.defaultSink

              width: parent.width
              implicitHeight: sinkLabel.implicitHeight + Style.space(10)
              radius: Style.cornerRadius > 0 ? Style.space(6) : 0
              color: sinkMouse.containsMouse ? Style.selectedFillFor(root.bar.foreground, Color.accent) : "transparent"

              Text {
                id: sinkLabel
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Style.space(8)
                anchors.rightMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: (sinkRow.selected ? "● " : "○ ") + sinkRow.modelData.label
                color: root.bar.foreground
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.bodySmall
                font.bold: sinkRow.selected
                elide: Text.ElideRight
              }

              MouseArea {
                id: sinkMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.setSink(sinkRow.modelData.name)
              }
            }
          }
        }

        Column {
          visible: root.daemonRunning && root.sources.length > 0
          width: parent.width
          spacing: Style.space(2)

          Text {
            text: "Microphone"
            color: Qt.darker(root.bar.foreground, 1.4)
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.caption
            font.bold: true
            font.letterSpacing: 1.2
            font.capitalization: Font.AllUppercase
          }

          Repeater {
            model: root.sources

            Rectangle {
              id: sourceRow
              required property var modelData
              readonly property bool selected: modelData.name === root.defaultSource

              width: parent.width
              implicitHeight: sourceLabel.implicitHeight + Style.space(10)
              radius: Style.cornerRadius > 0 ? Style.space(6) : 0
              color: sourceMouse.containsMouse ? Style.selectedFillFor(root.bar.foreground, Color.accent) : "transparent"

              Text {
                id: sourceLabel
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Style.space(8)
                anchors.rightMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: (sourceRow.selected ? "● " : "○ ") + sourceRow.modelData.label
                color: root.bar.foreground
                font.family: root.bar.fontFamily
                font.pixelSize: Style.font.bodySmall
                font.bold: sourceRow.selected
                elide: Text.ElideRight
              }

              MouseArea {
                id: sourceMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.setSource(sourceRow.modelData.name)
              }
            }
          }
        }

        PanelSeparator {
          visible: root.daemonRunning && root.sinks.length > 0
          foreground: root.bar.foreground
        }

        Text {
          visible: root.daemonRunning && root.contacts.length === 0
          width: parent.width
          textFormat: Text.PlainText
          text: root.signedOut ? "Signed out of Tuple. Sign in to see your contacts." : "No contacts yet."
          color: Qt.darker(root.bar.foreground, 1.4)
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.bodySmall
        }

        Column {
          id: contactList
          visible: root.daemonRunning && root.contacts.length > 0
          width: parent.width
          spacing: Style.space(2)

          Repeater {
            model: root.contacts

            Rectangle {
              id: row
              required property var modelData
              required property int index
              readonly property bool current: root.cursorActive && root.cursorIndex === index
              readonly property bool reachable: modelData.status === "available"

              width: contactList.width
              implicitHeight: labels.implicitHeight + Style.space(10)
              radius: Style.cornerRadius > 0 ? Style.space(6) : 0
              color: current ? Style.selectedFillFor(root.bar.foreground, Color.accent) : "transparent"

              Rectangle {
                id: presenceDot
                width: Style.space(7)
                height: width
                radius: width / 2
                anchors.left: parent.left
                anchors.leftMargin: Style.space(6)
                anchors.verticalCenter: parent.verticalCenter
                color: row.reachable ? Color.accent : (row.modelData.status === "in call" ? root.bar.urgent : "transparent")
                border.width: row.reachable || row.modelData.status === "in call" ? 0 : 1
                border.color: Qt.darker(root.bar.foreground, 1.6)
              }

              Column {
                id: labels
                anchors.left: presenceDot.right
                anchors.leftMargin: Style.space(8)
                anchors.right: parent.right
                anchors.rightMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(1)

                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: (row.modelData.favorite ? "★ " : "") + row.modelData.name
                  color: root.bar.foreground
                  font.family: root.bar.fontFamily
                  font.pixelSize: Style.font.body
                  opacity: row.reachable ? 1.0 : 0.6
                  elide: Text.ElideRight
                }

                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: row.modelData.status
                  color: Qt.darker(root.bar.foreground, 1.4)
                  font.family: root.bar.fontFamily
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideRight
                }
              }

              MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: row.reachable ? Qt.PointingHandCursor : Qt.ArrowCursor
                onEntered: { root.cursorActive = true; root.cursorIndex = row.index }
                onClicked: if (row.reachable) root.callContact(row.modelData)
              }
            }
          }
        }

        Text {
          visible: root.daemonRunning
          width: parent.width
          textFormat: Text.PlainText
          text: root.signedOut ? "l sign in" : root.inCall ? "m mute · s share · c copy link · e end" : "n new call · j join link · ↵ call contact"
          color: Qt.darker(root.bar.foreground, 1.6)
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.caption
          horizontalAlignment: Text.AlignRight
        }
      }
    }
  }
}

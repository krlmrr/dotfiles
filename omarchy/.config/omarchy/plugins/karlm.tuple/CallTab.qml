import QtQuick
import qs.Commons
import qs.Ui

// The Call tab: an incoming call to answer, a call to start or join, the
// controls for the call you are in, and the audio devices Tuple uses.
Column {
  id: tab

  required property var t
  readonly property bool capturingKeys: joinField.activeFocus || titleField.activeFocus
    || summaryField.activeFocus || addDropdown.popupOpen
    || sinkDropdown.popupOpen || sourceDropdown.popupOpen

  // Reactions, as `tuple call react --help` lists them.
  readonly property var sounds: [
    { value: "airhorn", label: "📯", tooltip: "Airhorn" },
    { value: "trombone", label: "🎺", tooltip: "Sad trombone" },
    { value: "flute", label: "🪈", tooltip: "Flute" }
  ]
  readonly property var emoji: [
    { value: "thumbs-up", label: "👍" },
    { value: "plus-one", label: "+1" },
    { value: "thumbs-down", label: "👎" },
    { value: "clap", label: "👏" },
    { value: "laugh", label: "😂" },
    { value: "heart", label: "❤️" },
    { value: "tada", label: "🎉" },
    { value: "wow", label: "😮" }
  ]
  readonly property var animations: [
    { value: "ship-it", label: "Ship it" },
    { value: "table-flip", label: "Table flip" },
    { value: "this-is-fine", label: "This is fine" }
  ]

  spacing: Style.space(12)

  Connections {
    target: tab.t
    function onCallTitleChanged() { if (!titleField.activeFocus) titleField.text = tab.t.callTitle }
    function onCallSummaryChanged() { if (!summaryField.activeFocus) summaryField.text = tab.t.callSummary }
  }

  // --- Ringing ---------------------------------------------------------------
  Rectangle {
    visible: tab.t.ringing
    width: parent.width
    implicitHeight: ringRow.implicitHeight + Style.space(16)
    radius: Style.cornerRadius > 0 ? Style.space(8) : 0
    color: Style.selectedFillFor(tab.t.bar.foreground, Color.accent)

    Row {
      id: ringRow
      anchors.verticalCenter: parent.verticalCenter
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.margins: Style.space(10)
      spacing: Style.space(10)

      Text {
        width: parent.width - acceptButton.width - parent.spacing
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: tab.t.callerName + " is calling"
        color: tab.t.bar.foreground
        font.family: tab.t.bar.fontFamily
        font.pixelSize: Style.font.body
        font.bold: true
        elide: Text.ElideRight
      }

      Button {
        id: acceptButton
        text: "Accept"
        fontSize: Style.font.bodySmall
        foreground: tab.t.bar.foreground
        fontFamily: tab.t.bar.fontFamily
        bordered: true
        onClicked: tab.t.accept()
      }
    }
  }

  // --- Not in a call ---------------------------------------------------------
  Flow {
    visible: !tab.t.inCall && !tab.t.ringing
    width: parent.width
    spacing: Style.space(6)

    Button {
      text: "New call"
      tooltipText: "Start a call in your personal room and copy its link"
      fontSize: Style.font.bodySmall
      foreground: tab.t.bar.foreground
      fontFamily: tab.t.bar.fontFamily
      bordered: true
      onClicked: tab.t.newCall()
    }

    Button {
      text: "Join link"
      tooltipText: "Join the Tuple link on your clipboard"
      fontSize: Style.font.bodySmall
      foreground: tab.t.bar.foreground
      fontFamily: tab.t.bar.fontFamily
      bordered: true
      onClicked: tab.t.joinFromClipboard()
    }
  }

  TextField {
    id: joinField
    visible: !tab.t.inCall && !tab.t.ringing
    width: parent.width
    placeholderText: "Join a person or a room link, then Enter"
    foreground: tab.t.bar.foreground
    font.family: tab.t.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
    onAccepted: { tab.t.join(text); text = ""; focus = false }
    Keys.onEscapePressed: focus = false
  }

  // --- In a call ---------------------------------------------------------------
  TextField {
    id: titleField
    visible: tab.t.inCall
    width: parent.width
    placeholderText: "Call title, then Enter"
    foreground: tab.t.bar.foreground
    font.family: tab.t.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
    onAccepted: { tab.t.setCallField("title", text); focus = false }
    Keys.onEscapePressed: { text = tab.t.callTitle; focus = false }
  }

  TextField {
    id: summaryField
    visible: tab.t.inCall
    width: parent.width
    placeholderText: "Summary, then Enter"
    foreground: tab.t.bar.foreground
    font.family: tab.t.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
    onAccepted: { tab.t.setCallField("summary", text); focus = false }
    Keys.onEscapePressed: { text = tab.t.callSummary; focus = false }
  }

  PanelSectionHeader {
    visible: tab.t.inCall
    text: "On the call"
    foreground: tab.t.bar.foreground
    fontFamily: tab.t.bar.fontFamily
  }

  Column {
    visible: tab.t.inCall
    width: parent.width
    spacing: Style.space(2)

    Repeater {
      model: tab.t.participants

      Item {
        required property var modelData
        width: parent.width
        implicitHeight: Math.max(nameText.implicitHeight, removeButton.implicitHeight)

        Text {
          id: nameText
          anchors.left: parent.left
          anchors.right: removeButton.left
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: (parent.modelData.muted ? tab.t.mutedIcon + " " : "● ") + parent.modelData.name + (parent.modelData.isSelf ? " (you)" : "")
          color: tab.t.bar.foreground
          font.family: tab.t.bar.fontFamily
          font.pixelSize: Style.font.bodySmall
          elide: Text.ElideRight
        }

        Button {
          id: removeButton
          visible: !parent.modelData.isSelf
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          text: "Remove"
          fontSize: Style.font.caption
          foreground: tab.t.bar.foreground
          fontFamily: tab.t.bar.fontFamily
          onClicked: tab.t.removeParticipant(parent.modelData.email || parent.modelData.name)
        }
      }
    }
  }

  Dropdown {
    id: addDropdown
    visible: tab.t.inCall && options.length > 1
    width: parent.width
    showLabel: false
    fontFamily: tab.t.bar.fontFamily
    value: ""
    options: {
      var on = {}
      for (var i = 0; i < tab.t.participants.length; i++) on[tab.t.participants[i].email] = true
      var list = [{ value: "", label: "Add someone to the call…" }]
      for (var j = 0; j < tab.t.contacts.length; j++) {
        var c = tab.t.contacts[j]
        if (!on[c.email]) list.push({ value: c.email, label: c.name + " · " + c.status })
      }
      return list
    }
    onChanged: function(v) {
      if (v) tab.t.addParticipant(v)
      value = ""
    }
  }

  Flow {
    visible: tab.t.inCall
    width: parent.width
    spacing: Style.space(6)

    Button {
      text: tab.t.muted ? "Unmute" : "Mute"
      active: tab.t.muted
      fontSize: Style.font.bodySmall
      foreground: tab.t.bar.foreground
      fontFamily: tab.t.bar.fontFamily
      bordered: true
      onClicked: tab.t.toggleMute()
    }

    Button {
      text: tab.t.sharing ? "Stop sharing" : "Share screen"
      active: tab.t.sharing
      fontSize: Style.font.bodySmall
      foreground: tab.t.bar.foreground
      fontFamily: tab.t.bar.fontFamily
      bordered: true
      onClicked: tab.t.toggleShare()
    }

    Button {
      visible: tab.t.cameras.length > 0
      text: tab.t.webcamOn ? "Stop webcam" : "Webcam"
      active: tab.t.webcamOn
      fontSize: Style.font.bodySmall
      foreground: tab.t.bar.foreground
      fontFamily: tab.t.bar.fontFamily
      bordered: true
      onClicked: tab.t.toggleWebcam()
    }

    Button {
      text: tab.t.handRaised ? "Lower hand" : "Raise hand"
      active: tab.t.handRaised
      fontSize: Style.font.bodySmall
      foreground: tab.t.bar.foreground
      fontFamily: tab.t.bar.fontFamily
      bordered: true
      onClicked: tab.t.toggleHand()
    }
  }

  PanelSectionHeader {
    visible: tab.t.inCall
    text: "React"
    foreground: tab.t.bar.foreground
    fontFamily: tab.t.bar.fontFamily
  }

  Flow {
    visible: tab.t.inCall
    width: parent.width
    spacing: Style.space(4)

    Repeater {
      model: tab.emoji.concat(tab.sounds)

      Button {
        required property var modelData
        text: modelData.label
        tooltipText: modelData.tooltip || modelData.value
        fontSize: Style.font.body
        foreground: tab.t.bar.foreground
        fontFamily: tab.t.bar.fontFamily
        onClicked: tab.t.react(modelData.value)
      }
    }
  }

  Flow {
    visible: tab.t.inCall
    width: parent.width
    spacing: Style.space(4)

    Repeater {
      model: tab.animations

      Button {
        required property var modelData
        text: modelData.label
        fontSize: Style.font.caption
        foreground: tab.t.bar.foreground
        fontFamily: tab.t.bar.fontFamily
        bordered: true
        onClicked: tab.t.react(modelData.value)
      }
    }
  }

  Flow {
    visible: tab.t.inCall
    width: parent.width
    spacing: Style.space(6)

    Button {
      visible: tab.t.callUrl !== "" || tab.t.personalUrl !== ""
      text: "Copy link"
      fontSize: Style.font.bodySmall
      foreground: tab.t.bar.foreground
      fontFamily: tab.t.bar.fontFamily
      bordered: true
      onClicked: tab.t.copyCallUrl()
    }

    Button {
      text: "Leave call"
      fontSize: Style.font.bodySmall
      foreground: tab.t.bar.urgent
      fontFamily: tab.t.bar.fontFamily
      bordered: true
      onClicked: tab.t.leave()
    }
  }

  // --- Devices ------------------------------------------------------------------
  PanelSeparator {
    foreground: tab.t.bar.foreground
  }

  Dropdown {
    id: sinkDropdown
    visible: tab.t.sinks.length > 0
    width: parent.width
    label: "Output"
    fontFamily: tab.t.bar.fontFamily
    options: tab.t.sinks
    value: tab.t.defaultSink
    onChanged: function(v) { tab.t.setSink(v) }
  }

  Dropdown {
    id: sourceDropdown
    visible: tab.t.sources.length > 0
    width: parent.width
    label: "Microphone"
    fontFamily: tab.t.bar.fontFamily
    options: tab.t.sources
    value: tab.t.defaultSource
    onChanged: function(v) { tab.t.setSource(v) }
  }
}

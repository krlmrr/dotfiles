import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// Tuple in the bar: the state comes live from `tuple state follow`, and the
// panel's tabs (People, Rooms, Call, Settings) drive the rest of the CLI.
// Capture is left out: the Linux client has no transcription models yet.
Panel {
  id: root
  moduleName: "karlm.tuple"
  ipcTarget: "karlm.tuple"

  readonly property string mutedIcon: String.fromCodePoint(0xF036D)
  readonly property string sharingIcon: String.fromCodePoint(0xF1483)

  // --- State from the daemon ------------------------------------------------
  property bool daemonRunning: false
  property bool signedOut: false
  property var user: ({})
  property var call: null
  property bool inCallFlag: false
  property string appVersion: ""
  // Checked against Tuple's release server each time the panel opens: the
  // daemon's own available_update_version stays null on Linux.
  property string latestVersion: ""
  property string installedVersion: ""
  readonly property bool updateAvailable: latestVersion !== "" && installedVersion !== ""
    && latestVersion !== installedVersion
  property string contactsStamp: ""
  // False until the first state arrives: a call already under way when the
  // shell starts is not announced as a fresh join.
  property bool stateLoaded: false
  // From `tuple call start` until it returns: the daemon may already count
  // a call that is ringing out as in_call.
  readonly property bool calling: outgoingProc.running

  // The call timer counts from the call's own start, so it stays right
  // across a shell restart or when joining a call already under way. Until
  // the call says when it started, it counts from when the widget saw it.
  property real joinedAt: 0
  property real now: Date.now()
  readonly property real callStartedAt: {
    var t = call && call.started_at ? Date.parse(call.started_at) : NaN
    return isNaN(t) ? joinedAt : t
  }
  readonly property string callDuration: {
    if (!inCall || callStartedAt <= 0) return ""
    var total = Math.max(0, Math.floor((now - callStartedAt) / 1000))
    var h = Math.floor(total / 3600)
    var m = Math.floor(total / 60) % 60
    var sec = total % 60
    var pad = function(n) { return (n < 10 ? "0" : "") + n }
    return h > 0 ? h + ":" + pad(m) + ":" + pad(sec) : m + ":" + pad(sec)
  }

  readonly property string callState: call ? String(call.state || "") : ""
  readonly property string callDirection: call ? String(call.direction || "") : ""
  // A ringing call shows up as a call that is not yet active. The exact shape
  // is unconfirmed on Linux, so both spellings are accepted; logCall() keeps
  // what the daemon really sends.
  readonly property bool ringing: call !== null && callDirection !== "outgoing" && !calling
    && (callState === "ringing" || callState === "incoming"
        || (callDirection === "incoming" && !inCallFlag && callState !== "active"))
  readonly property bool inCall: inCallFlag && !ringing
  readonly property string callId: call ? String(call.id || call.call_id || "") : ""
  readonly property string callTitle: call ? String(call.title || "") : ""
  readonly property string callSummary: call ? String(call.summary || "") : ""
  readonly property var participants: normalizeParticipants(call)
  readonly property string callerName: {
    for (var i = 0; i < participants.length; i++)
      if (!participants[i].isSelf) return participants[i].name
    return call && call.caller ? String(call.caller.full_name || call.caller.short_name || call.caller) : "Someone"
  }

  // Mute and sharing come from the call when it says so; until then the
  // widget keeps what it last asked for.
  property bool localMuted: false
  property bool pwSharing: false
  readonly property bool muted: {
    if (call && call.muted !== undefined) return !!call.muted
    for (var i = 0; i < participants.length; i++)
      if (participants[i].isSelf && participants[i].muted !== undefined) return !!participants[i].muted
    return localMuted
  }
  readonly property bool sharing: {
    if (call && call.sharer_user_id !== undefined && call.sharer_user_id !== null)
      return String(call.sharer_user_id) === String(user.id)
    return pwSharing
  }
  // Someone on the call, you or anyone else, is sharing a screen: emoji and
  // animated reactions show on the shared screen, so they need one.
  readonly property bool anyoneSharing: {
    if (call && call.sharer_user_id !== undefined && call.sharer_user_id !== null && call.sharer_user_id !== 0)
      return true
    return sharing
  }
  property bool webcamOn: false
  property bool handRaised: false

  // --- Lists, read when the panel opens or the daemon says they changed -----
  property var contacts: []
  property var rooms: []
  property var machines: []
  property var cameras: []
  property var settings: ({})
  property string personalUrl: ""
  property string callUrl: ""

  property var sinks: []
  property var sources: []
  property string defaultSink: ""
  property string defaultSource: ""

  // --- Panel ------------------------------------------------------------------
  property string tab: "people"
  readonly property var tabs: [
    { value: "people", label: "People" },
    { value: "rooms", label: "Rooms" },
    { value: "call", label: "Call" },
    { value: "settings", label: "Settings" }
  ]
  property string notice: ""
  property bool holdingIdle: false
  property string notifiedCallId: ""
  property string lastLoggedCall: ""

  readonly property bool showLogo: !inCall || (!muted && !sharing)
  readonly property string barIcon: sharing ? sharingIcon : (muted ? mutedIcon : "")
  readonly property string statusText: {
    if (!daemonRunning) return "Offline"
    if (signedOut) return "Signed out"
    if (ringing) return callerName + " is calling"
    if (calling) return "Calling " + outgoingProc.callee + "…"
    if (!inCall) return "Available"
    var parts = ["In a call"]
    if (muted) parts.push("muted")
    if (sharing) parts.push("sharing")
    if (handRaised) parts.push("hand raised")
    return parts.join(" · ")
  }

  // Who was on the call at the last state, by id, to tell joins from leaves.
  property var knownParticipants: ({})

  function notify(title, body, sound) {
    Quickshell.execDetached(["notify-send", "-a", "Tuple", "-i", "tuple", "-t", "5000", title, body || ""])
    if (sound) playSound(sound)
  }

  // From the freedesktop sound theme, played on the default output.
  function playSound(name) {
    Quickshell.execDetached(["pw-play", "/usr/share/sounds/freedesktop/stereo/" + name + ".oga"])
  }

  function names(list) {
    if (list.length <= 2) return list.join(" and ")
    return list.slice(0, -1).join(", ") + " and " + list[list.length - 1]
  }

  // The people already there are announced with the join, not one by one.
  function announceJoin() {
    var others = []
    var known = {}
    for (var i = 0; i < participants.length; i++) {
      var p = participants[i]
      if (p.isSelf) continue
      known[p.id || p.email || p.name] = p.name
      others.push(p.name)
    }
    knownParticipants = known
    notify("You joined a Tuple call", others.length > 0 ? "With " + names(others) : "No one else is here yet", "complete")
  }

  onCallingChanged: {
    if (calling || !inCall) return
    joinedAt = Date.now()
    announceJoin()
  }

  onParticipantsChanged: {
    if (!inCall || calling) return
    var now = {}
    var joined = []
    for (var i = 0; i < participants.length; i++) {
      var p = participants[i]
      if (p.isSelf) continue
      var key = p.id || p.email || p.name
      now[key] = p.name
      if (knownParticipants[key] === undefined) joined.push(p.name)
    }
    var left = []
    for (var k in knownParticipants)
      if (now[k] === undefined) left.push(knownParticipants[k])
    knownParticipants = now
    if (joined.length > 0) notify(names(joined) + " joined the call", "", "device-added")
    if (left.length > 0) notify(names(left) + " left the call", "", "device-removed")
  }

  onInCallChanged: {
    joinedAt = inCall ? Date.now() : 0
    now = Date.now()
    if (inCall) {
      if (!idleHoldProc.running) idleHoldProc.running = true
      tab = "call"
      // A call ringing out is announced once it connects (onCallingChanged).
      if (!calling && stateLoaded) announceJoin()
    } else {
      // Just a sound: the end of a call needs no notification. An
      // unanswered call gets the busy tone instead.
      if (!calling && stateLoaded) playSound("bell")
      knownParticipants = {}
      if (holdingIdle) releaseIdle()
      localMuted = false
      webcamOn = false
      handRaised = false
      callUrl = ""
    }
  }

  onRingingChanged: {
    if (ringing && callId !== notifiedCallId) {
      notifiedCallId = callId
      tab = "call"
      notifyProc.command = ["bash", "-c",
        "a=$(notify-send -a Tuple -i tuple -u critical -A accept=Accept -w 'Tuple call' \"$1 is calling you\"); " +
        "[ \"$a\" = accept ] && tuple call accept ${2:+--call \"$2\"}", "_", callerName, callId]
      notifyProc.running = true
      ringProc.running = true
    } else if (!ringing) {
      if (notifyProc.running) notifyProc.running = false
      ringProc.running = false
    }
  }

  onOpenedChanged: {
    if (!opened) return
    // People by default; the call while there is one.
    tab = inCall || ringing || calling ? "call" : "people"
    refreshLists()
    if (!audioProc.running) audioProc.running = true
    if (!updateCheckProc.running) updateCheckProc.running = true
  }


  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // --- Helpers ------------------------------------------------------------------
  function say(text) {
    notice = text
    noticeTimer.restart()
  }

  function releaseIdle() {
    holdingIdle = false
    Quickshell.execDetached(["omarchy-shell", "idle", "enable"])
  }

  function normalizeParticipants(c) {
    var list = []
    var raw = c && c.participants ? c.participants : []
    for (var i = 0; i < raw.length; i++) {
      var p = raw[i]
      if (typeof p !== "object" || p === null) p = { name: String(p) }
      var person = p.user || p
      var id = String(person.id || p.user_id || p.participant_id || "")
      list.push({
        id: id,
        name: String(person.full_name || person.short_name || person.name || person.email || "Someone"),
        email: String(person.email || ""),
        muted: p.muted,
        isSelf: id !== "" && id === String(user.id)
      })
    }
    return list
  }

  // Keep every new call shape the daemon sends, so a field the widget
  // guesses at can be checked against a real call.
  function logCall(c) {
    if (!c) return
    var json = JSON.stringify(c)
    if (json === lastLoggedCall) return
    lastLoggedCall = json
    Quickshell.execDetached(["bash", "-c",
      "d=\"${XDG_CACHE_HOME:-$HOME/.cache}/karlm.tuple\"; mkdir -p \"$d\"; " +
      "printf '%s\\n' \"$1\" >> \"$d/calls.jsonl\"; tail -n 200 \"$d/calls.jsonl\" > \"$d/calls.tmp\" && mv \"$d/calls.tmp\" \"$d/calls.jsonl\"",
      "_", json])
  }

  function applyState(line) {
    var s
    try { s = JSON.parse(line) } catch (e) { return }
    user = s.user || {}
    signedOut = !(user && user.id)
    // The call before the flag: joining reads who is already on the call.
    call = s.call || null
    inCallFlag = !!s.in_call
    logCall(call)
    // The room the call is in, for Copy link.
    if (call && call.active_room_slug) callUrl = "https://tuple.app/c/" + call.active_room_slug
    if (!stateLoaded) {
      stateLoaded = true
      // Baseline who is here, so the next state only reports changes.
      if (inCall) {
        var known = {}
        for (var i = 0; i < participants.length; i++)
          if (!participants[i].isSelf) known[participants[i].id || participants[i].email || participants[i].name] = participants[i].name
        knownParticipants = known
      }
    }
    appVersion = String(s.app_version || "")
    var stamp = JSON.stringify([s.contacts, s.rooms, s.invites])
    if (stamp !== contactsStamp) {
      contactsStamp = stamp
      if (opened) refreshLists()
    }
  }

  // Commands run one at a time so a failure can be reported with its own
  // message. Calls that wait on someone else (call start) skip the queue.
  property var queue: []
  function run(args, ok, onFail) {
    queue.push({ args: args, ok: ok || "", onFail: onFail || null })
    runNext()
  }
  function runNext() {
    if (actionProc.running || queue.length === 0) return
    var job = queue.shift()
    actionProc.job = job
    actionProc.command = ["tuple"].concat(job.args)
    actionProc.running = true
  }
  function detached(args) {
    Quickshell.execDetached(["tuple"].concat(args))
  }

  function refreshLists() {
    if (daemonRunning && !signedOut && !listsProc.running) listsProc.running = true
  }

  function parseLists(text) {
    var lines = String(text || "").split("\n")
    var settingsOut = {}
    for (var i = 0; i < lines.length; i++) {
      var tabAt = lines[i].indexOf("\t")
      if (tabAt < 0) continue
      var kind = lines[i].slice(0, tabAt)
      var body = lines[i].slice(tabAt + 1)
      if (kind === "setting") {
        var f = body.split(" | ")
        if (f.length >= 2) settingsOut[f[0].trim()] = f[1].trim()
        continue
      }
      var data
      try { data = JSON.parse(body) } catch (e) { continue }
      if (!Array.isArray(data)) continue
      if (kind === "contacts") contacts = sortContacts(data)
      else if (kind === "rooms") {
        rooms = data
        for (var r = 0; r < data.length; r++)
          if (data[r].kind === "personal") personalUrl = String(data[r].http_value || "")
      }
      else if (kind === "machines") machines = data
      else if (kind === "cameras") cameras = data
    }
    settings = settingsOut
  }

  function contactStatus(c) {
    var status = String(c.status || "").replace(/_/g, " ")
    if (status === "online" || status === "available") return c.idle ? "idle" : "available"
    if (status === "busy" || status === "in call") return "in call"
    return status || "offline"
  }

  function sortContacts(data) {
    var list = []
    for (var i = 0; i < data.length; i++) {
      var c = data[i]
      list.push({
        id: String(c.id),
        email: String(c.email || ""),
        name: String(c.full_name || c.short_name || c.email),
        status: contactStatus(c),
        favorite: !!c.favorited
      })
    }
    // By state first (in a call, online, idle, offline), then favorites
    // first within a state, then by name.
    var rank = { "in call": 0, "available": 1, "idle": 2 }
    list.sort(function(a, b) {
      var ra = rank[a.status] !== undefined ? rank[a.status] : 3
      var rb = rank[b.status] !== undefined ? rank[b.status] : 3
      if (ra !== rb) return ra - rb
      if (a.favorite !== b.favorite) return a.favorite ? -1 : 1
      return a.name.localeCompare(b.name)
    })
    return list
  }

  function parseAudio(text) {
    var outputs = []
    var inputs = []
    var lines = String(text || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var f = lines[i].split("\t")
      if (f[0] === "default-sink") defaultSink = f[1] || ""
      else if (f[0] === "default-source") defaultSource = f[1] || ""
      else if (f[0] === "sink" && f.length >= 3) outputs.push({ value: f[1], label: f[2] })
      else if (f[0] === "source" && f.length >= 3) inputs.push({ value: f[1], label: f[2] })
    }
    sinks = outputs
    sources = inputs
  }

  // Tuple on Linux always uses the system default devices, so picking one
  // sets the default and moves Tuple's live streams onto it.
  function setSink(name) {
    defaultSink = name
    Quickshell.execDetached(["bash", "-c", "pactl set-default-sink \"$1\"; pactl list sink-inputs | awk '/^Sink Input #/{id=substr($3,2)} /application\\.(process\\.binary|name) = \"[Tt]uple/{print id}' | while read -r i; do pactl move-sink-input \"$i\" \"$1\"; done", "_", name])
  }

  function setSource(name) {
    defaultSource = name
    Quickshell.execDetached(["bash", "-c", "pactl set-default-source \"$1\"; pactl list source-outputs | awk '/^Source Output #/{id=substr($3,2)} /application\\.(process\\.binary|name) = \"[Tt]uple/{print id}' | while read -r i; do pactl move-source-output \"$i\" \"$1\"; done", "_", name])
  }

  // --- Actions --------------------------------------------------------------------
  function startDaemon() {
    detached(["start"])
    say("Starting Tuple…")
  }

  function stopDaemon() {
    run(["stop"], "Tuple stopped")
  }

  function restartDaemon() {
    Quickshell.execDetached(["bash", "-c", "tuple stop; sleep 1; tuple start"])
    say("Restarting Tuple…")
  }

  function signIn() {
    detached(["login"])
    say("Finish signing in in your browser…")
  }

  function signOut() {
    run(["logout"], "Signed out")
  }

  // A new call is a call in your personal room, which is what the deprecated
  // `tuple new` did; it is the fallback when the room is not known yet.
  function newCall() {
    var url = personalUrl
    if (url) {
      run(["rooms", "join", url], "Call started, link copied")
      callUrl = url
      Quickshell.execDetached(["wl-copy", url])
    } else {
      run(["new"], "Call started")
    }
    say("Starting a call…")
  }

  function join(target) {
    var t = String(target || "").trim()
    if (!t) return
    run(["call", "join", t], "Joined")
    var m = t.match(/https?:\/\/\S+/)
    if (m) callUrl = m[0]
    say("Joining…")
  }

  function joinFromClipboard() {
    if (!clipboardProc.running) clipboardProc.running = true
  }

  // Waits for the answer: `tuple call start` exits 0 once they connect and
  // 2 when the call ends first (declined, busy, cancelled or unanswered).
  function callPerson(target, name) {
    if (outgoingProc.running) {
      say("Already calling " + outgoingProc.callee)
      return
    }
    outgoingProc.callee = name || target
    outgoingProc.command = ["tuple", "call", "start", target]
    outgoingProc.cancelled = false
    outgoingProc.running = true
  }

  // Hangs up a call that is still ringing out. Stopping the waiting
  // command alone would leave it ringing on their end.
  function cancelCall() {
    if (!calling) return
    outgoingProc.cancelled = true
    outgoingProc.running = false
    run(["call", "leave"], "Call cancelled")
  }

  function accept() {
    run(callId ? ["call", "accept", "--call", callId] : ["call", "accept"], "Call accepted")
  }

  function toggleMute() {
    if (!inCall) return
    var next = !muted
    run(["call", next ? "mute" : "unmute"])
    localMuted = next
  }

  function toggleShare() {
    if (!inCall) return
    run([sharing ? "unshare" : "share"])
    say(sharing ? "Stopping share…" : "Pick a screen to share…")
  }

  function toggleWebcam() {
    if (!inCall) return
    run(["webcam", webcamOn ? "stop" : "start"])
    say(webcamOn ? "Webcam off" : "Pick a camera and click Share Webcam")
    webcamOn = !webcamOn
  }

  function toggleHand() {
    if (!inCall) return
    run(["call", handRaised ? "lower-hand" : "raise-hand"], handRaised ? "Hand lowered" : "Hand raised")
    handRaised = !handRaised
  }

  function react(name) {
    if (inCall) run(["call", "react", name])
  }

  function setCallField(field, value) {
    if (inCall) run(["call", "edit", "--" + field, value], field === "title" ? "Title saved" : "Summary saved")
  }

  function addParticipant(person) {
    if (inCall && person) run(["call", "participants", "add", person], "Ringing…")
  }

  function removeParticipant(person) {
    if (inCall && person) run(["call", "participants", "remove", person], "Removed")
  }

  function copyCallUrl() {
    var url = callUrl || personalUrl
    if (!url) return
    Quickshell.execDetached(["wl-copy", url])
    say("Call link copied")
  }

  function leave() {
    run(["call", "leave"], "Left the call")
  }

  function setFavorite(kind, target, on) {
    run([kind, on ? "favorite" : "unfavorite", target])
  }

  function removeContact(c) {
    run(["contacts", "remove", c.email || c.name], "Removed " + c.name)
  }

  function invite(email) {
    var e = String(email || "").trim()
    if (e) run(["contacts", "invite", e], "Invited " + e)
  }

  function joinRoom(room) {
    run(["rooms", "join", room.http_value || room.slug], "Joined")
    callUrl = String(room.http_value || "")
  }

  function createRoom(name) {
    var n = String(name || "").trim()
    if (n) run(["rooms", "create", n], "Created " + n)
  }

  function setSetting(name, value) {
    var s = Object.assign({}, settings)
    s[name] = value
    settings = s
    run(["set", name, value])
  }

  // --- Processes ------------------------------------------------------------------
  Process {
    id: statusProc
    command: ["pgrep", "-x", "tuple"]
    onExited: function(exitCode) {
      root.daemonRunning = exitCode === 0
      if (!root.daemonRunning) {
        root.signedOut = false
        root.inCallFlag = false
        root.call = null
      } else if (!followProc.running) {
        followProc.running = true
      }
    }
  }

  // Only started once pgrep finds the daemon: like most tuple commands it
  // would otherwise start the daemon itself, undoing a `tuple stop`.
  Process {
    id: followProc
    command: ["tuple", "state", "follow", "--format", "json"]
    stdout: SplitParser {
      onRead: function(line) { root.applyState(line) }
    }
  }

  Process {
    id: actionProc
    property var job: null
    stdout: StdioCollector { id: actionOut }
    stderr: StdioCollector { id: actionErr }
    onExited: function(exitCode) {
      var job = actionProc.job
      if (exitCode === 0) {
        if (job && job.ok) root.say(job.ok)
      } else {
        var msg = (String(actionErr.text || "") + "\n" + String(actionOut.text || "")).trim().split("\n")
        var line = ""
        for (var i = 0; i < msg.length; i++) {
          var m = msg[i].match(/"error":"([^"]+)"/)
          line = m ? m[1] : msg[i].replace(/^[0-9:.]+\|[0-9|]+\w+\|/, "").replace(/^error:\s*/, "")
          if (line) break
        }
        root.say(line || "That didn't work")
        if (job && job.onFail) job.onFail()
      }
      root.refreshLists()
      Qt.callLater(root.runNext)
    }
  }

  Process {
    id: listsProc
    command: ["bash", "-c",
      "for k in contacts rooms machines; do printf '%s\\t%s\\n' \"$k\" \"$(tuple $k list --format json 2>/dev/null | jq -c . 2>/dev/null)\"; done; " +
      "printf 'cameras\\t%s\\n' \"$(tuple webcam list --format json 2>/dev/null | jq -c . 2>/dev/null)\"; " +
      "tuple settings 2>/dev/null | sed 's/^/setting\\t/'; " +
      "pw-link -l 2>/dev/null | grep -q 'tuple:input' && printf 'sharing\\t1\\n'; true"]
    stdout: StdioCollector {
      onStreamFinished: {
        root.pwSharing = String(text || "").indexOf("sharing\t1") !== -1
        root.parseLists(text)
      }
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
      onStreamFinished: {
        var m = String(text || "").match(/https?:\/\/\S*tuple\S*/)
        if (m) root.join(m[0])
        else root.say("No Tuple link on your clipboard")
      }
    }
  }

  Process {
    id: notifyProc
  }

  Process {
    id: outgoingProc
    property string callee: ""
    property bool cancelled: false
    stderr: StdioCollector { id: outgoingErr }
    onExited: function(exitCode) {
      if (cancelled) return
      if (exitCode === 2) {
        root.playSound("phone-outgoing-busy")
        root.say(callee + " didn't answer")
      } else if (exitCode !== 0) {
        root.say(String(outgoingErr.text || "").trim().split("\n").pop() || "Couldn't call " + callee)
      }
    }
  }

  Process {
    id: updateCheckProc
    command: ["bash", "-c",
      "case $(uname -m) in aarch64|arm64) arch=arm64 ;; *) arch=x86_64 ;; esac; " +
      "latest=$(curl -fsSL --max-time 5 -H 'Accept: application/tuple.app; version=1' " +
      "\"https://production.tuple.app/latest_version/linux?arch=$arch\" | jq -r '.version // empty'); " +
      "installed=$(\"$HOME/.local/bin/tuple\" --version 2>/dev/null | grep -o -m1 'v[0-9_]*\\.[0-9]*'); " +
      "printf '%s\\t%s\\n' \"$latest\" \"$installed\""]
    stdout: StdioCollector {
      onStreamFinished: {
        var f = String(text || "").replace(/\n+$/, "").split("\t")
        // An offline check keeps the last answer rather than hiding it.
        if (/^v[0-9_]+\.[0-9]+$/.test(f[0] || "")) root.latestVersion = f[0]
        if (/^v[0-9_]+\.[0-9]+$/.test(f[1] || "")) root.installedVersion = f[1]
      }
    }
  }


  // Rings until the call is answered or stops ringing, at most a minute.
  Process {
    id: ringbackProc
    running: root.calling
    command: ["bash", "-c", "for i in $(seq 30); do pw-play /usr/share/sounds/freedesktop/stereo/phone-outgoing-calling.oga; sleep 1; done"]
  }

  Process {
    id: ringProc
    command: ["bash", "-c", "for i in $(seq 20); do pw-play /usr/share/sounds/freedesktop/stereo/phone-incoming-call.oga; sleep 0.5; done"]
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

  // pgrep is cheap; the state itself streams in through followProc.
  Timer {
    interval: 5000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: if (!statusProc.running) statusProc.running = true
  }

  // Screen sharing on Linux is only visible in PipeWire, so check it while
  // in a call and the call itself does not say who is sharing.
  Timer {
    interval: 3000
    running: root.inCall && !(root.call && root.call.sharer_user_id !== undefined)
    repeat: true
    onTriggered: if (!listsProc.running) listsProc.running = true
  }

  // Ticks only while the timer is on screen.
  Timer {
    interval: 1000
    running: root.inCall && root.opened
    repeat: true
    triggeredOnStart: true
    onTriggered: root.now = Date.now()
  }

  Timer {
    id: noticeTimer
    interval: 4000
    onTriggered: root.notice = ""
  }

  // --- Bar ------------------------------------------------------------------------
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
    active: root.inCall || root.ringing || root.calling
    tooltipText: "Tuple: " + root.statusText
    onPressed: function(b) {
      if (b === Qt.RightButton && root.inCall) root.toggleMute()
      else root.toggle()
    }

    SequentialAnimation on opacity {
      running: root.ringing || root.calling
      loops: Animation.Infinite
      onRunningChanged: if (!running) button.opacity = 1
      NumberAnimation { to: 0.35; duration: Style.duration(500); easing.type: Easing.OutCubic }
      NumberAnimation { to: 1; duration: Style.duration(500); easing.type: Easing.OutCubic }
    }
  }

  // --- Panel ----------------------------------------------------------------------
  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(400))
    contentHeight: panel.fittedContentHeight(column.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      // A text field or an open dropdown takes the keys for itself.
      blocked: callTab.capturingKeys || peopleTab.capturingKeys || roomsTab.capturingKeys || settingsTab.capturingKeys
      onMoveRequested: function(dx, dy) {
        if (root.tab === "people") peopleTab.move(dy !== 0 ? dy : dx)
        else if (root.tab === "rooms") roomsTab.move(dy !== 0 ? dy : dx)
      }
      onActivateRequested: {
        if (root.tab === "people") peopleTab.activate()
        else if (root.tab === "rooms") roomsTab.activate()
        else if (root.ringing) root.accept()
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
        var index = "1234".indexOf(k)
        if (index !== -1) {
          root.tab = root.tabs[index].value
          return
        }
        if (root.tab === "people") { peopleTab.key(k); return }
        if (root.tab === "rooms") { roomsTab.key(k); return }
        if (root.tab !== "call") return
        if (root.ringing && k === "a") root.accept()
        else if (root.calling) {
          if (k === "e") root.cancelCall()
        }
        else if (!root.inCall) {
          if (k === "n") root.newCall()
          if (k === "j") root.joinFromClipboard()
        } else {
          if (k === "m") root.toggleMute()
          if (k === "s") root.toggleShare()
          if (k === "w") root.toggleWebcam()
          if (k === "h") root.toggleHand()
          if (k === "c") root.copyCallUrl()
          if (k === "e") root.leave()
        }
      }

      Column {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.space(14)

        Item {
          width: parent.width
          implicitHeight: Math.max(heroLogo.height, heroLabels.implicitHeight)

          TupleLogo {
            id: heroLogo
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
          }

          // During a call: how long it has run, and Leave, always here.
          Row {
            id: callTimer
            visible: root.inCall || root.calling
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(10)

            Text {
              visible: root.callDuration !== ""
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: root.callDuration
              color: root.bar.foreground
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
              font.features: { "tnum": 1 }
            }

            Button {
              anchors.verticalCenter: parent.verticalCenter
              text: root.calling ? "Cancel" : "Leave"
              tooltipText: root.calling ? "Stop calling (e)" : "Leave the call (e)"
              fontSize: Style.font.bodySmall
              foreground: root.bar.urgent
              fontFamily: root.bar.fontFamily
              bordered: true
              onClicked: root.calling ? root.cancelCall() : root.leave()
            }
          }

          Column {
            id: heroLabels
            anchors.left: parent.left
            anchors.leftMargin: Math.max(heroLogo.width, heroIcon.implicitWidth) + Style.space(14)
            anchors.right: callTimer.visible ? callTimer.left : parent.right
            anchors.rightMargin: callTimer.visible ? Style.space(10) : 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            Text {
              textFormat: Text.PlainText
              text: root.user.short_name ? "Tuple · " + root.user.short_name : "Tuple"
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

        ButtonGroup {
          visible: root.daemonRunning && !root.signedOut
          width: parent.width
          options: root.tabs
          value: root.tab
          fontSize: Style.font.bodySmall
          foreground: root.bar.foreground
          fontFamily: root.bar.fontFamily
          focusable: false
          onChanged: function(v) { root.tab = v }
        }

        CallTab {
          id: callTab
          t: root
          width: parent.width
          visible: root.daemonRunning && !root.signedOut && root.tab === "call"
        }

        PeopleTab {
          id: peopleTab
          t: root
          width: parent.width
          visible: root.daemonRunning && !root.signedOut && root.tab === "people"
        }

        RoomsTab {
          id: roomsTab
          t: root
          width: parent.width
          visible: root.daemonRunning && !root.signedOut && root.tab === "rooms"
        }

        SettingsTab {
          id: settingsTab
          t: root
          width: parent.width
          visible: root.daemonRunning && root.tab === "settings"
        }

        Text {
          visible: root.daemonRunning
          width: parent.width
          wrapMode: Text.WordWrap
          textFormat: Text.PlainText
          text: {
            if (root.signedOut) return "l sign in"
            var tabs = "1–4 tabs · "
            if (root.tab === "people") return tabs + "↵ call · f favorite · right-click remove"
            if (root.tab === "rooms") return tabs + "j/k move · ↵ join · f favorite"
            if (root.tab === "settings") return tabs.slice(0, -3)
            if (root.ringing) return tabs + "a accept"
            if (root.inCall) return tabs + "m mute · s share · w webcam · h hand · c copy link · e leave"
            return tabs + "n new call · j join link"
          }
          horizontalAlignment: Text.AlignRight
          color: Qt.darker(root.bar.foreground, 1.6)
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.caption

          // On the hints' line, at the other end.
          Text {
            visible: root.updateAvailable
            anchors.left: parent.left
            anchors.top: parent.top
            textFormat: Text.PlainText
            text: "Update available"
            color: Qt.darker(root.bar.foreground, 1.4)
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.caption
          }
        }
      }
    }
  }
}

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// Flock in the bar: its sites, services and caught mail, through the daemon's
// local HTTP API. The address and token come from Flock's own api.json, read
// again whenever the daemon rewrites it. The API pushes nothing, so the widget
// asks every few seconds while the panel is open and every half minute when
// it is closed.
Panel {
  id: root
  moduleName: "karlm.flock"
  ipcTarget: "karlm.flock"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property string flockIcon: String.fromCodePoint(0xF15C6) // md-bird
  readonly property string home: Quickshell.env("HOME")

  // --- Connection -------------------------------------------------------------------
  property string apiUrl: ""
  property string apiToken: ""
  property bool reachable: false
  property bool loaded: false
  property bool starting: false

  // --- State from the daemon --------------------------------------------------------
  property string version: ""
  property var sites: []
  property var services: []
  property var phpVersions: []
  property string defaultPhp: ""
  property int mailCount: 0
  property var mails: []
  property var mailOpen: null

  property string tab: "sites"
  readonly property var tabs: [
    { value: "sites", label: strings.t("tab.sites") },
    { value: "services", label: strings.t("tab.services") },
    { value: "mail", label: strings.t("tab.mail") }
  ]

  property string notice: ""
  property string busyService: ""

  readonly property int stoppedCount: {
    var n = 0
    for (var i = 0; i < services.length; i++)
      if (services[i].enabled && !services[i].running) n++
    return n
  }

  readonly property string statusText: {
    if (!reachable) return loaded ? strings.t("status.down") : ""
    var parts = [strings.tn("status.sites", sites.length).arg(I18n.formatNumber(sites.length))]
    parts.push(stoppedCount > 0
      ? strings.tn("status.someDown", stoppedCount).arg(I18n.formatNumber(stoppedCount))
      : strings.t("status.allUp"))
    if (mailCount > 0) parts.push(strings.tn("status.mail", mailCount).arg(I18n.formatNumber(mailCount)))
    return parts.join(" · ")
  }

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  function tr(key) { return strings.t(key) }

  function say(text) {
    notice = String(text || "").slice(0, 160)
    noticeTimer.restart()
  }

  // --- API ----------------------------------------------------------------------------
  // Answers are bounded before use: names and text from the daemon are shown as
  // plain text and cut to length, never run or interpolated into commands.
  function str(v, max) { return v === undefined || v === null ? "" : String(v).slice(0, max || 200) }

  function api(method, path, body, done) {
    if (apiUrl === "" || apiToken === "") { if (done) done(false, null); return }
    var x = new XMLHttpRequest()
    x.onreadystatechange = function() {
      if (x.readyState !== XMLHttpRequest.DONE) return
      var data = null
      var raw = String(x.responseText || "")
      if (raw.length > 0 && raw.length < 4000000) {
        try { data = JSON.parse(raw) } catch (e) { data = null }
      }
      if (x.status === 0) root.reachable = false
      if (x.status === 401) apiFile.reload()
      var ok = x.status >= 200 && x.status < 300
      if (!ok && method !== "GET") root.say(data && data.error ? root.str(data.error, 160) : root.tr("error.generic"))
      if (done) done(ok, data)
    }
    x.open(method, apiUrl + path)
    x.setRequestHeader("Authorization", "Bearer " + apiToken)
    if (body !== null && body !== undefined) {
      x.setRequestHeader("Content-Type", "application/json")
      x.send(JSON.stringify(body))
    } else {
      x.send()
    }
  }

  property bool refreshing: false
  function refresh() {
    if (refreshing) return
    refreshing = true
    api("GET", "/v1/status", null, function(ok, s) {
      root.refreshing = false
      root.loaded = true
      root.reachable = ok && s !== null
      if (!root.reachable) return
      root.starting = false
      root.version = root.str(s.version, 20)
      var count = Number(s.mail_count) || 0
      var mailChanged = count !== root.mailCount
      root.mailCount = count
      root.sites = root.normalizeSites(s.sites)
      root.refreshServices()
      if (root.opened) {
        root.refreshConfig()
        if (mailChanged || root.mails.length === 0) root.refreshMail()
      }
    })
  }

  function normalizeSites(list) {
    var out = []
    if (!Array.isArray(list)) return out
    for (var i = 0; i < list.length && i < 200; i++) {
      var s = list[i] || {}
      var url = str(s.url, 300)
      out.push({
        name: str(s.name, 80),
        domain: str(s.domain, 120),
        url: /^https?:\/\/[A-Za-z0-9.-]+(:[0-9]+)?\/?$/.test(url) ? url : "",
        path: str(s.path, 400),
        php: str(s.php, 10),
        phpPinned: str(s.php_pinned, 10) !== "" || str(s.php_source, 20) === "isolated",
        phpSource: str(s.php_source, 20),
        node: str(s.node, 10),
        type: str(s.type, 10),
        secured: !!s.secured
      })
    }
    out.sort(function(a, b) { return a.name.localeCompare(b.name) })
    return out
  }

  function refreshServices() {
    api("GET", "/v1/services", null, function(ok, list) {
      if (!ok || !Array.isArray(list)) return
      var out = []
      for (var i = 0; i < list.length && i < 100; i++) {
        var s = list[i] || {}
        if (!s.installed) continue
        out.push({
          id: root.str(s.id, 40),
          name: root.str(s.name, 80),
          category: root.str(s.category, 40),
          version: root.str(s.version, 30),
          port: Number(s.port) || 0,
          enabled: !!s.enabled,
          running: !!s.running,
          stoppable: !!s.stoppable
        })
      }
      // Grouped by category, in the order Flock first lists each one.
      var order = {}
      for (var j = 0; j < out.length; j++) if (order[out[j].category] === undefined) order[out[j].category] = j
      out.forEach(function(s, k) { s.k = k })
      out.sort(function(a, b) { return order[a.category] - order[b.category] || a.k - b.k })
      root.services = out
    })
  }

  function refreshConfig() {
    api("GET", "/v1/config", null, function(ok, c) {
      if (!ok || !c) return
      root.defaultPhp = root.str(c.default_php, 10)
      var php = []
      if (Array.isArray(c.php))
        for (var i = 0; i < c.php.length && i < 20; i++) php.push(root.str(c.php[i].version, 10))
      root.phpVersions = php
    })
  }

  function refreshMail() {
    api("GET", "/v1/mail?limit=30", null, function(ok, list) {
      if (!ok || !Array.isArray(list)) return
      var out = []
      for (var i = 0; i < list.length && i < 30; i++) {
        var m = list[i] || {}
        var id = root.str(m.id, 60)
        if (!/^[0-9A-Za-z-]+$/.test(id)) continue
        out.push({
          id: id,
          inbox: root.str(m.inbox, 60),
          from: root.str(m.from, 160),
          subject: root.str(m.subject, 200),
          date: root.str(m.date, 40)
        })
      }
      root.mails = out
    })
  }

  // --- Actions ------------------------------------------------------------------------
  function toggleService(s) {
    if (!s.stoppable || busyService !== "") return
    busyService = s.id
    api("POST", "/v1/services/" + encodeURIComponent(s.id) + (s.running ? "/stop" : "/start"), null, function() {
      root.busyService = ""
      root.refreshServices()
    })
  }

  function setSitePhp(site, version) {
    api("PATCH", "/v1/sites/" + encodeURIComponent(site.name), { php: version }, function(ok) {
      if (ok) root.refresh()
    })
  }

  function openSite(site) {
    if (site.url !== "") Qt.openUrlExternally(site.url)
  }

  function openFolder(site) {
    if (site.path.charAt(0) === "/") Qt.openUrlExternally("file://" + encodeURI(site.path))
  }

  function copyUrl(site) {
    if (site.url === "") return
    copyProc.command = ["wl-copy", "--", site.url]
    copyProc.running = true
    say(strings.t("sites.copied").arg(site.url))
  }

  function openMail(m) {
    api("GET", "/v1/mail/" + encodeURIComponent(m.id), null, function(ok, full) {
      if (!ok || !full) return
      root.mailOpen = {
        id: m.id,
        subject: root.str(full.subject, 300),
        from: root.str(full.from, 200),
        to: Array.isArray(full.to) ? full.to.slice(0, 10).map(function(t) { return root.str(t, 120) }).join(", ") : "",
        date: root.str(full.date, 40),
        inbox: root.str(full.inbox, 60),
        text: root.str(full.text, 20000).replace(/\r\n/g, "\n"),
        html: root.str(full.html, 2000000)
      }
    })
  }

  // The HTML goes to a file of the plugin's own in the runtime dir, which the
  // browser then opens: nothing from the mail reaches a command line.
  function openMailHtml() {
    if (!mailOpen || mailOpen.html === "") return
    mailHtmlFile.setText(mailOpen.html)
    Qt.openUrlExternally("file://" + mailHtmlFile.path)
  }

  function clearMail() {
    api("DELETE", "/v1/mail", null, function(ok) {
      if (!ok) return
      root.mails = []
      root.mailOpen = null
      root.refresh()
    })
  }

  function startFlock() {
    starting = true
    startProc.running = true
  }

  function formatDate(iso) {
    var d = new Date(iso)
    if (isNaN(d.getTime())) return ""
    var loc = Qt.locale(I18n.formatLocale)
    var today = new Date()
    if (d.toDateString() === today.toDateString()) return d.toLocaleTimeString(loc, Locale.ShortFormat)
    return d.toLocaleDateString(loc, Locale.ShortFormat)
  }

  onOpenedChanged: {
    if (opened) {
      refresh()
      refreshConfig()
      refreshMail()
    } else {
      mailOpen = null
    }
  }
  onTabChanged: mailOpen = null

  // --- Files and processes ------------------------------------------------------------
  FileView {
    id: apiFile
    path: root.home + "/.local/share/flock/api.json"
    watchChanges: true
    printErrors: false
    onLoaded: {
      var c = null
      try { c = JSON.parse(text()) } catch (e) { c = null }
      var url = c ? String(c.url || "") : ""
      // Only ever the local daemon.
      root.apiUrl = /^http:\/\/(127\.0\.0\.1|localhost|\[::1\]):[0-9]{2,5}$/.test(url) ? url : ""
      root.apiToken = c ? String(c.token || "").slice(0, 200) : ""
      root.refresh()
    }
    onLoadFailed: { root.apiUrl = ""; root.reachable = false; root.loaded = true }
    onFileChanged: reload()
  }

  FileView {
    id: mailHtmlFile
    path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/karlm.flock-mail.html"
    printErrors: false
    atomicWrites: true
  }

  Process { id: copyProc }

  Process {
    id: startProc
    command: ["flock", "start"]
    onExited: function(code) {
      if (code !== 0) { root.starting = false; root.say(root.tr("error.generic")) }
      apiFile.reload()
      startPoll.restart()
    }
  }

  Timer {
    id: startPoll
    interval: 1500
    repeat: true
    onTriggered: {
      root.refresh()
      if (root.reachable || !root.starting) stop()
    }
  }

  Timer {
    interval: root.opened ? 3000 : 30000
    running: root.apiUrl !== ""
    repeat: true
    onTriggered: root.refresh()
  }

  Timer {
    id: noticeTimer
    interval: 4000
    onTriggered: root.notice = ""
  }

  // --- Bar ----------------------------------------------------------------------------
  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.flockIcon
    opacity: root.reachable || !root.loaded ? 1.0 : 0.45
    active: root.reachable && root.stoppedCount > 0
    tooltipText: strings.t("tooltip").arg(root.statusText)
    onPressed: function(b) { root.toggle() }
  }

  // --- Panel --------------------------------------------------------------------------
  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(420))
    contentHeight: panel.fittedContentHeight(column.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      blocked: sitesTab.capturingKeys
      onMoveRequested: function(dx, dy) {
        var step = dy !== 0 ? dy : dx
        if (root.tab === "sites") sitesTab.move(step)
        else if (root.tab === "services") servicesTab.move(step)
        else if (root.tab === "mail" && !root.mailOpen) mailTab.move(step)
      }
      onActivateRequested: {
        if (root.tab === "sites") sitesTab.activate()
        else if (root.tab === "services") servicesTab.activate()
        else if (root.tab === "mail") mailTab.activate()
      }
      onCloseRequested: {
        if (root.mailOpen) root.mailOpen = null
        else root.close()
      }
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t) {
        var k = String(t).toLowerCase()
        if (!root.reachable) {
          if (k === "s") root.startFlock()
          return
        }
        var index = "123".indexOf(k)
        if (index !== -1) { root.tab = root.tabs[index].value; return }
        if (root.tab === "sites") sitesTab.key(k)
        else if (root.tab === "mail") mailTab.key(k)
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

          Text {
            id: heroIcon
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: root.flockIcon
            color: root.bar.foreground
            opacity: root.reachable ? 1.0 : 0.5
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.display
          }

          Column {
            id: heroLabels
            anchors.left: heroIcon.right
            anchors.leftMargin: Style.space(14)
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            Text {
              textFormat: Text.PlainText
              text: root.version !== "" && root.reachable ? "Flock · " + root.version : "Flock"
              color: root.bar.foreground
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
              elide: Text.ElideRight
              width: parent.width
            }

            Text {
              textFormat: Text.PlainText
              text: root.notice || (root.starting ? root.tr("starting") : root.statusText)
              color: root.notice !== "" ? root.bar.foreground : Qt.darker(root.bar.foreground, 1.4)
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
          visible: root.loaded && !root.reachable
          text: root.starting ? root.tr("starting") : root.tr("start")
          fontSize: Style.font.bodySmall
          foreground: root.bar.foreground
          fontFamily: root.bar.fontFamily
          bordered: true
          onClicked: if (!root.starting) root.startFlock()
        }

        ButtonGroup {
          visible: root.reachable
          width: parent.width
          options: root.tabs
          value: root.tab
          fontSize: Style.font.bodySmall
          foreground: root.bar.foreground
          fontFamily: root.bar.fontFamily
          focusable: false
          onChanged: function(v) { root.tab = v }
        }

        SitesTab {
          id: sitesTab
          t: root
          width: parent.width
          visible: root.reachable && root.tab === "sites"
        }

        ServicesTab {
          id: servicesTab
          t: root
          width: parent.width
          visible: root.reachable && root.tab === "services"
        }

        MailTab {
          id: mailTab
          t: root
          width: parent.width
          visible: root.reachable && root.tab === "mail"
        }

        Text {
          visible: root.reachable
          width: parent.width
          wrapMode: Text.WordWrap
          textFormat: Text.PlainText
          horizontalAlignment: Text.AlignRight
          text: root.tab === "mail" ? (root.mailOpen ? root.tr("hints.mailOpen") : root.tr("hints.mail"))
            : root.tr("hints." + root.tab)
          color: Qt.darker(root.bar.foreground, 1.6)
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.caption
        }
      }
    }
  }
}

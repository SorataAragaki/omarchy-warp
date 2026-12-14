import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "warp-parse.js" as WarpParse

BarWidget {
  id: root
  moduleName: "io.github.sorataaragaki.warp"

  // Connection state reported by `warp-cli status`: connected, degraded,
  // disconnected, connecting, disconnecting, unknown or error (daemon down).
  property string connState: "unknown"
  property bool degraded: false
  property int rttMs: -1
  property string operationMode: ""
  property int proxyPort: 0
  // Panel details, populated by `registration show` and `tunnel stats`.
  property string accountType: ""
  property string accountId: ""
  property string exitColo: ""
  property int tunnelLatencyMs: -1
  property string tunnelProtocol: ""
  property string tunnelEndpoint: ""
  property bool busy: false
  property bool popupOpen: false
  property string lastError: ""
  // True while the last status probe failed (daemon down), so a later
  // successful probe knows to clear that error without wiping an action error.
  property bool statusFailed: false
  // Set to false to freeze the widget in a given state (e.g. when previewing
  // it with `omarchy agent look plugin --set livePolling=false`).
  property bool livePolling: true

  readonly property var modes: ["warp", "warp+doh", "proxy", "doh", "tunnel_only", "warp+dot", "dot"]
  readonly property bool isOn: connState === "connected" || connState === "connecting"
  readonly property color baseForeground: bar ? bar.barForeground : Commons.Color.foreground
  readonly property int pollInterval: popupOpen ? 1500 : 5000
  // Prefer the daemon's degraded-state RTT, fall back to tunnel stats latency.
  readonly property int effectiveLatency: rttMs >= 0 ? rttMs : tunnelLatencyMs

  readonly property color stateColor: {
    if (connState === "connected") return degraded ? Commons.Color.warning : baseForeground
    if (connState === "error") return Commons.Color.urgent
    if (connState === "connecting" || connState === "disconnecting") return Commons.Color.warning
    return Qt.rgba(baseForeground.r, baseForeground.g, baseForeground.b, 0.45)
  }

  // Popup palette, derived from the popup text color so the panel reads
  // correctly on light and dark themes alike.
  readonly property color popupText: Commons.Color.popups.text
  readonly property color popupMuted: Qt.rgba(popupText.r, popupText.g, popupText.b, 0.68)
  readonly property color popupFaint: Qt.rgba(popupText.r, popupText.g, popupText.b, 0.45)
  readonly property color popupStateColor: {
    if (connState === "connected") return degraded ? Commons.Color.warning : popupText
    if (connState === "error") return Commons.Color.urgent
    if (connState === "connecting" || connState === "disconnecting") return Commons.Color.warning
    return popupFaint
  }

  readonly property string stateLabel: {
    if (connState === "connected") return degraded ? strings.t("status.degraded") : strings.t("status.connected")
    if (connState === "connecting") return strings.t("status.connecting")
    if (connState === "disconnecting") return strings.t("status.disconnecting")
    if (connState === "disconnected") return strings.t("status.disconnected")
    if (connState === "error") return strings.t("status.error")
    return strings.t("status.unknown")
  }

  readonly property string tooltipLabel: strings.t("tooltip").arg(stateLabel)
    + " · " + strings.t("tooltip.hint")

  // Compact "EXIT · latency" string for the panel's top-right corner.
  readonly property string exitSummary: {
    var parts = []
    if (exitColo !== "") parts.push(exitColo)
    if (tunnelLatencyMs >= 0) parts.push(strings.t("detail.latencyShort").arg(tunnelLatencyMs))
    return parts.join(" · ")
  }

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  function firstLine(value) {
    var text = String(value || "").trim()
    if (text === "") return ""
    var newline = text.indexOf("\n")
    if (newline !== -1) text = text.substring(0, newline)
    return text.length > 180 ? text.substring(0, 180) + "…" : text
  }

  function modeLabel(id) {
    return strings.t("mode." + id)
  }

  function accountBadge(type) {
    var key = "account." + String(type || "").toLowerCase()
    var label = strings.t(key)
    // Translations.t returns the key itself when unknown; fall back to the
    // raw daemon value uppercased so new account tiers still display.
    return label === key ? String(type || "").toUpperCase() : label
  }

  // Short "what this mode does" line, shown as a tooltip over each mode row.
  function modeDescription(id) {
    return strings.t("mode.desc." + id)
  }

  // One glyph per mode, so the list is scannable at a glance.
  function modeIcon(id) {
    if (id === "warp") return "\u{F0498}"          // shield
    if (id === "warp+doh") return "\u{F099D}"      // shield-lock
    if (id === "proxy") return "\u{F0318}"         // lan-connect
    if (id === "doh") return "\u{F01D6}"           // dns
    if (id === "tunnel_only") return "\u{F0D3C}"   // transit-connection
    if (id === "warp+dot") return "\u{F0484}"      // security-network
    if (id === "dot") return "\u{F0B8C}"           // dns-outline
    return "\u{F0498}"
  }

  function applyStatus(raw) {
    var result = WarpParse.parseStatus(raw)
    if (!result.ok) {
      connState = "error"
      degraded = false
      statusFailed = true
      lastError = strings.t("status.error")
      return
    }

    connState = result.connState
    degraded = result.degraded
    rttMs = result.rttMs
    // A successful probe clears a previous daemon-down error, but never an
    // action error (statusFailed is only set by a failed probe above).
    if (statusFailed) {
      statusFailed = false
      lastError = ""
    }
  }

  function applySettings(raw) {
    var result = WarpParse.parseSettings(raw)
    if (!result) return
    operationMode = result.operationMode
    proxyPort = result.proxyPort
  }

  function applyRegistration(raw) {
    var result = WarpParse.parseRegistration(raw)
    if (!result) return
    accountType = result.accountType
    accountId = result.accountId
  }

  function applyTunnelStats(raw) {
    var result = WarpParse.parseTunnelStats(raw)
    if (!result) {
      // Not connected (or unparseable): hide the live stats.
      exitColo = ""
      tunnelLatencyMs = -1
      tunnelProtocol = ""
      tunnelEndpoint = ""
      return
    }
    exitColo = result.exitColo
    tunnelLatencyMs = result.latencyMs
    tunnelProtocol = result.protocol
    tunnelEndpoint = result.endpoint
  }

  function refresh() {
    if (!livePolling || busy || statusProc.running) return
    statusProc.running = true
  }

  function refreshSettings() {
    if (!livePolling) return
    if (!settingsProc.running) settingsProc.running = true
    if (!registrationProc.running) registrationProc.running = true
  }

  function refreshTunnelStats() {
    if (!livePolling || tunnelProc.running) return
    tunnelProc.running = true
  }

  function toggleConnection() {
    if (busy) return
    busy = true
    lastError = ""
    var wantConnect = !isOn
    connState = wantConnect ? "connecting" : "disconnecting"
    controlProc.command = ["warp-cli", "--accept-tos", wantConnect ? "connect" : "disconnect"]
    controlProc.running = true
  }

  function setMode(mode) {
    if (busy || mode === "" || mode === operationMode) return
    busy = true
    lastError = ""
    controlProc.command = ["warp-cli", "--accept-tos", "mode", mode]
    controlProc.running = true
  }

  function togglePopup() {
    popupOpen = !popupOpen
  }

  // PopupCard calls this when the pointer clicks outside, so the open flag
  // stays in sync with what is on screen.
  function close() {
    popupOpen = false
  }

  ShellIpc {
    target: "io.github.sorataaragaki.warp"

    function toggle(): void {
      root.broadcast("togglePopup")
    }
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Component.onCompleted: if (livePolling) {
    refreshSettings()
    refreshTunnelStats()
  }
  onPopupOpenChanged: if (popupOpen && livePolling) {
    refresh()
    refreshSettings()
    refreshTunnelStats()
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\u{F11F1}"
    foreground: root.stateColor
    tooltipText: root.tooltipLabel
    onPressed: function(mouseButton) {
      // Left click opens the panel; connecting and disconnecting live on the
      // panel's main button. Other buttons are intentionally inert.
      if (mouseButton === Qt.LeftButton) root.togglePopup()
    }
  }

  Timer {
    interval: root.pollInterval
    running: root.livePolling
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      root.refresh()
      root.refreshTunnelStats()
    }
  }

  // The daemon reports the new state a moment after connect/mode returns.
  Timer {
    id: settleTimer
    interval: 1200
    onTriggered: {
      root.refresh()
      root.refreshSettings()
      root.refreshTunnelStats()
    }
  }

  Process {
    id: statusProc
    command: ["warp-cli", "--accept-tos", "-j", "status"]
    stdout: StdioCollector {
      id: statusOutput
      waitForEnd: true
      onStreamFinished: root.applyStatus(text)
    }
    stderr: StdioCollector {
      id: statusError
      waitForEnd: true
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root.connState = "error"
        root.degraded = false
        root.rttMs = -1
        root.statusFailed = true
        // warp-cli missing or daemon down may produce no stderr at all.
        root.lastError = root.firstLine(statusError.text) || strings.t("error.unknown")
      }
    }
  }

  Process {
    id: settingsProc
    command: ["warp-cli", "--accept-tos", "-j", "settings"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applySettings(text)
    }
    stderr: StdioCollector { waitForEnd: true }
  }

  Process {
    id: registrationProc
    command: ["warp-cli", "--accept-tos", "-j", "registration", "show"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyRegistration(text)
    }
    stderr: StdioCollector { waitForEnd: true }
  }

  Process {
    id: tunnelProc
    command: ["warp-cli", "--accept-tos", "-j", "tunnel", "stats"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyTunnelStats(text)
    }
    stderr: StdioCollector { waitForEnd: true }
  }

  Process {
    id: controlProc
    stdout: StdioCollector { waitForEnd: true }
    stderr: StdioCollector {
      id: controlError
      waitForEnd: true
    }
    onExited: function(exitCode) {
      root.busy = false
      if (exitCode !== 0)
        root.lastError = root.firstLine(controlError.text) || strings.t("error.unknown")
      settleTimer.restart()
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(320))
    contentHeight: popup.fittedContentHeight(column.implicitHeight, Style.space(680))

    Column {
      id: column
      width: parent.width
      spacing: Style.space(10)

      // Header: state glyph + name/state on the left, account/exit/latency
      // summary in the top-right corner.
      Item {
        id: header
        width: parent.width
        height: Style.space(40)

        BorderSurface {
          id: headerIcon
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          width: Style.space(40)
          height: Style.space(40)
          radius: Style.cornerRadius
          color: Style.normalFillFor(root.popupText, Commons.Color.accent)
          borderSpec: Border.controlSpec("normal", root.popupText, Commons.Color.accent)

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: "\u{F11F1}"
            color: root.popupStateColor
            font.family: Style.font.family
            font.pixelSize: Style.font.iconLarge
          }
        }

        Column {
          anchors.left: headerIcon.right
          anchors.leftMargin: Style.space(10)
          anchors.right: headerInfo.left
          anchors.rightMargin: Style.space(8)
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(1)

          Text {
            textFormat: Text.PlainText
            width: parent.width
            text: strings.t("title")
            color: root.popupText
            font.family: Style.font.family
            font.pixelSize: Style.font.title
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            width: parent.width
            text: root.stateLabel
            color: root.popupStateColor
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            elide: Text.ElideRight
          }
        }

        // Top-right summary: account tier, exit colo and live latency.
        Column {
          id: headerInfo
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(2)

          Text {
            textFormat: Text.PlainText
            visible: root.accountType !== ""
            anchors.right: parent.right
            text: root.accountBadge(root.accountType)
            color: Commons.Color.accent
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            visible: root.exitColo !== "" || root.tunnelLatencyMs >= 0
            anchors.right: parent.right
            text: root.exitSummary
            color: root.popupMuted
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        }
      }

      // Live connection details, one short line each.
      Column {
        width: parent.width
        spacing: Style.space(2)

        Text {
          textFormat: Text.PlainText
          width: parent.width
          visible: root.operationMode !== ""
          text: strings.t("detail.mode").arg(root.modeLabel(root.operationMode))
          color: root.popupMuted
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          elide: Text.ElideRight
        }

        Text {
          textFormat: Text.PlainText
          width: parent.width
          visible: root.connState === "connected" && root.effectiveLatency >= 0
          text: strings.t("detail.rtt").arg(Commons.I18n.formatNumber(root.effectiveLatency))
          color: root.popupMuted
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }

        Text {
          textFormat: Text.PlainText
          width: parent.width
          visible: root.exitColo !== "" || root.tunnelEndpoint !== ""
          text: strings.t("detail.exit").arg(root.exitColo !== "" ? root.exitColo : "—")
            + (root.tunnelEndpoint !== "" ? " · " + root.tunnelEndpoint : "")
          color: root.popupMuted
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          elide: Text.ElideRight
        }

        Text {
          textFormat: Text.PlainText
          width: parent.width
          visible: root.tunnelProtocol !== ""
          text: strings.t("detail.protocol").arg(root.tunnelProtocol)
          color: root.popupMuted
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          elide: Text.ElideRight
        }

        Text {
          textFormat: Text.PlainText
          width: parent.width
          visible: root.accountId !== ""
          text: strings.t("detail.account").arg(root.accountBadge(root.accountType) || "—")
            + (root.accountId !== "" ? " · " + root.accountId.substring(0, 8) : "")
          color: root.popupMuted
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          elide: Text.ElideRight
        }

        Text {
          textFormat: Text.PlainText
          width: parent.width
          visible: root.operationMode === "proxy" && root.proxyPort > 0
          text: strings.t("detail.proxyPort").arg(Commons.I18n.formatNumber(root.proxyPort))
          color: root.popupMuted
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
      }

      PanelSeparator {
        foreground: root.popupText
        strength: 0.1
      }

      // Primary action: the only place the connection is toggled.
      Button {
        width: column.width
        text: root.busy ? strings.t("action.working") : (root.isOn ? strings.t("action.disconnect") : strings.t("action.connect"))
        iconText: root.isOn ? "\uf04d" : "\uf04b"
        foreground: root.popupText
        background: Style.normalFillFor(root.popupText, Commons.Color.accent)
        bordered: true
        enabled: !root.busy
        opacity: root.busy ? 0.6 : 1
        onClicked: root.toggleConnection()
      }

      // Mode section header with a trailing rule, so the list reads as its
      // own group instead of more body text.
      Item {
        width: parent.width
        implicitHeight: modeHeader.implicitHeight

        Text {
          id: modeHeader
          textFormat: Text.PlainText
          text: strings.t("mode.title")
          color: root.popupText
          opacity: 0.85
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
          font.letterSpacing: 0.5
          font.capitalization: Font.AllUppercase
        }

        Rectangle {
          anchors.left: modeHeader.right
          anchors.right: parent.right
          anchors.leftMargin: Style.space(8)
          anchors.verticalCenter: parent.verticalCenter
          height: 1
          color: Qt.rgba(root.popupText.r, root.popupText.g, root.popupText.b, 0.12)
        }
      }

      Repeater {
        model: root.modes

        delegate: Button {
          required property string modelData
          width: column.width
          text: root.modeLabel(modelData)
          iconText: root.modeIcon(modelData)
          selected: modelData === root.operationMode
          leftAlign: true
          foreground: root.popupText
          tooltipText: root.modeDescription(modelData)
          onClicked: root.setMode(modelData)
        }
      }

      Text {
        textFormat: Text.PlainText
        width: parent.width
        visible: root.lastError !== ""
        text: "\u{F0028} " + strings.t("error").arg(root.lastError)
        color: Commons.Color.urgent
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
        wrapMode: Text.WordWrap
      }

      Text {
        textFormat: Text.PlainText
        width: parent.width
        text: strings.t("hint")
        color: root.popupFaint
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
      }
    }
  }
}

# WARP for Omarchy

A bar widget for monitoring and controlling the [Cloudflare WARP](https://1.1.1.1/) client from the Omarchy shell bar.

![WARP bar widget panel](preview.png)

## Features

- Live connection state in the bar: connected, degraded, connecting, disconnecting, disconnected, or service unavailable.
- Connect and disconnect from the panel's main button.
- Switch between all seven `warp-cli` operating modes, with a hover description for each one.
- Shows the current mode, round-trip latency, and the local SOCKS5 port in proxy mode.
- Panel header shows the account tier (FREE / TEAMS), exit colo and live latency at a glance; the detail section adds the exit endpoint, tunnel protocol and account ID.
- Action and daemon errors are surfaced in the panel.
- English and Simplified Chinese UI.

## Requirements

- Omarchy 4.5 / 4.6 or newer.
- The Cloudflare WARP Linux client, with `warp-cli` available in `PATH`.
- The `warp-svc` service running. Register the client once with `warp-cli registration new` or by signing in through the WARP app.
- The Cloudflare WARP **Terms of Service accepted once, interactively**. Run `warp-cli status` in a real terminal and confirm the prompt before using the widget.

The widget calls `warp-cli` as your user; it does not need root for status, connect, disconnect, or mode changes. It deliberately does **not** pass `--accept-tos`: accepting the client terms is a one-time setup step you perform yourself during WARP setup, not something a background polling widget should do on your behalf. If the terms have not been accepted, the panel shows a short hint instead of silently accepting them. The account tier comes from `warp-cli registration show` and the exit/latency figures from `warp-cli tunnel stats` (only populated while connected).

## Install

```bash
omarchy plugin add https://github.com/SorataAragaki/omarchy-warp --enable
```

To place it on the bar manually, add `io.github.sorataaragaki.warp` to a section in `~/.config/omarchy/shell.json`, then reload the shell:

```bash
omarchy-restart-shell
```

## Usage

- **Left click** the cloud-lock icon in the bar to open the panel.
- Use the main button to **connect** or **disconnect**.
- Click a mode to switch to it. Hover a mode to see what it does.
- The panel updates every 1.5 seconds while open and every 5 seconds while closed.

The widget can also be toggled from the command line:

```bash
omarchy-shell io.github.sorataaragaki.warp toggle
```

## Modes

| Mode | Description |
| --- | --- |
| `warp` | All traffic through the WARP tunnel |
| `warp+doh` | WARP tunnel with DNS over HTTPS |
| `proxy` | Local SOCKS5 proxy for apps that opt in |
| `doh` | Encrypted DNS only, no tunnel |
| `tunnel_only` | Tunnel without proxying DNS |
| `warp+dot` | WARP tunnel with DNS over TLS |
| `dot` | Encrypted DNS over TLS only, no tunnel |

## Remove

```bash
omarchy plugin remove io.github.sorataaragaki.warp
```

## Development

```bash
omarchy plugin validate .
qmllint -I "${OMARCHY_PATH:-/usr/share/omarchy}/shell" ./*.qml
node tests/test-parse.js       # unit tests for warp-cli JSON parsing
node tests/integration.js      # panel-state simulation with real JSON fixtures
omarchy-shell shell rescanPlugins
```

`warp-parse.js` holds the JSON parsing logic shared by the QML widget and the Node tests, so the tests exercise the exact code the panel runs against real `warp-cli -j` output.

## License

MIT. See [LICENSE](LICENSE).

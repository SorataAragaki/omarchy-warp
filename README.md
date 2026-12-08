# WARP for Omarchy

A bar widget for monitoring and controlling the [Cloudflare WARP](https://1.1.1.1/) client from the Omarchy shell bar.

![WARP bar widget panel](preview.png)

## Features

- Live connection state in the bar: connected, degraded, connecting, disconnecting, disconnected, or service unavailable.
- Connect and disconnect from the panel's main button.
- Switch between all seven `warp-cli` operating modes, with a hover description for each one.
- Shows the current mode, round-trip latency when the daemon reports it, and the local SOCKS5 port in proxy mode.
- Action and daemon errors are surfaced in the panel.
- English and Simplified Chinese UI.

## Requirements

- Omarchy 4.5 / 4.6 or newer.
- The Cloudflare WARP Linux client, with `warp-cli` available in `PATH`.
- The `warp-svc` service running. Register the client once with `warp-cli registration new` or by signing in through the WARP app.

The widget calls `warp-cli` as your user; it does not need root for status, connect, disconnect, or mode changes.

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
omarchy-shell shell rescanPlugins
```

## License

MIT. See [LICENSE](LICENSE).

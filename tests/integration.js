// End-to-end panel-state simulation using real captured warp-cli JSON.
// Run with: node tests/integration.js
const P = require('../warp-parse.js');
const fs = require('fs');

function read(p) {
  try { return fs.readFileSync(p, 'utf8'); } catch (e) { return ''; }
}
const settingsRaw = read('/tmp/warp_settings_real.json');
const proxyRaw = read('/tmp/warp_proxy_settings.json');
const statusRaw = read('/tmp/status_connected.json');
const tunnelRaw = read('/tmp/tunnel_stats.json');

function panelState(status, settings, account, tunnel) {
  const s = P.parseStatus(status);
  const set = P.parseSettings(settings);
  const r = P.parseRegistration(account);
  const t = P.parseTunnelStats(tunnel);
  return {
    connState: s.connState,
    degraded: s.degraded,
    effectiveLatency: s.rttMs >= 0 ? s.rttMs : (t ? t.latencyMs : -1),
    exitColo: t ? t.exitColo : '',
    protocol: t ? t.protocol : '',
    accountType: r ? r.accountType : '',
    accountBadge: r ? (r.accountType === 'free' ? 'FREE' : String(r.accountType).toUpperCase()) : '',
    operationMode: set ? set.operationMode : '',
    proxyPort: set ? set.proxyPort : 0
  };
}

const ACCOUNT = JSON.stringify({
  managed: false,
  account: { type: 'free', id: '20793a95f32b4b098f47d7514b3d2688' }
});

console.log('=== 1. real connected (healthy, warp+doh) ===');
console.log(panelState(statusRaw, settingsRaw, ACCOUNT, tunnelRaw));
console.log('');
console.log('=== 2. real proxy mode (expect proxyPort 40000) ===');
console.log(panelState(statusRaw, proxyRaw, ACCOUNT, tunnelRaw));
console.log('');
console.log('=== 3. disconnected (no tunnel stats, account retained) ===');
const DISC = JSON.stringify({ status: 'Disconnected', reason: 'Manual' });
console.log(panelState(DISC, settingsRaw, ACCOUNT, ''));
console.log('');
console.log('=== 4. degraded (rtt from status) ===');
const DEG = JSON.stringify({ status: 'Connected', reason: { NetworkDegraded: { rtt_ms: 220, loss_percent: 0.03 } } });
console.log(panelState(DEG, settingsRaw, ACCOUNT, tunnelRaw));

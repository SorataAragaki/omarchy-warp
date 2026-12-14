// Unit tests for warp-parse.js — run with: node tests/test-parse.js
// Fixtures are taken from real `warp-cli -j` output (client 2026.9.3927.0).
const assert = require('assert');
const P = require('../warp-parse.js');

let passed = 0;
let failed = 0;
function test(name, fn) {
  try {
    fn();
    passed++;
    console.log('  ok  - ' + name);
  } catch (e) {
    failed++;
    console.log('  FAIL - ' + name);
    console.log('       ' + e.message);
  }
}

console.log('parseStatus:');
test('disconnected with SettingsChanged object reason', () => {
  const r = P.parseStatus(JSON.stringify({
    status: 'Disconnected',
    reason: { SettingsChanged: { current: { operation_mode: 'WarpWithDnsOverHttps' } } }
  }));
  assert.strictEqual(r.ok, true);
  assert.strictEqual(r.connState, 'disconnected');
  assert.strictEqual(r.degraded, false);
  assert.strictEqual(r.rttMs, -1);
});

test('connected healthy with string reason', () => {
  const r = P.parseStatus(JSON.stringify({ status: 'Connected', reason: 'NetworkHealthy' }));
  assert.deepStrictEqual(r, { ok: true, connState: 'connected', degraded: false, rttMs: -1 });
});

test('degraded with struct-variant reason and rtt_ms', () => {
  const r = P.parseStatus(JSON.stringify({
    status: 'Connected',
    reason: { NetworkDegraded: { loss_percent: 0.0125, rtt_ms: 187.4 } }
  }));
  assert.strictEqual(r.connState, 'connected');
  assert.strictEqual(r.degraded, true);
  assert.strictEqual(r.rttMs, 187);
});

test('degraded with string-variant reason (no rtt)', () => {
  const r = P.parseStatus(JSON.stringify({ status: 'Connected', reason: 'NetworkDegraded' }));
  assert.strictEqual(r.degraded, true);
  assert.strictEqual(r.rttMs, -1);
});

test('reconnecting maps to connecting', () => {
  const r = P.parseStatus(JSON.stringify({ status: 'Reconnecting', reason: 'PerformingConnectivityChecks' }));
  assert.strictEqual(r.connState, 'connecting');
});

test('disconnecting maps to disconnecting', () => {
  const r = P.parseStatus(JSON.stringify({ status: 'Disconnecting', reason: 'Manual' }));
  assert.strictEqual(r.connState, 'disconnecting');
});

test('manual disconnect string reason is not degraded', () => {
  const r = P.parseStatus(JSON.stringify({ status: 'Disconnected', reason: 'Manual' }));
  assert.strictEqual(r.degraded, false);
});

test('invalid JSON returns ok:false', () => {
  const r = P.parseStatus('not json');
  assert.strictEqual(r.ok, false);
  assert.strictEqual(r.connState, 'error');
});

test('empty input is handled', () => {
  const r = P.parseStatus('');
  assert.strictEqual(r.ok, true);
  assert.strictEqual(r.connState, 'unknown');
});

console.log('parseSettings:');
test('default mode has no proxy_port', () => {
  const r = P.parseSettings(JSON.stringify({
    settings: { operation_mode: 'warp+doh', split_tunnel_mode: 'exclude' }
  }));
  assert.strictEqual(r.operationMode, 'warp+doh');
  assert.strictEqual(r.proxyPort, 0);
});

test('proxy mode exposes proxy_port 40000', () => {
  const r = P.parseSettings(JSON.stringify({ settings: { operation_mode: 'proxy', proxy_port: 40000 } }));
  assert.strictEqual(r.operationMode, 'proxy');
  assert.strictEqual(r.proxyPort, 40000);
});

test('invalid settings returns null', () => {
  assert.strictEqual(P.parseSettings('}{'), null);
});

console.log('parseRegistration:');
test('free account', () => {
  const r = P.parseRegistration(JSON.stringify({
    id: '76eea869-0a0b-4d92-8c04-0ebb0acdd258',
    device_id: '76eea869-0a0b-4d92-8c04-0ebb0acdd258',
    managed: false,
    account: { type: 'free', id: '20793a95f32b4b098f47d7514b3d2688', license: 'xxx' }
  }));
  assert.strictEqual(r.accountType, 'free');
  assert.strictEqual(r.accountId, '20793a95f32b4b098f47d7514b3d2688');
  assert.strictEqual(r.managed, false);
});

test('teams account', () => {
  const r = P.parseRegistration(JSON.stringify({ managed: true, account: { type: 'teams', id: 'team1' } }));
  assert.strictEqual(r.accountType, 'teams');
  assert.strictEqual(r.managed, true);
});

test('missing account yields empty strings', () => {
  const r = P.parseRegistration(JSON.stringify({}));
  assert.deepStrictEqual(r, { accountType: '', accountId: '', managed: false });
});

console.log('parseTunnelStats:');
test('connected tunnel stats (LAX, 153ms)', () => {
  const r = P.parseTunnelStats(JSON.stringify({
    v4_endpoint: '0.0.0.0',
    v6_endpoint: '2606:4700:103::2',
    warp_is_on: true,
    estimated_latency_ms: 153,
    estimated_loss: 0.0062631224,
    protocol: 'MASQUE (HTTPS via UDP)',
    edge: { colo: 'LAX', metal: '1023f17' }
  }));
  assert.strictEqual(r.exitColo, 'LAX');
  assert.strictEqual(r.latencyMs, 153);
  assert.strictEqual(r.protocol, 'MASQUE (HTTPS via UDP)');
  assert.strictEqual(r.endpoint, '2606:4700:103::2');
  assert.ok(Math.abs(r.loss - 0.0062631224) < 1e-9);
});

test('v4 endpoint used when present', () => {
  const r = P.parseTunnelStats(JSON.stringify({
    v4_endpoint: '198.51.100.7', estimated_latency_ms: 42, edge: { colo: 'NRT' }
  }));
  assert.strictEqual(r.endpoint, '198.51.100.7');
  assert.strictEqual(r.exitColo, 'NRT');
});

test('not-connected error object returns null', () => {
  const r = P.parseTunnelStats(JSON.stringify({ code: 'WarpNotConnected', error: 'WARP is not connected.' }));
  assert.strictEqual(r, null);
});

test('empty stdout returns null', () => {
  assert.strictEqual(P.parseTunnelStats(''), null);
});

console.log('isTosError:');
test('real ToS stderr is detected', () => {
  assert.strictEqual(P.isTosError('Please accept the WARP Terms of Service by running this command in a TTY or by passing the --accept-tos flag.'), true);
});
test('ToS detection is case-insensitive', () => {
  assert.strictEqual(P.isTosError('please accept the warp terms of service first'), true);
});
test('unrelated error is not flagged as ToS', () => {
  assert.strictEqual(P.isTosError('daemon not running'), false);
});
test('empty stderr is not flagged as ToS', () => {
  assert.strictEqual(P.isTosError(''), false);
});

console.log('');
console.log(`Result: ${passed} passed, ${failed} failed`);
process.exit(failed === 0 ? 0 : 1);

// Reset matrix against the exported web build: real browser key events (CDP) -> Godot's handlers.
//   godot --headless --path . --export-release "Web" <build>/index.html
//   node --experimental-websocket tests/web/reset-web.mjs <build> <out dir>
// Needs Google Chrome. Serves <build> on 127.0.0.1 itself; nothing leaves the machine.
import { spawn } from 'node:child_process';
import { createServer } from 'node:http';
import { mkdtempSync, readFileSync, writeFileSync, mkdirSync, existsSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, extname, normalize } from 'node:path';

const [, , buildDir, outDir] = process.argv;
if (!buildDir || !outDir) { console.error('usage: reset-web.mjs <build dir> <out dir>'); process.exit(2); }
mkdirSync(outDir, { recursive: true });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const CHROME = process.env.CHROME ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';

const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png', '.pck': 'application/octet-stream' };
const server = createServer((req, res) => {
  const path = join(buildDir, normalize(new URL(req.url, 'http://x').pathname).replace(/^\/$/, '/index.html'));
  let body;
  try { body = readFileSync(path); } catch { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { 'content-type': MIME[extname(path)] ?? 'application/octet-stream' });
  res.end(body);
});
await new Promise((r) => server.listen(0, '127.0.0.1', r));
const base = `http://127.0.0.1:${server.address().port}/index.html`;

const profile = mkdtempSync(join(tmpdir(), 'reset-web-'));
const chrome = spawn(CHROME, ['--headless=new', '--remote-debugging-port=0', `--user-data-dir=${profile}`, '--use-angle=metal', '--enable-gpu',
  '--disable-background-timer-throttling', '--disable-renderer-backgrounding', '--disable-backgrounding-occluded-windows', '--mute-audio', '--no-first-run',
  '--window-size=1280,720', 'about:blank'], { stdio: 'ignore' });

let ws, id = 0, lines = [], errors = [];
const waiting = new Map();
const send = (method, params = {}) => new Promise((res, rej) => {
  const n = ++id;
  const t = setTimeout(() => { waiting.delete(n); rej(new Error(`CDP timeout: ${method}`)); }, 15000);
  waiting.set(n, { res: (v) => { clearTimeout(t); res(v); }, rej: (e) => { clearTimeout(t); rej(e); } });
  ws.send(JSON.stringify({ id: n, method, params }));
});

async function connect() {
  const portFile = join(profile, 'DevToolsActivePort');
  for (let i = 0; i < 100; i++) {
    try {
      if (existsSync(portFile)) {
        const port = readFileSync(portFile, 'utf8').split('\n')[0];
        const page = (await (await fetch(`http://127.0.0.1:${port}/json/list`)).json()).find((t) => t.type === 'page');
        if (page) return page.webSocketDebuggerUrl;
      }
    } catch {}
    await sleep(100);
  }
  throw new Error('no chrome');
}

const KEYS = { Shift: ['Shift', 'ShiftLeft', 16], Q: ['q', 'KeyQ', 81], E: ['e', 'KeyE', 69], R: ['r', 'KeyR', 82], W: ['w', 'KeyW', 87], D: ['d', 'KeyD', 68] };
const down = new Set();
async function key(name, pressed, repeat = false) {
  const [k, code, vk] = KEYS[name];
  if (pressed) down.add(name); else down.delete(name);
  const shift = down.has('Shift');
  await send('Input.dispatchKeyEvent', { type: pressed ? 'rawKeyDown' : 'keyUp', key: name !== 'Shift' && shift ? k.toUpperCase() : k, code,
    windowsVirtualKeyCode: vk, nativeVirtualKeyCode: vk, modifiers: shift ? 8 : 0, autoRepeat: repeat, location: name === 'Shift' ? 1 : 0 });
}
async function click(x, y) {
  for (const type of ['mousePressed', 'mouseReleased']) {
    await send('Input.dispatchMouseEvent', { type, x, y, button: 'left', buttons: type === 'mousePressed' ? 1 : 0, clickCount: 1 });
    await sleep(120);
  }
}
const tapR = async () => { await key('R', true); await sleep(50); await key('R', false); await sleep(100); };
const HARMLESS = ['ready', 'ready_menu', 'scene_exit', 'key_R_unconfirmed'];
const resets = () => lines.filter((l) => !HARMLESS.includes(l.reset_reason));

// one lone R changes nothing and logs the live score and match instance; then let it expire
async function probe() {
  const before = lines.length;
  await tapR();
  await sleep(2300);
  const hit = lines.slice(before).find((l) => l.reset_reason === 'key_R_unconfirmed');
  if (!hit) throw new Error('probe: no key_R_unconfirmed (match over or game not listening)');
  return { instance: hit.match_instance_id, score: hit.new_score, state: hit.new_match_state };
}
// a new match, then one toss that is left to drop: the CPU scores and keeps serving
async function freshScoredMatch() {
  await tapR(); await tapR();
  await sleep(600);
  await click(640, 220);
  await sleep(3500);
  for (let i = 0; i < 10; i++) {
    const p = await probe();
    if (p.score[0] + p.score[1] > 0) return p;
    await click(640, 220);
    await sleep(2000);
  }
  throw new Error('could not get a score other than 0-0');
}

const ORDERS = [['Shift', 'Q', 'E'], ['Shift', 'E', 'Q'], ['Q', 'Shift', 'E'], ['Q', 'E', 'Shift'], ['E', 'Shift', 'Q'], ['E', 'Q', 'Shift']];
const rows = ['version,block,press_order,gap_ms,hold_ms,wasd,r_presses,match_instance_before,match_instance_after,score_before,score_after,new_reset_entries,reasons,result'];
const summary = [];
let failed = false;

try {
  ws = new WebSocket(await connect());
  await new Promise((r, j) => { ws.onopen = r; ws.onerror = j; });
  ws.onmessage = (m) => {
    const d = JSON.parse(m.data);
    if (d.id && waiting.has(d.id)) { const w = waiting.get(d.id); waiting.delete(d.id); d.error ? w.rej(d.error) : w.res(d.result); return; }
    if (d.method === 'Runtime.consoleAPICalled') {
      const text = d.params.args.map((a) => a.value ?? '').join(' ');
      if (text.startsWith('[match-reset] ')) lines.push(JSON.parse(text.slice(14)));
      else if (d.params.type === 'error') errors.push(text);
    }
  };
  await send('Runtime.enable');
  await send('Page.enable');
  await send('Emulation.setDeviceMetricsOverride', { width: 1280, height: 720, deviceScaleFactor: 1, mobile: false });

  const boot = async (url) => {
    lines = []; down.clear();
    await send('Page.navigate', { url });
    for (let i = 0; i < 600 && !lines.some((l) => l.reset_reason === 'ready_menu'); i++) await sleep(100);
    if (!lines.some((l) => l.reset_reason === 'ready_menu')) throw new Error(`game did not boot: ${url}`);
    await sleep(1500);
  };

  for (const [version, query] of [['default', ''], ['v1', '?v2=0'], ['v2', '?v2=1']]) {
    console.log(`${version}: loading ${base}${query}`);
    await boot(base + query);
    await click(950, 271);                                  // first to 21
    await click(856, 336);                                  // PLAY
    await sleep(1500);
    let n = 0, lost = 0, cases = 0, single = 0, singleLogged = 0, rematchR = 0;
    const act = async (order, gap, hold, wasd, rPresses) => {
      if (wasd) { await key('W', true); await key('D', true); }
      for (const k of order) { await key(k, true); await sleep(gap); }
      for (let p = 0; p < rPresses; p++) await tapR();
      for (let t = 0; t < hold; t += 33) { await sleep(33); if (t >= 500) for (const k of order) await key(k, true, true); }
      for (const k of (n % 2 ? order : [...order].reverse())) await key(k, false);
      if (wasd) { await key('W', false); await key('D', false); }
      await sleep(rPresses === 1 ? 2300 : 250);             // a lone R must expire before the next case
      n++;
    };
    const emit = (block, c, seg, got, result) => rows.push([version, block, c.order.join('+'), c.gap, c.hold, +c.wasd, c.r,
      seg.before.instance, seg.after.instance, seg.before.score.join('-'), seg.after.score.join('-'), got.length, got.join(';'), result].join(','));

    // 60 no-R cases in segments of 6, each segment inside ONE match that already has a score
    const matrix = [];
    for (const order of ORDERS) for (const [gap, hold] of [[0, 100], [8, 500], [16, 1000], [33, 3000], [130, 5000]])
      for (const wasd of [false, true]) matrix.push({ order, gap, hold, wasd, r: 0 });
    for (let s = 0; s < matrix.length; s += 6) {
      const seg = { before: await freshScoredMatch() };
      const logged = resets().length, done = [];
      for (const c of matrix.slice(s, s + 6)) {
        const at = resets().length;
        await act(c.order, c.gap, c.hold, c.wasd, 0);
        done.push({ c, got: resets().slice(at).map((l) => l.reset_reason) });
      }
      seg.after = await probe();
      const bad = resets().length !== logged || seg.after.instance !== seg.before.instance
        || seg.after.score[0] < seg.before.score[0] || seg.after.score[1] < seg.before.score[1];
      for (const d of done) { emit('no_R', d.c, seg, d.got, bad ? 'RESET' : 'no_reset_observed'); cases++; }
      lost += +bad;
      console.log(`${version} segment ${s / 6 + 1}/10 score ${seg.before.score} -> ${seg.after.score} same_match=${seg.after.instance === seg.before.instance} lost=${bad}`);
    }
    // a lone R mid-match, with the combination held: must not restart
    for (const order of ORDERS) {
      const seg = { before: await freshScoredMatch() };
      const armed = () => lines.filter((l) => l.reset_reason === 'key_R_unconfirmed').length;
      const a0 = armed(), at = resets().length;
      await act(order, 8, 300, false, 1);
      singleLogged += +(armed() === a0 + 1);
      seg.after = await probe();
      const got = resets().slice(at).map((l) => l.reset_reason);
      const bad = got.length > 0 || seg.after.instance !== seg.before.instance;
      single += +bad;
      emit('single_R', { order, gap: 8, hold: 300, wasd: false, r: 1 }, seg, got, bad ? 'RESET' : 'no_reset_observed');
    }
    // deliberate restarts still work: R twice ...
    for (const order of ORDERS) {
      const seg = { before: await freshScoredMatch() };
      const at = resets().length;
      await act(order, 8, 300, false, 2);
      seg.after = await probe();
      const got = resets().slice(at).map((l) => l.reset_reason);
      const ok = got.join(';') === 'key_R' && seg.after.instance !== seg.before.instance;
      rematchR += +ok;
      emit('control_RR', { order, gap: 8, hold: 300, wasd: false, r: 2 }, seg, got, ok ? 'restarted' : 'FAIL');
    }
    writeFileSync(`${outDir}/log-${version}.jsonl`, lines.map((l) => JSON.stringify(l)).join('\n') + '\n');
    const sample = resets().at(-1);
    const versionInLog = lines.at(-1)?.gameplay_version;
    // ... and PLAY AGAIN on the end screen (first to 7, the CPU wins it while nobody returns)
    await boot(base + query);
    await click(762, 271);                                  // first to 7
    await click(856, 336);
    await sleep(1500);
    await click(640, 220);
    await sleep(45000);
    const at = resets().length;
    await click(640, 482);                                  // PLAY AGAIN
    await sleep(800);
    const playAgain = resets().slice(at).map((l) => ({ reason: l.reset_reason, previous_score: l.previous_score }));
    const playAgainOk = playAgain.length === 1 && playAgain[0].reason === 'play_button' && Math.max(...playAgain[0].previous_score) >= 7;
    const s = { version, url_query: query, gameplay_version_in_log: versionInLog, no_R_cases: cases, segments_with_lost_match: lost,
      single_R_restarts: `${single}/6`, single_R_logged: `${singleLogged}/6`, control_RR_restarted: `${rematchR}/6`, control_play_again: playAgain,
      control_play_again_ok: playAgainOk, release_export_stack_frames: sample?.stack_trace?.length };
    summary.push(s);
    console.log(JSON.stringify(s));
    failed ||= lost > 0 || single > 0 || rematchR !== 6 || !playAgainOk;
  }
  console.log('console errors:', errors.length, errors.slice(0, 3));
} catch (e) {
  failed = true;
  console.error('ABORTED', e.message);
  summary.push({ aborted: e.message });
} finally {
  writeFileSync(`${outDir}/web-matrix.csv`, rows.join('\n') + '\n');
  writeFileSync(`${outDir}/web-summary.json`, JSON.stringify({ summary, errors }, null, 1));
  chrome.kill();
  server.close();
  process.exit(failed ? 1 : 0);
}

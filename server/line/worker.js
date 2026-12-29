/* Standalone LINE sharing worker. Configure LINE_LIFF_ID, LINE_CONFIRM_URL,
   FRIENDS_BACKEND_HOST, APP_STORE_URL, and dedicated storage/rate-limit bindings.
   Missing configuration fails closed; no old app's services are used. */
const APP_NAME = '108 Trim My Tree';
const API = '/api/tree/line/';
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const MAX_IMG = 1_200_000;      // открытка приложения: JPEG до 1024 точек (≈0,2–0,5 МБ)
const MAX_SIDE = 1280;          // приложение шлёт до 1024 по длинной стороне; запас

function secureURL(value) {
  try { const u = new URL(String(value || '')); return u.protocol === 'https:' && !u.username && !u.password ? u.href : ''; } catch (_) { return ''; }
}
function settings(env) {
  const liff = String(env.LINE_LIFF_ID || '').trim();
  const confirm = secureURL(env.LINE_CONFIRM_URL);
  const appStore = secureURL(env.APP_STORE_URL);
  const host = String(env.FRIENDS_BACKEND_HOST || '').trim().toLowerCase();
  if (!/^\d+-[A-Za-z0-9_-]+$/.test(liff) || !confirm || !appStore || !/^[a-z0-9.-]+$/.test(host) || !env.IMG) return null;
  return { liff, confirm, appStore, host };
}
const js = value => JSON.stringify(value).replace(/</g, '\\u003c');

const J = (o, s = 200) => new Response(JSON.stringify(o), {
  status: s, headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store', 'x-content-type-options': 'nosniff' }
});

// Only the configured multiplayer host or App Store link is accepted.
export function cleanLink(s, cfg) {
  try {
    const u = new URL(String(s));
    if (u.protocol === 'https:' && u.host === cfg.host && /^\/\d{5}$/.test(u.pathname) && !u.search && !u.hash) return u.href;
  } catch (e) {}
  return cfg.appStore;
}

// настоящий размер из заголовка JPEG (маркер SOFn); null — не JPEG или заголовок испорчен. Не верим присланным w/h
export function jpegSize(b) {
  if (b.length < 4 || b[0] !== 0xff || b[1] !== 0xd8) return null;
  let i = 2;
  while (i + 9 < b.length) {
    if (b[i] !== 0xff) return null;
    const m = b[i + 1];
    if (m === 0xff) { i++; continue; }
    if (m === 0xd8 || m === 0x01 || (m >= 0xd0 && m <= 0xd7)) { i += 2; continue; }
    if (m === 0xd9 || m === 0xda) return null;            // кадр кончился, а размера не было
    const len = (b[i + 2] << 8) | b[i + 3];
    if (len < 2) return null;
    if (m >= 0xc0 && m <= 0xcf && m !== 0xc4 && m !== 0xc8 && m !== 0xcc) {
      const h = (b[i + 5] << 8) | b[i + 6], w = (b[i + 7] << 8) | b[i + 8];
      return w && h ? { w, h } : null;
    }
    i += 2 + len;
  }
  return null;
}

// подписи: без управляющих символов, обрезаны (у кнопки LINE не больше 20 знаков)
export function cleanText(s, max) {
  return Array.from(String(s || '').replace(/[\u0000-\u001f\u007f]/g, ' ').trim()).slice(0, max).join('');
}

async function up(req, env, cfg) {
  if (req.headers.get('x-app') !== 'tree') return J({ error: 'forbidden' }, 403);
  if (env.LIMIT) {
    const ip = req.headers.get('cf-connecting-ip') || '?';
    if (!(await env.LIMIT.limit({ key: ip })).success) return J({ error: 'rate' }, 429);
  }
  if (Number(req.headers.get('content-length') || 0) > MAX_IMG * 1.4) return J({ error: 'big' }, 413);
  let b, img;
  try {
    const raw = await req.text();
    if (raw.length > MAX_IMG * 1.4) return J({ error: 'big' }, 413);
    b = JSON.parse(raw);
    img = Uint8Array.from(atob(String(b.img || '')), c => c.charCodeAt(0));
  } catch (e) { return J({ error: 'body' }, 400); }
  if (img.length > MAX_IMG) return J({ error: 'big' }, 413);
  if (img.length < 100 || img[0] !== 0xff || img[1] !== 0xd8 || img[2] !== 0xff) return J({ error: 'image' }, 400);
  // 23.12: размер — из самой картинки (присланные w/h должны совпасть), не больше открытки приложения
  const real = jpegSize(img);
  if (!real) return J({ error: 'image' }, 400);
  const w = real.w, h = real.h;
  if (Math.round(Number(b.w)) !== w || Math.round(Number(b.h)) !== h) return J({ error: 'size' }, 400);
  if (!(w >= 16 && w <= MAX_SIDE && h >= 16 && h <= MAX_SIDE)) return J({ error: 'size' }, 400);
  const id = crypto.randomUUID();
  const meta = {
    w: String(w), h: String(h), link: cleanLink(b.link, cfg),
    text: encodeURIComponent(cleanText(b.text, 200)), button: encodeURIComponent(cleanText(b.button, 20) || APP_NAME)
  };
  await env.IMG.put(id + '.jpg', img, { httpMetadata: { contentType: 'image/jpeg' }, customMetadata: meta });
  return J({ id });
}

async function data(env, id, cfg) {
  if (!UUID.test(id)) return J({ error: 'not found' }, 404);
  const o = await env.IMG.head(id + '.jpg');
  if (!o) return J({ error: 'not found' }, 404);
  const m = o.customMetadata || {};
  return J({ id, w: Number(m.w), h: Number(m.h), link: cleanLink(m.link, cfg), text: decodeURIComponent(m.text || ''), button: decodeURIComponent(m.button || '') || APP_NAME });
}

async function image(req, env, name) {
  const id = name.replace(/\.jpg$/, '');
  if (!UUID.test(id)) return new Response('not found', { status: 404 });
  const o = req.method === 'HEAD' ? await env.IMG.head(id + '.jpg') : await env.IMG.get(id + '.jpg');
  if (!o) return new Response('not found', { status: 404 });
  return new Response(o.body || null, { headers: { 'content-type': 'image/jpeg', 'content-length': String(o.size), 'cache-control': 'public, max-age=86400', 'x-content-type-options': 'nosniff' } });
}

// страница: картинка ёлки и окно выбора друга; отправили — галочка и закрыть; закрыли окно — маленькая кнопка «выбрать друга»
function page(cfg) {
  const html = `<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover"><meta name="robots" content="noindex"><title>${APP_NAME}</title>
<style>
*{box-sizing:border-box}html,body{height:100%;margin:0}
body{display:flex;flex-direction:column;align-items:center;justify-content:center;gap:22px;padding:24px;background:linear-gradient(180deg,#fbf6f1,#efe3d8);font:600 17px -apple-system,system-ui,sans-serif;color:#2b2630}
#pic{max-width:min(64vw,280px);max-height:52vh;border-radius:18px;border:3px solid #fff;box-shadow:0 10px 28px rgba(122,31,61,.22);opacity:0;transition:opacity .25s}
#pic.on{opacity:1}
#msg{min-height:24px;text-align:center}
#go{display:none;border:0;border-radius:999px;padding:13px 22px;min-height:46px;font:inherit;color:#fff;background:#06c755;box-shadow:0 4px 12px rgba(6,199,85,.3)}
</style></head><body><img id="pic" alt=""><div id="msg" role="status"></div><button id="go" type="button"></button>
<script src="https://static.line-scdn.net/liff/edge/2/sdk.js"></script>
<script>
(async function () {
  var T = { ja: ['友だちを選ぶ', '送信しました ✓', 'もう一度お試しください'], ko: ['친구 선택', '보냈어요 ✓', '다시 시도해 주세요'], ru: ['Выбрать друга', 'Отправлено ✓', 'Попробуйте ещё раз'], zh: ['选择好友', '已发送 ✓', '请再试一次'], en: ['Choose a friend', 'Sent ✓', 'Please try again'] };
  var t = T[(navigator.language || 'en').slice(0, 2)] || T.en;
  var $ = function (i) { return document.getElementById(i); }, go = $('go'), msg = $('msg'), card = null, busy = false;
  go.textContent = t[0];
  function wait(s) { msg.textContent = s || ''; go.style.display = 'block'; }
  async function confirmSent(id) {
    var body = JSON.stringify({ share_id: id, id_token: liff.getIDToken() });
    for (var i = 0; i < 3; i++) {
      try { var r = await fetch(${js(cfg.confirm)}, { method: 'POST', headers: { 'content-type': 'application/json' }, body: body, keepalive: true }); if (r.ok || (r.status >= 400 && r.status < 500)) return; } catch (e) {}
      await new Promise(function (ok) { setTimeout(ok, 700); });
    }
  }
  async function pick() {
    if (busy || !card) return;
    busy = true; go.style.display = 'none'; msg.textContent = '';
    try {
      var act = { type: 'uri', label: card.button, uri: card.link };
      var bubble = { type: 'bubble',
        hero: { type: 'image', url: location.origin + '${API}img/' + card.id + '.jpg', size: 'full', aspectMode: 'cover', aspectRatio: card.w + ':' + Math.min(card.h, card.w * 3), action: act },
        footer: { type: 'box', layout: 'vertical', contents: [{ type: 'button', style: 'link', height: 'sm', action: act }] } };
      if (card.text) bubble.body = { type: 'box', layout: 'vertical', contents: [{ type: 'text', text: card.text, wrap: true, size: 'sm' }] };
      var r = await liff.shareTargetPicker([{ type: 'flex', altText: card.text || card.button, contents: bubble }]);
      if (r && r.status === 'success') {
        msg.textContent = t[1];
        await confirmSent(card.id);
        setTimeout(function () { liff.closeWindow(); }, 700);
        return;
      }
      wait();
    } catch (e) { wait(t[2]); }
    busy = false;
  }
  go.onclick = pick;
  try {
    await liff.init({ liffId: ${js(cfg.liff)} });
    if (!liff.isLoggedIn()) { liff.login({ redirectUri: location.href }); return; }
    var id = new URLSearchParams(location.search).get('s') || '';
    var d = await fetch('${API}d/' + encodeURIComponent(id));
    if (!d.ok) { msg.textContent = t[2]; return; }
    card = await d.json();
    $('pic').onload = function () { this.className = 'on'; };
    $('pic').src = '${API}img/' + card.id + '.jpg';
    if (!liff.isApiAvailable('shareTargetPicker')) { msg.textContent = t[2]; return; }
    pick();
  } catch (e) { msg.textContent = t[2]; }
})();
</script></body></html>`;
  return new Response(html, { headers: { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store', 'referrer-policy': 'no-referrer', 'x-content-type-options': 'nosniff' } });
}

export default {
  async fetch(req, env) {
    const p = new URL(req.url).pathname, get = req.method === 'GET' || req.method === 'HEAD';
    try {
      const cfg = settings(env);
      if (!cfg) return J({ error: 'unconfigured' }, 503);
      if (p === '/line/tree' || p === '/line/tree/') return get ? page(cfg) : J({ error: 'method' }, 405);
      const m = p.match(/^\/api\/tree\/line\/(up|d|img)(?:\/([^/]+))?$/);
      if (m && m[1] === 'up' && !m[2]) return req.method === 'POST' ? await up(req, env, cfg) : J({ error: 'method' }, 405);
      if (m && m[1] === 'd' && m[2] && get) return await data(env, m[2], cfg);
      if (m && m[1] === 'img' && m[2] && get) return await image(req, env, m[2]);
      return J({ error: 'not found' }, 404);
    } catch (e) { console.log('line', String(e && e.message || e)); return J({ error: 'server' }, 500); }
  }
};

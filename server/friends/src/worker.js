/* Multiplayer Christmas tree worker. */
import { LEGACY_OK, MAX_BODY, fail, isFreeTree, isTree, reply } from './rules.js';
import { paidProof } from './apple.js';
import { codeOpen, closeCode, findCode, miss, seat, seatsOf, sweep, takeCode, wipeSeats } from './codes.js';
import { AASA, homePage, codePage, picture } from './page.js';
import { Tree } from './tree.js';

export { Tree };

/** номер установки наружу не идёт: дальше живёт только его SHA-256 */
async function hashed(dev) {
  const d = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(dev.toLowerCase()));
  return [...new Uint8Array(d)].map(b => b.toString(16).padStart(2, '0')).join('');
}

async function readBody(req) {
  if (Number(req.headers.get('content-length')) > MAX_BODY) return null;
  const text = await req.text();
  if (text.length > MAX_BODY) return null;
  if (!text) return {};
  try { const b = JSON.parse(text); return b && typeof b === 'object' && !Array.isArray(b) ? b : null; } catch { return null; }
}

const stub = (env, tree) => env.TREE.get(env.TREE.idFromString(tree));
const ask = (env, tree, op, body) => stub(env, tree).fetch(`https://tree/${op}`, { method: 'POST', body: JSON.stringify(body) });

/** раунд 6: покупка всего приложения — подписанная транзакция StoreKit 2 (поле buy). Хранится только итог: флаг у участника */
const proved = body => (typeof body.buy === 'string' && body.buy ? paidProof(body.buy) : false);

async function create(env, ctx, devh, body, client) {
  if (!isTree(body.tree)) return fail('bad', 400);
  const paid = await proved(body);
  // новая сборка: особые ёлки — только с покупкой (сборки 45/46/48 — как раньше)
  if (client && !paid && !isFreeTree(body.tree)) return fail('paid', 403);
  const now = Date.now(), id = env.TREE.newUniqueId().toString(), code = await takeCode(env.DB, id, now);
  if (!code) return fail('server', 503);
  await seat(env.DB, devh, id, now);
  const r = await ask(env, id, 'create', { id, code, tree: body.tree, devh, client, paid });
  if (!r.ok) await closeCode(env.DB, code, id);
  ctx.waitUntil(sweep(env.DB, now).catch(() => {}));
  return r;
}

async function byCode(env, devh, op, body, client) {
  const now = Date.now(), f = await findCode(env.DB, body.code, devh, now);
  if (f.wait) return fail('wait', 429);
  if (f.tree) {
    const r = await ask(env, f.tree, op, op === 'join' ? { devh, client, paid: await proved(body) } : { devh });
    if (r.ok && op === 'join') await seat(env.DB, devh, f.tree, now);
    if (r.status !== 404 && r.status !== 410) return r;
  }
  if (typeof body.code === 'string' && /^\d{5}$/.test(body.code)) await miss(env.DB, devh, now);
  return fail('notfound', 404);
}

async function forget(env, devh) {
  const trees = await seatsOf(env.DB, devh), done = [];
  let ok = true;
  for (let i = 0; i < trees.length; i += 20) {
    await Promise.all(trees.slice(i, i + 20).map(async t => {
      const r = await ask(env, t, 'forget', { devh }).catch(() => null);
      // 410 — ёлки уже нет, стирать там нечего
      if (r?.ok || r?.status === 410) done.push(t); else ok = false;
    }));
  }
  await wipeSeats(env.DB, devh, done);
  return ok ? reply({ ok: true }) : fail('server', 500);      // не всё стёрлось — приложение повторит
}

/** 23.12: частота по IP для входов, где можно перебирать коды или плодить ёлки (номер установки x-dev придумывает сам телефон,
 *  поэтому пауза за неверные коды по нему одному обходится). Считает Cloudflare (привязка RL, ratelimit), у нас IP нигде не пишется.
 *  Привязки нет (тесты, старая выкладка) — без ограничения */
async function tooFast(req, env, kind) {
  if (!env.RL) return false;
  const ip = req.headers.get('cf-connecting-ip') || '?';
  try { return !(await env.RL.limit({ key: `${kind}:${ip}` })).success; } catch { return false; }
}

async function api(req, env, ctx, path) {
  const dev = req.headers.get('x-dev') ?? '';
  if (req.headers.get('x-app') !== '6' || !/^[0-9a-f]{32}$/i.test(dev)) return fail('bad', 400);
  const devh = await hashed(dev), post = req.method === 'POST', get = req.method === 'GET';
  // раунд 6: новая сборка (ёлка не меняется, ретро — с покупкой); без заголовка — сборки 45/46/48
  const client = Number(req.headers.get('x-v')) >= 2 || !LEGACY_OK;
  const body = post ? await readBody(req) : {};
  if (!body) return fail('bad', 400);
  const [root, id, op, more] = path;
  if (post && id === undefined) {
    if ((root === 'create' || root === 'peek' || root === 'join') && await tooFast(req, env, 'api')) return fail('wait', 429);
    if (root === 'create') return create(env, ctx, devh, body, client);
    if (root === 'peek' || root === 'join') return byCode(env, devh, root, body, client);
    if (root === 'forget') return forget(env, devh);
  }
  if (root !== 't' || !id || more !== undefined) return fail('notfound', 404);
  try { env.TREE.idFromString(id); } catch { return fail('gone', 410); }
  if (get && op === undefined) return ask(env, id, 'state', { devh, client });
  if (get && op === 'ws') {
    if (req.headers.get('upgrade')?.toLowerCase() !== 'websocket') return fail('bad', 426);
    return stub(env, id).fetch('https://tree/ws', { headers: { upgrade: 'websocket', 'x-devh': devh } });
  }
  if (post && op === 'place') return ask(env, id, op, { devh, client, placement: body.placement ?? body });
  // р8: close — создатель закрывает начатую ёлку у всех (сборки до 54 его не шлют)
  if (post && ['start', 'extend', 'leave', 'full', 'close'].includes(op)) return ask(env, id, op, { devh, client });
  if (post && op === 'tree') return ask(env, id, op, { devh, client, tree: body.tree });
  if (post && op === 'look') return ask(env, id, op, { devh, client, back: body.back, snow: body.snow });
  // раунд 6: купил или восстановил уже в ёлке
  if (post && op === 'buy') return (await proved(body)) ? ask(env, id, op, { devh, client, paid: true }) : fail('paid', 403);
  return fail('notfound', 404);
}

export default {
  async fetch(req, env, ctx) {
    const url = new URL(req.url), p = url.pathname;
    try {
      if (p.startsWith('/api/')) return await api(req, env, ctx, p.slice(5).split('/'));
      if (req.method !== 'GET' && req.method !== 'HEAD') return fail('notfound', 404);
      const lang = req.headers.get('accept-language');
      let res;
      if (p === '/.well-known/apple-app-site-association' || p === '/apple-app-site-association') res = reply(AASA);
      else if (p === '/og.jpg' || p === '/icon.webp') res = picture(p.slice(1));
      // страница кода говорит «вход открыт или нет» — по ней тоже можно перебирать коды. Слишком часто с одного IP — всегда
      // приглашение без проверки (ничего не выдаёт; предпросмотр ссылки у LINE/Kakao с их серверов не превратится в «закрыто»)
      else if (/^\/\d{5}\/?$/.test(p)) { const code = p.slice(1, 6); res = codePage(url.origin, lang, code, (await tooFast(req, env, 'page')) || await codeOpen(env.DB, code, Date.now())); }
      else res = homePage(url.origin, lang, p === '/' ? 200 : 404);
      return req.method === 'HEAD' ? new Response(null, res) : res;
    } catch (e) {
      console.error('worker', e?.message);
      return fail('server', 500);
    }
  }
};

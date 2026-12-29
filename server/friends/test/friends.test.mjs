import { test } from 'node:test';
import assert from 'node:assert/strict';
import { world, newDev, flush, START } from './harness.mjs';
import { CATALOG } from '../src/catalog.js';
import { deal, mix, isCode, readPlacement, CELLS } from '../src/rules.js';
import { claim } from '../src/codes.js';

const MIN = 60_000;
const isLine = k => k === 'garland' || k === 'tinsel';
const range = (a, n) => Array.from({ length: n }, (_, i) => a + i);
/** раздаёт непересекающиеся клетки: игрушки с 0, линии с 2000 (р9: чужое место занято для всего) */
function spots() {
  const next = { toy: 0, line: 2000 };
  return (piece, n = 4) => {
    const key = isLine(piece.kind) ? 'line' : 'toy', cells = range(next[key], n);
    next[key] += n;
    return isLine(piece.kind)
      ? { uid: piece.uid, kind: piece.kind, art: piece.art, top: piece.top, path: [100, 200, 400, 260, 700, 300], cells }
      : { uid: piece.uid, kind: piece.kind, art: piece.art, top: piece.top, x: 0.4, y: 0.5, width: 0.12, angle: 0, cells };
  };
}
const bits = b64 => { const s = atob(b64); let n = 0; for (const ch of s) for (let v = ch.charCodeAt(0); v; v >>= 1) n += v & 1; return n; };

test('30 человек: комната, старт, все вешают вперемешку, конфликты мест, финал', async () => {
  const w = await world();
  try {
    const devs = Array.from({ length: 31 }, newDev);
    const made = await w.post('/api/create', devs[0], { tree: 'retro' });
    assert.equal(made.status, 200);
    const s0 = made.json, id = s0.id;
    assert.ok(isCode(s0.code), s0.code);
    assert.equal(s0.phase, 'lobby'); assert.equal(s0.owner, true); assert.equal(s0.tree, 'retro');
    assert.equal(s0.lobbyEnds - s0.now, 5 * MIN);
    assert.deepEqual(s0.hand, []); assert.equal(s0.total, 0); assert.equal(bits(s0.toys), 0); assert.equal(atob(s0.toys).length, CELLS / 8);
    assert.ok(s0.me.emblem.startsWith('lx_s'));

    // сокет создателя видит, как приходят друзья
    const ws = await w.get(`/api/t/${id}/ws`, devs[0], { upgrade: 'websocket' });
    assert.equal(ws.status, 101);
    const sock = ws.socket;
    assert.equal(JSON.parse(sock.got[0]).state.members.length, 1);

    const peek = await w.post('/api/peek', devs[1], { code: s0.code });
    assert.deepEqual(peek.json, { tree: 'retro', count: 1 });
    for (let i = 1; i < 30; i++) {
      const r = await w.post('/api/join', devs[i], { code: s0.code });
      assert.equal(r.status, 200, `вход ${i}`);
      assert.equal(r.json.owner, false);
    }
    const full = await w.post('/api/join', devs[30], { code: s0.code });
    assert.deepEqual([full.status, full.json], [409, { error: 'full' }]);
    // повторный вход участника — его же состояние
    const again = await w.post('/api/join', devs[5], { code: s0.code });
    assert.equal(again.status, 200); assert.equal(again.json.members.length, 30);

    const st = (await w.get(`/api/t/${id}`, devs[0])).json;
    assert.equal(st.members.length, 30);
    assert.equal(new Set(st.members.map(m => m.emblem)).size, 30, 'значки разные');
    assert.equal(new Set(st.members.map(m => m.no)).size, 30);
    assert.ok(st.members.every(m => m.emblem.startsWith('lx_')));

    // рассылка не чаще раза в 300 мс: 29 входов подряд — одно-два сообщения, а не 29
    const before = sock.got.length;
    await w.advance(300);
    const pushed = sock.got.length - before;
    assert.ok(pushed >= 1 && pushed <= 2, `рассылок ${pushed}`);
    assert.equal(JSON.parse(sock.got.at(-1)).state.members.length, 30);
    sock.send('ping'); assert.equal(sock.got.at(-1), 'pong');

    // +10 минут: только создатель, не больше трёх раз
    assert.equal((await w.post(`/api/t/${id}/extend`, devs[3])).status, 403);
    for (let i = 1; i <= 3; i++) {
      const e = await w.post(`/api/t/${id}/extend`, devs[0]);
      assert.equal(e.status, 200); assert.equal(e.json.lobbyEnds, s0.lobbyEnds + i * 10 * MIN);
    }
    assert.deepEqual((await w.post(`/api/t/${id}/extend`, devs[0])).json, { error: 'closed' });

    assert.equal((await w.post(`/api/t/${id}/start`, devs[1])).status, 403);
    const go = await w.post(`/api/t/${id}/start`, devs[0]);
    assert.equal(go.status, 200); assert.equal(go.json.phase, 'decorating');
    assert.equal(go.json.endsAt - go.json.now, 30 * MIN);
    // повторное «Начать» (таймер успел раньше) — не ошибка
    assert.equal((await w.post(`/api/t/${id}/start`, devs[0])).status, 200);

    // после старта код свободен: чужой не войдёт, а peek не находит
    assert.equal((await w.post('/api/peek', devs[30], { code: s0.code })).status, 404);
    assert.equal((await w.post('/api/join', devs[30], { code: s0.code })).status, 404);
    // свой по коду возвращается в ёлку
    assert.equal((await w.post('/api/join', devs[7], { code: s0.code })).json.phase, 'decorating');

    // выдача
    const states = await Promise.all(devs.slice(0, 30).map(d => w.get(`/api/t/${id}`, d).then(r => r.json)));
    const hands = states.map(s => s.hand);
    const all = hands.flat();
    assert.equal(all.length, 110); assert.equal(states[0].total, 110);
    assert.ok(hands.every(h => h.length === 3 || h.length === 4), 'поровну');
    assert.equal(new Set(all.map(p => p.uid)).size, 110);
    assert.equal(all.filter(p => p.top).length, 1, 'одна верхушка');
    assert.ok(all.filter(p => p.top).every(p => CATALOG.sets.retro.top.includes(p.art) && p.kind === 'toy'));
    const m = mix(110);
    assert.equal(all.filter(p => p.kind === 'garland').length, m.garland);
    assert.equal(all.filter(p => p.kind === 'tinsel').length, m.tinsel);
    assert.equal(all.filter(p => p.kind === 'heart').length, m.heart);
    assert.ok(all.filter(p => p.kind === 'heart').every(p => p.art.startsWith('lx_s')));
    assert.ok(all.filter(p => p.kind === 'toy' && !p.top).every(p => CATALOG.sets.retro.toy.includes(p.art)));
    const lines = hands.map(h => h.filter(p => isLine(p.kind)).length);
    assert.ok(Math.max(...lines) - Math.min(...lines) <= 1, `линии поровну ${lines}`);
    assert.ok(hands.every(h => new Set(h.map(p => p.art)).size === h.length), 'у человека без повторов');

    // все вешают вперемешку
    const place = spots(), queue = hands.map(h => h.slice());
    const firstToy = queue.findIndex(h => h.filter(p => p.kind === 'toy' && !p.top).length >= 2);
    const toyPiece = queue[firstToy].find(p => p.kind === 'toy' && !p.top);
    const hit = await w.post(`/api/t/${id}/place`, devs[firstToy], { placement: place(toyPiece, 8) });
    assert.equal(hit.status, 200); assert.equal(hit.json.placements.length, 1); assert.equal(hit.json.placements[0].seq, 1);
    queue[firstToy] = queue[firstToy].filter(p => p !== toyPiece);
    // конфликт: игрушка поверх (больше четверти клеток занято) — taken. р10: на чужое (серое) — ни одной клетки, даже четверть — taken;
    // на свою игрушку ровно четверть — можно
    const other = queue.findIndex((h, i) => i !== firstToy && h.some(p => p.kind === 'toy' && !p.top));
    const toy2 = queue[other].find(p => p.kind === 'toy' && !p.top);
    const clash = { ...place(toy2), cells: [0, 1, 3000, 3001] };
    assert.deepEqual((await w.post(`/api/t/${id}/place`, devs[other], { placement: clash })).json, { error: 'taken' });
    const quarter = { ...clash, cells: [0, 3002, 3003, 3004] };
    assert.deepEqual((await w.post(`/api/t/${id}/place`, devs[other], { placement: quarter })).json, { error: 'taken' }, 'р10: четверть на чужой игрушке — нельзя');
    const ownToy = queue[firstToy].find(p => p.kind === 'toy' && !p.top);
    assert.equal((await w.post(`/api/t/${id}/place`, devs[firstToy], { placement: { ...place(ownToy), cells: [0, 3002, 3003, 3004] } })).status, 200, 'четверть на своей — можно');
    queue[firstToy] = queue[firstToy].filter(p => p !== ownToy);
    // р9 (владелец 24.12 19:30): линия по чужим игрушкам — taken; по своим можно; в свободном месте — можно
    const lineOwner = queue.findIndex(h => h.some(p => isLine(p.kind)));
    const line1 = queue[lineOwner].find(p => isLine(p.kind));
    const overToys = await w.post(`/api/t/${id}/place`, devs[lineOwner], { placement: { ...place(line1, 6), cells: [0, 1, 2, 3, 4, 5] } });
    if (lineOwner === firstToy) assert.equal(overToys.status, 200);
    else {
      assert.deepEqual(overToys.json, { error: 'taken' });
      assert.equal((await w.post(`/api/t/${id}/place`, devs[lineOwner], { placement: { ...place(line1, 6), cells: [0, 1, 2, 3, 4, 5].map(c => c + 3600) } })).status, 200);
    }
    queue[lineOwner] = queue[lineOwner].filter(p => p !== line1);
    // линия поверх линии: больше трети занято — taken
    const lineOwner2 = queue.findIndex(h => h.some(p => isLine(p.kind)));
    const line2 = queue[lineOwner2].find(p => isLine(p.kind));
    assert.equal((await w.post(`/api/t/${id}/place`, devs[lineOwner2], { placement: { ...place(line2), cells: [3600, 3601, 3502, 3503, 3504].map(c => lineOwner === firstToy ? c - 3600 + (c >= 3600 ? 0 : 3600) : c) } })).status, 409);

    // чужие размещения до финала не видны (сюрприз, владелец 24.12 04:50), только маски — из них серые места
    const peekState = (await w.get(`/api/t/${id}`, devs[29])).json;
    assert.ok(peekState.placements.every(p => p.no === peekState.me.no || p.top));
    assert.equal(peekState.hung, 3);
    assert.equal(bits(peekState.toys), 8 + 3, 'маска игрушек'); assert.equal(bits(peekState.lines), 6);

    let order = 0, finished = null;
    while (queue.some(h => h.length)) {
      for (let i = 0; i < 30; i++) {
        const p = queue[(i + order) % 30].shift();
        if (!p) continue;
        const who = (i + order) % 30;
        const r = await w.post(`/api/t/${id}/place`, devs[who], { placement: place(p, p.top ? 30 : 4) });
        assert.equal(r.status, 200, JSON.stringify(r.json));
        finished = r.json;
      }
      order += 7;
    }
    assert.equal(finished.phase, 'finished', 'все повесили — готово раньше');
    assert.equal(finished.hung, 110); assert.equal(finished.placements.length, 110);
    assert.deepEqual(finished.placements.map(p => p.seq), range(1, 110));
    assert.ok(finished.placements.every(p => p.no >= 1 && p.no <= 30));
    assert.ok(finished.members.every(m => m.done));
    assert.deepEqual(finished.hand, []);
    // финал виден всем целиком
    assert.equal((await w.get(`/api/t/${id}`, devs[12])).json.placements.length, 110);
    // после финала повешенное повторно — не ошибка, новое — закрыто
    assert.equal((await w.post(`/api/t/${id}/place`, devs[firstToy], { placement: place(toyPiece) })).status, 200);
    await w.advance(300);
    const last = JSON.parse(sock.got.at(-1)).state;
    assert.equal(last.phase, 'finished'); assert.equal(last.placements.length, 110);

    // готовая ёлка живёт 7 дней, потом стирается сама
    await w.advance(7 * 24 * 60 * MIN - MIN);
    assert.equal((await w.get(`/api/t/${id}`, devs[0])).status, 200);
    await w.advance(2 * MIN);
    assert.deepEqual((await w.get(`/api/t/${id}`, devs[0])).json, { error: 'gone' });
    assert.equal(sock.closedWith, 4010);
    assert.equal(w.env.DB.raw.prepare('SELECT count(*) AS n FROM seats WHERE tree = ?').get(id).n, 0);
    assert.equal(w.env.DB.raw.prepare('SELECT count(*) AS n FROM codes WHERE tree = ?').get(id).n, 0);
  } finally { w.done(); }
});

test('неверные коды: пятый — минута паузы, даже для верного', async () => {
  const w = await world();
  try {
    const a = newDev(), b = newDev();
    const { code } = (await w.post('/api/create', a, { tree: 'modern' })).json;
    const wrong = code === '99999' ? '88888' : '99999';
    for (let i = 0; i < 5; i++) assert.equal((await w.post('/api/peek', b, { code: wrong })).status, 404, `попытка ${i + 1}`);
    assert.deepEqual((await w.post('/api/peek', b, { code })).json, { error: 'wait' });
    assert.equal((await w.post('/api/join', b, { code })).status, 429);
    // не пять цифр — не считается, но и не находится
    assert.equal((await w.post('/api/peek', a, { code: '12' })).status, 404);
    assert.equal((await w.post('/api/peek', a, { code: 12345 })).status, 404);
    await w.advance(61_000);
    assert.equal((await w.post('/api/peek', b, { code })).status, 200);
    assert.equal((await w.post('/api/join', b, { code })).status, 200);
    // счёт копится только 10 минут
    for (let i = 0; i < 4; i++) await w.post('/api/peek', b, { code: wrong });
    await w.advance(11 * MIN);
    assert.equal((await w.post('/api/peek', b, { code: wrong })).status, 404);
    assert.equal((await w.post('/api/peek', b, { code: wrong })).status, 404);
  } finally { w.done(); }
});

test('частота по IP (привязка RL): новые номера установки перебор не обходят; страница кода не выдаёт «закрыто»', async () => {
  const w = await world();
  try {
    const seen = new Map();
    // как привязка ratelimit Cloudflare: 3 вызова на ключ (в тесте все запросы с одного IP)
    w.env.RL = { async limit({ key }) { const n = (seen.get(key) ?? 0) + 1; seen.set(key, n); return { success: n <= 3 }; } };
    const { code } = (await w.post('/api/create', newDev(), { tree: 'modern' })).json;
    assert.ok(code);
    const wrong = code === '99999' ? '88888' : '99999';
    assert.equal((await w.post('/api/peek', newDev(), { code: wrong })).status, 404);
    assert.equal((await w.post('/api/join', newDev(), { code: wrong })).status, 404);
    assert.deepEqual((await w.post('/api/peek', newDev(), { code })).json, { error: 'wait' });
    assert.equal((await w.post('/api/create', newDev(), { tree: 'modern' })).status, 429);
    // своё состояние и сокет не ограничиваются
    assert.deepEqual([...seen.keys()].every(k => k.startsWith('api:')), true);
    // нет такой ёлки — «поздно»; чаще трёх раз — всегда приглашение, без проверки кода
    for (let i = 0; i < 3; i++) assert.ok(!(await w.get(`/${wrong}`)).text.includes(`christmas-tree://t/${wrong}`));
    const many = await w.get(`/${wrong}`);
    assert.equal(many.status, 200);
    assert.ok(many.text.includes(`christmas-tree://t/${wrong}`));
    assert.equal(seen.get('page:?'), 4);
  } finally { w.done(); }
});

test('код выдаётся атомарно и переиспользуется после срока', async () => {
  const w = await world();
  try {
    const db = w.env.DB, now = Date.now();
    assert.equal(await claim(db, '12345', 'A', now), '12345');
    assert.equal(await claim(db, '12345', 'B', now), null, 'занят');
    await db.prepare('UPDATE codes SET until = 0 WHERE code = ?').bind('12345').run();
    assert.equal(await claim(db, '12345', 'B', now), '12345', 'после старта — свободен');
    assert.equal(db.raw.prepare('SELECT tree FROM codes').get().tree, 'B');
    const [x, y] = await Promise.all([claim(db, '55555', 'X', now), claim(db, '55555', 'Y', now)]);
    assert.equal([x, y].filter(Boolean).length, 1, 'одновременно — одному');
  } finally { w.done(); }
});

test('повтор uid, проверка данных, чужой кусок', async () => {
  const w = await world();
  try {
    const a = newDev(), b = newDev();
    const s = (await w.post('/api/create', a, { tree: 'candy' })).json;
    await w.post('/api/join', b, { code: s.code });
    // в комнате вешать нельзя
    assert.equal((await w.post(`/api/t/${s.id}/place`, a, { placement: { uid: 'x', cells: [1] } })).status, 409);
    const go = (await w.post(`/api/t/${s.id}/start`, a)).json;
    assert.equal(go.hand.length, 55);
    assert.ok(go.hand.filter(p => p.top).every(p => CATALOG.sets.modern.top.includes(p.art)));
    const place = spots(), toy = go.hand.find(p => p.kind === 'toy' && !p.top), line = go.hand.find(p => isLine(p.kind));
    const bHand = (await w.get(`/api/t/${s.id}`, b)).json.hand;
    const put = (dev, placement) => w.post(`/api/t/${s.id}/place`, dev, { placement });
    // кусок другого участника
    assert.equal((await put(a, place(bHand[0]))).status, 400);
    // неверные данные
    const bad = [
      { ...place(toy), cells: [] }, { ...place(toy), cells: range(0, 601) }, { ...place(toy), cells: [CELLS] }, { ...place(toy), cells: [1.5] },
      { ...place(toy), x: '0.5' }, { ...place(toy), width: null }, { ...place(toy), kind: 'heart' }, { ...place(toy), art: 'toy_99' }, { ...place(toy), top: !toy.top },
      { ...place(line), path: range(0, 202) }, { ...place(line), path: [1, 2, 3] }, { ...place(line), path: [1, 2] }, { ...place(line), path: [1, 2, 3, 4.5] }
    ];
    for (const p of bad) assert.equal((await put(a, p)).status, 400, JSON.stringify(p).slice(0, 120));
    // бесконечность в JSON: 1e999
    assert.equal((await w.call('POST', `/api/t/${s.id}/place`, a, `{"placement":${JSON.stringify(place(toy)).replace('"x":0.4', '"x":1e999')}}`)).status, 400);
    assert.equal((await w.call('POST', `/api/t/${s.id}/place`, a, '{"placement":')).status, 400);
    assert.equal((await w.call('POST', `/api/t/${s.id}/place`, a, 'x'.repeat(40_000))).status, 400);
    // 200 чисел пути и 600 клеток — можно; координаты вне сцены поджимаются как в приложении
    assert.equal((await put(a, { ...place(line), path: range(0, 200), cells: range(1000, 600) })).status, 200);
    const ok = await put(a, { ...place(toy), x: 7, y: -3, width: 9, angle: 0.3 });
    assert.equal(ok.status, 200);
    const saved = ok.json.placements.find(p => p.uid === toy.uid);
    assert.deepEqual([saved.x, saved.y, saved.width, saved.angle], [0.98, 0.02, 0.6, 0.3]);
    assert.equal(saved.path, undefined);
    // повтор того же uid — не ошибка, второй раз не вешается
    const again = await put(a, { ...place(toy), cells: [3800] });
    assert.equal(again.status, 200); assert.equal(again.json.hung, 2);
    assert.equal(again.json.hand.length, 53);
    // заголовки
    assert.equal((await w.call('GET', `/api/t/${s.id}`, null, undefined, { 'x-app': '6', 'x-dev': 'abc' })).status, 400);
    assert.equal((await w.call('GET', `/api/t/${s.id}`, null, undefined, { 'x-app': '5', 'x-dev': a })).status, 400);
    assert.equal((await w.get(`/api/t/${s.id}`, newDev())).json.error, 'member');
    assert.equal((await w.get('/api/t/123', a)).json.error, 'gone');
    assert.equal((await w.get(`/api/t/${'ab'.repeat(32)}`, a)).json.error, 'gone');
    assert.equal((await w.post('/api/create', a, { tree: 'pine' })).status, 400);
  } finally { w.done(); }
});

test('создатель уходит из комнаты — создатель следующий; пусто — ёлки нет', async () => {
  const w = await world();
  try {
    const [a, b, c] = [newDev(), newDev(), newDev()];
    const s = (await w.post('/api/create', a, { tree: 'modern' })).json;
    await w.post('/api/join', b, { code: s.code }); await w.post('/api/join', c, { code: s.code });
    assert.deepEqual((await w.post(`/api/t/${s.id}/leave`, a)).json, { ok: true });
    assert.equal((await w.get(`/api/t/${s.id}`, a)).status, 403);
    const sb = (await w.get(`/api/t/${s.id}`, b)).json;
    assert.equal(sb.owner, true); assert.equal(sb.members.length, 2);
    assert.equal((await w.get(`/api/t/${s.id}`, c)).json.owner, false);
    // вышедший может вернуться по коду, пока комната открыта, — уже не создателем
    assert.equal((await w.post('/api/join', a, { code: s.code })).json.owner, false);
    for (const d of [b, c, a]) await w.post(`/api/t/${s.id}/leave`, d);
    assert.equal((await w.get(`/api/t/${s.id}`, b)).status, 410);
    assert.equal((await w.post('/api/peek', newDev(), { code: s.code })).status, 404);
    assert.equal(w.env.DB.raw.prepare('SELECT count(*) AS n FROM codes WHERE tree = ?').get(s.id).n, 0);
  } finally { w.done(); }
});

test('тайм-ауты через будильник: старт по таймеру одного человека, конец украшения, непосаженное сгорает', async () => {
  const w = await world();
  try {
    const a = newDev();
    const s = (await w.post('/api/create', a, { tree: 'white' })).json;
    await w.post(`/api/t/${s.id}/extend`, a);
    await w.advance(15 * MIN - 1000);
    assert.equal((await w.get(`/api/t/${s.id}`, a)).json.phase, 'lobby');
    await w.advance(2000);
    const st = (await w.get(`/api/t/${s.id}`, a)).json;
    assert.equal(st.phase, 'decorating'); assert.equal(st.total, 110); assert.equal(st.hand.length, 110);
    assert.equal(w.env.DB.raw.prepare('SELECT until FROM codes WHERE tree = ?').get(s.id).until, 0, 'код освобождён');
    const place = spots();
    await w.post(`/api/t/${s.id}/place`, a, { placement: place(st.hand[0]) });
    // одного человека, который свернул приложение, раньше времени не заканчиваем
    await w.advance(29 * MIN);
    assert.equal((await w.get(`/api/t/${s.id}`, a)).json.phase, 'decorating');
    await w.advance(2 * MIN);
    const end = (await w.get(`/api/t/${s.id}`, a)).json;
    assert.equal(end.phase, 'finished');
    assert.ok(end.finishedAt >= end.endsAt && end.finishedAt - end.endsAt < 1000);
    assert.deepEqual(end.hand, []); assert.equal(end.hung, 1); assert.equal(end.total, 110);
    assert.equal(end.members[0].done, false);
    assert.equal((await w.post(`/api/t/${s.id}/place`, a, { placement: place(st.hand[1]) })).json.error, 'closed');
  } finally { w.done(); }
});

test('готово раньше: не закончившие не на связи дольше 2 минут после остальных', async () => {
  const w = await world();
  try {
    const [a, b, c] = [newDev(), newDev(), newDev()];
    const s = (await w.post('/api/create', a, { tree: 'modern' })).json;
    await w.post('/api/join', b, { code: s.code }); await w.post('/api/join', c, { code: s.code });
    await w.post(`/api/t/${s.id}/start`, a);
    const hand = async d => (await w.get(`/api/t/${s.id}`, d)).json.hand;
    const place = spots();
    // c на связи через сокет и шлёт ping
    const sc = (await w.get(`/api/t/${s.id}/ws`, c, { upgrade: 'websocket' })).socket;
    sc.send('ping');
    for (const p of await hand(a)) await w.post(`/api/t/${s.id}/place`, a, { placement: place(p) });
    for (const p of await hand(b)) await w.post(`/api/t/${s.id}/place`, b, { placement: place(p) });
    // c пингует каждые 25 с — ждём сколько угодно
    for (let i = 0; i < 12; i++) { await w.advance(25_000); sc.send('ping'); }
    assert.equal((await w.get(`/api/t/${s.id}`, a)).json.phase, 'decorating');
    // телефон пропал, не закрыв сокет: через 2 минуты после последнего ping
    sc.vanish();
    await w.advance(110_000);
    assert.equal((await w.get(`/api/t/${s.id}`, a)).json.phase, 'decorating');
    await w.advance(20_000);
    const end = (await w.get(`/api/t/${s.id}`, a)).json;
    assert.equal(end.phase, 'finished');
    assert.deepEqual(end.members.map(m => m.done), [true, true, false]);
  } finally { w.done(); }
});

test('готово раньше: ушедший закрыл сокет; вернулся — ждём дальше', async () => {
  const w = await world();
  try {
    const [a, b] = [newDev(), newDev()];
    const s = (await w.post('/api/create', a, { tree: 'retro' })).json;
    await w.post('/api/join', b, { code: s.code });
    await w.post(`/api/t/${s.id}/start`, a);
    const sb = (await w.get(`/api/t/${s.id}/ws`, b, { upgrade: 'websocket' })).socket;
    await sb.close(1001);
    const place = spots();
    for (const p of (await w.get(`/api/t/${s.id}`, a)).json.hand) await w.post(`/api/t/${s.id}/place`, a, { placement: place(p) });
    await w.advance(100_000);
    // b заглянул (запрос) — отсчёт двух минут заново
    assert.equal((await w.get(`/api/t/${s.id}`, b)).json.phase, 'decorating');
    await w.advance(100_000);
    assert.equal((await w.get(`/api/t/${s.id}`, a)).json.phase, 'decorating');
    await w.advance(30_000);
    assert.equal((await w.get(`/api/t/${s.id}`, a)).json.phase, 'finished');
  } finally { w.done(); }
});

test('забыть установку: из комнаты выходит, из начатой ёлки уходит неповешенное, последний — ёлка стёрта', async () => {
  const w = await world();
  try {
    const [a, b, c] = [newDev(), newDev(), newDev()];
    const s1 = (await w.post('/api/create', a, { tree: 'modern' })).json;
    await w.post('/api/join', b, { code: s1.code });
    const s2 = (await w.post('/api/create', c, { tree: 'retro' })).json;
    await w.post('/api/join', b, { code: s2.code });
    await w.post(`/api/t/${s2.id}/start`, c);
    const place = spots();
    const bHand = (await w.get(`/api/t/${s2.id}`, b)).json.hand;
    await w.post(`/api/t/${s2.id}/place`, b, { placement: place(bHand[0]) });
    const sb = (await w.get(`/api/t/${s2.id}/ws`, b, { upgrade: 'websocket' })).socket;

    assert.deepEqual((await w.post('/api/forget', b)).json, { ok: true });
    assert.equal(sb.closedWith, 4003);
    assert.equal(w.env.DB.raw.prepare('SELECT count(*) AS n FROM seats WHERE devh IS NOT NULL').get().n, 2, 'остались только a и c');
    assert.equal((await w.get(`/api/t/${s1.id}`, b)).status, 403);
    assert.equal((await w.get(`/api/t/${s1.id}`, a)).json.members.length, 1);
    assert.equal((await w.get(`/api/t/${s2.id}`, b)).status, 403);
    const s2c = (await w.get(`/api/t/${s2.id}`, c)).json;
    assert.equal(s2c.total, 55 + 1, 'неповешенное ушло, повешенное осталось без хозяина');
    assert.equal(s2c.hung, 1); assert.equal(s2c.members.length, 2); assert.ok(s2c.members.find(m => m.no !== s2c.me.no).done);
    // c повесил всё — ёлка готова сразу: стёртого не ждём
    for (const p of s2c.hand) await w.post(`/api/t/${s2.id}/place`, c, { placement: place(p) });
    const end = (await w.get(`/api/t/${s2.id}`, c)).json;
    assert.equal(end.phase, 'finished'); assert.equal(end.placements.length, 56);
    // хэши: в базах нет самого номера установки
    const dump = JSON.stringify(w.env.DB.raw.prepare('SELECT * FROM seats').all()) + JSON.stringify(w.env.DB.raw.prepare('SELECT * FROM tries').all());
    assert.ok(![a, b, c].some(d => dump.includes(d)));
    // последний участник забыл себя — ёлки нет
    await w.post('/api/forget', a);
    assert.equal((await w.get(`/api/t/${s1.id}`, a)).status, 410);
    assert.equal((await w.post('/api/forget', a)).status, 200, 'повтор — тоже ok');
  } finally { w.done(); }
});

test('опоздавший после старта и 31-й: не входят; объект выгружен — всё на месте', async () => {
  const w = await world();
  try {
    const [a, b, late] = [newDev(), newDev(), newDev()];
    const s = (await w.post('/api/create', a, { tree: 'modern' })).json;
    await w.post('/api/join', b, { code: s.code });
    await w.post(`/api/t/${s.id}/start`, a);
    assert.deepEqual((await w.post('/api/join', late, { code: s.code })).json, { error: 'notfound' });
    assert.equal((await w.get(`/${s.code}`, null, { 'accept-language': 'ru' })).text.includes('Вход на эту ёлку уже закрыт'), true);
    const place = spots(), all = (await w.get(`/api/t/${s.id}`, a)).json.hand.filter(p => !p.top);
    // два куска одной маски: обе игрушки или обе линии
    const toys = all.filter(p => !isLine(p.kind)), h = toys.length >= 2 ? toys : all.filter(p => isLine(p.kind));
    await w.post(`/api/t/${s.id}/place`, a, { placement: place(h[0]) });
    const before = (await w.get(`/api/t/${s.id}`, a)).json;
    w.env.TREE.evict(s.id);
    const after = (await w.get(`/api/t/${s.id}`, a)).json;
    assert.deepEqual({ ...after, now: 0 }, { ...before, now: 0 });
    assert.deepEqual((await w.post(`/api/t/${s.id}/place`, a, { placement: { ...place(h[1]), cells: place(h[0]).cells.map(() => 0) } })).json, { error: 'taken' });
    // будильник после выгрузки тоже работает
    w.env.TREE.evict(s.id);
    await w.advance(31 * MIN);
    assert.equal((await w.get(`/api/t/${s.id}`, b)).json.phase, 'finished');
  } finally { w.done(); }
});

test('выдача: всегда 110 поровну, гирлянды и мишура ровно', () => {
  for (const n of [1, 2, 3, 4, 5, 7, 11, 22, 29, 30]) {
    const hands = deal('modern', n), all = hands.flat();
    assert.equal(all.length, 110, `n=${n}`);
    assert.ok(hands.every(h => h.length <= Math.ceil(110 / n)));
    assert.ok(Math.max(...hands.map(h => h.length)) - Math.min(...hands.map(h => h.length)) <= 1);
    assert.equal(all.filter(p => p.top).length, 1);
    for (const kinds of [['garland'], ['tinsel'], ['garland', 'tinsel']]) {
      const c = hands.map(h => h.filter(p => kinds.includes(p.kind)).length);
      assert.ok(Math.max(...c) - Math.min(...c) <= 1, `n=${n} ${kinds} ${c}`);
    }
    // повторов на ёлке как можно меньше: каждого вида разброс не больше одного
    for (const kind of ['garland', 'tinsel', 'heart']) {
      const count = {}; all.filter(p => p.kind === kind).forEach(p => { count[p.art] = (count[p.art] ?? 0) + 1; });
      const v = Object.values(count);
      if (v.length) assert.ok(Math.max(...v) - Math.min(...v) <= 1 || v.length === (kind === 'heart' ? CATALOG.heart.length : CATALOG.sets.modern[kind].length), `n=${n} ${kind}`);
    }
  }
  const one = deal('retro', 1)[0];
  // 110 на одного больше, чем картинок: повторы только когда кончились свои, каждого вида разброс не больше одного
  for (const kind of ['toy', 'garland', 'tinsel', 'heart']) {
    const count = {}; one.filter(p => p.kind === kind && !p.top).forEach(p => { count[p.art] = (count[p.art] ?? 0) + 1; });
    const v = Object.values(count);
    if (v.length) assert.ok(Math.max(...v) - Math.min(...v) <= 1, `у одного человека ровно: ${kind} ${v}`);
  }
});

test('readPlacement не пропускает лишнего', () => {
  const piece = { uid: 'u', kind: 'toy', art: 'toy_01', top: false };
  const r = readPlacement({ uid: 'u', kind: 'toy', art: 'toy_01', x: 0.5, y: 0.5, width: 0.1, cells: [1, 1, 2], seq: 99, no: 7, evil: 1, path: [1, 2, 3, 4] }, piece);
  assert.deepEqual(r, { uid: 'u', kind: 'toy', art: 'toy_01', top: false, x: 0.5, y: 0.5, width: 0.1, angle: 0, cells: [1, 2] });
});

test('верхушку не отклоняем; сокет: чужим нельзя, второй заменяет первый', async () => {
  const w = await world();
  try {
    const a = newDev(), b = newDev();
    const s = (await w.post('/api/create', a, { tree: 'modern' })).json;
    assert.equal((await w.get(`/api/t/${s.id}/ws`, b, { upgrade: 'websocket' })).status, 403);
    assert.equal((await w.get(`/api/t/${s.id}/ws`, a)).status, 426);
    const one = (await w.get(`/api/t/${s.id}/ws`, a, { upgrade: 'websocket' })).socket;
    const two = (await w.get(`/api/t/${s.id}/ws`, a, { upgrade: 'websocket' })).socket;
    assert.equal(one.closedWith, 4001); assert.equal(two.readyState, 1);
    const st = (await w.post(`/api/t/${s.id}/start`, a)).json;
    const place = spots(), top = st.hand.find(p => p.top), toy = st.hand.find(p => !p.top && !isLine(p.kind));
    assert.equal((await w.post(`/api/t/${s.id}/place`, a, { placement: { ...place(toy), cells: [10, 11, 12, 13] } })).status, 200);
    assert.equal((await w.post(`/api/t/${s.id}/place`, a, { placement: { ...place(top), cells: [10, 11, 12, 13] } })).status, 200);
  } finally { w.done(); }
});

test('23.12: свободный выбор списывает из руки, счётчик quota/left, верхушку может сменить любой', async () => {
  const w = await world();
  try {
    const [a, b] = [newDev(), newDev()];
    const s = (await w.post('/api/create', a, { tree: 'modern' })).json;
    assert.equal(s.lobbyEnds - s.now, 5 * MIN);
    await w.post('/api/join', b, { code: s.code });
    const go = (await w.post(`/api/t/${s.id}/start`, a)).json;
    assert.equal(go.free, true); assert.equal(go.quota, 55); assert.equal(go.left, 55);
    const toy = (uid, extra = {}) => ({ uid, kind: 'toy', art: 'toy_03', free: true, x: 0.5, y: 0.5, width: 0.1, angle: 0, cells: [uid.length * 7 % 3000], ...extra });
    // свободная игрушка: минус один из выданного, своё видно
    const r1 = await w.post(`/api/t/${s.id}/place`, a, { placement: toy('free-a-001', { cells: [10] }) });
    assert.equal(r1.status, 200); assert.equal(r1.json.left, 54); assert.equal(r1.json.quota, 55); assert.equal(r1.json.hung, 1);
    assert.ok(r1.json.placements.some(p => p.uid === 'free-a-001' && p.art === 'toy_03'));
    // повтор — то же состояние, второй раз не списывает
    const again = await w.post(`/api/t/${s.id}/place`, a, { placement: toy('free-a-001', { cells: [10] }) });
    assert.equal(again.status, 200); assert.equal(again.json.left, 54);
    // гирлянда кусок = 1
    const g = await w.post(`/api/t/${s.id}/place`, a, { placement: { uid: 'free-a-002', kind: 'garland', art: 'gar_02', free: true, path: [1, 2, 300, 400], cells: [20, 21] } });
    assert.equal(g.status, 200); assert.equal(g.json.left, 53);
    // ретро-игрушка на обычной ёлке — с пометкой набора
    const retro = await w.post(`/api/t/${s.id}/place`, a, { placement: toy('free-a-r01', { art: 'toy_12@retro', cells: [30] }) });
    assert.equal(retro.status, 200); assert.equal(retro.json.left, 52);
    // мусор не проходит
    for (const bad of [toy('x'), toy('free-a-003', { art: '../x' }), toy('free-a-004', { kind: 'rocket' }), toy('free-a-005', { top: true, art: 'toy_03' })]) {
      assert.equal((await w.post(`/api/t/${s.id}/place`, a, { placement: bad })).status, 400, JSON.stringify(bad));
    }
    // чужой uid из руки нельзя занять свободным
    const other = (await w.get(`/api/t/${s.id}`, b)).json.hand[0].uid;
    assert.equal((await w.post(`/api/t/${s.id}/place`, a, { placement: toy(other) })).status, 400);
    // место занято — как и раньше
    assert.equal((await w.post(`/api/t/${s.id}/place`, b, { placement: toy('free-b-001', { cells: [10] }) })).json.error, 'taken');
    // верхушка: a, потом b меняет её; все видят одну, у b
    const top = CATALOG.sets.modern.top;
    assert.equal((await w.post(`/api/t/${s.id}/place`, a, { placement: toy('top-a-001', { art: top[0], top: true, cells: [100] }) })).status, 200);
    const tb = await w.post(`/api/t/${s.id}/place`, b, { placement: toy('top-b-001', { art: top[1], top: true, cells: [100] }) });
    assert.equal(tb.status, 200);
    const seenA = (await w.get(`/api/t/${s.id}`, a)).json;
    assert.deepEqual(seenA.placements.filter(p => p.top).map(p => p.uid), ['top-b-001']);
    assert.equal(seenA.hung, 5, 'снятая верхушка тоже потрачена');
    // старые сборки (кусок из руки) работают рядом
    const hb = (await w.get(`/api/t/${s.id}`, b)).json.hand.find(p => !p.top && p.kind === 'toy');
    const old = await w.post(`/api/t/${s.id}/place`, b, { placement: { uid: hb.uid, kind: hb.kind, art: hb.art, top: false, x: 0.3, y: 0.6, width: 0.1, angle: 0, cells: [500] } });
    assert.equal(old.status, 200); assert.equal(old.json.left, 53);
    assert.equal((await w.post(`/api/t/${s.id}/place`, a, { placement: toy('free-a-zzz', { art: 'toy_12@retro@x', cells: [40] }) })).status, 400);
    // всё потратил — «spent»; все потратили — готово
    let st = (await w.get(`/api/t/${s.id}`, a)).json, n = 0;
    while (st.left > 0) st = (await w.post(`/api/t/${s.id}/place`, a, { placement: toy(`free-a-1${String(++n).padStart(3, '0')}`, { cells: [1000 + n] }) })).json;
    assert.equal((await w.post(`/api/t/${s.id}/place`, a, { placement: toy('free-a-9999', { cells: [3000] }) })).json.error, 'spent');
    st = (await w.get(`/api/t/${s.id}`, b)).json; n = 0;
    while (st.phase === 'decorating' && st.left > 0) st = (await w.post(`/api/t/${s.id}/place`, b, { placement: toy(`free-b-1${String(++n).padStart(3, '0')}`, { cells: [2000 + n] }) })).json;
    assert.equal(st.phase, 'finished'); assert.equal(st.hung, 110);
  } finally { w.done(); }
});

test('23.12: создатель меняет ёлку (до старта любую, потом только с тем же набором) и фон/снег для ролика', async () => {
  const w = await world();
  try {
    const [a, b] = [newDev(), newDev()];
    const s = (await w.post('/api/create', a, { tree: 'modern' })).json;
    await w.post('/api/join', b, { code: s.code });
    assert.equal((await w.post(`/api/t/${s.id}/tree`, b, { tree: 'white' })).status, 403);
    assert.equal((await w.post(`/api/t/${s.id}/tree`, a, { tree: 'pinksnow' })).status, 400, 'ёлка-фото только для себя');
    assert.equal((await w.post(`/api/t/${s.id}/tree`, a, { tree: 'retro' })).json.tree, 'retro');
    assert.equal((await w.get(`/api/t/${s.id}`, b)).json.tree, 'retro');
    assert.equal((await w.post(`/api/t/${s.id}/tree`, a, { tree: 'candy' })).json.tree, 'candy');
    await w.post(`/api/t/${s.id}/start`, a);
    assert.equal((await w.post(`/api/t/${s.id}/tree`, a, { tree: 'white' })).json.tree, 'white');
    assert.equal((await w.post(`/api/t/${s.id}/tree`, a, { tree: 'retro' })).json.error, 'closed', 'другой набор после старта нельзя');
    // фон и снег
    assert.equal((await w.post(`/api/t/${s.id}/look`, b, { back: 2, snow: 'pink' })).status, 403);
    assert.equal((await w.post(`/api/t/${s.id}/look`, a, { back: -1, snow: 'pink' })).status, 400);
    assert.equal((await w.post(`/api/t/${s.id}/look`, a, { back: 2, snow: 'Pink!' })).status, 400);
    assert.deepEqual((await w.post(`/api/t/${s.id}/look`, a, { back: 3, snow: 'shiny' })).json.look, { back: 3, snow: 'shiny' });
    assert.deepEqual((await w.get(`/api/t/${s.id}`, b)).json.look, { back: 3, snow: 'shiny' });
  } finally { w.done(); }
});

test('р7: места больше нет — участник закончил; рано не принимаем; у всех нет места — ёлка готова у всех', async () => {
  const w = await world();
  try {
    const [a, b] = [newDev(), newDev()];
    const s = (await w.post('/api/create', a, { tree: 'modern' })).json;
    await w.post('/api/join', b, { code: s.code });
    await w.post(`/api/t/${s.id}/start`, a);
    const get = async d => (await w.get(`/api/t/${s.id}`, d)).json;
    const place = spots();
    // ничего не повешено: «нет места» — ошибка телефона, не принимаем
    let r = (await w.post(`/api/t/${s.id}/full`, a)).json;
    assert.equal(r.phase, 'decorating'); assert.deepEqual(r.members.map(m => m.done), [false, false]);
    // р10: повешено чуть меньше пятой части (21 из 110) — ещё рано
    const ha = await get(a), hb = await get(b);
    for (const p of ha.hand.slice(0, 14)) await w.post(`/api/t/${s.id}/place`, a, { placement: place(p) });
    for (const p of hb.hand.slice(0, 7)) await w.post(`/api/t/${s.id}/place`, b, { placement: place(p) });
    r = (await w.post(`/api/t/${s.id}/full`, a)).json;
    assert.equal(r.hung, 21); assert.deepEqual(r.members.map(m => m.done), [false, false], 'меньше пятой части — рано');
    // р10: пятая часть (22 из 110) — тесная ёлка (чужое серое занято для всего) может упереться и так: принимаем, финал без ожидания половины
    await w.post(`/api/t/${s.id}/place`, a, { placement: place(ha.hand[14]) });
    r = (await w.post(`/api/t/${s.id}/full`, a)).json;
    assert.equal(r.hung, 22);
    assert.equal(r.phase, 'decorating'); assert.deepEqual(r.members.map(m => m.done), [true, false]);
    assert.ok(r.hand.length > 0, 'неповешенное остаётся в руке');
    // второй тоже упёрся — ёлка готова сразу у обоих, без ожидания 30 минут
    r = (await w.post(`/api/t/${s.id}/full`, b)).json;
    assert.equal(r.phase, 'finished');
    assert.equal((await get(a)).phase, 'finished');
    // после конца — просто состояние
    assert.equal((await w.post(`/api/t/${s.id}/full`, a)).status, 200);
  } finally { w.done(); }
});

test('р8 (владелец 24.12 04:50): чужое до финала — только занятые клетки (серые места), сразу после повешенного; финал — всё; пределы длинных линий', async () => {
  const w = await world();
  try {
    const [a, b] = [newDev(), newDev()];
    const s = (await w.post('/api/create', a, { tree: 'modern' })).json;
    await w.post('/api/join', b, { code: s.code });
    // сокеты b: новая сборка и сборка 50–54 (без x-v) — рассылка обоим
    const sock = (await w.get(`/api/t/${s.id}/ws`, b, { upgrade: 'websocket' })).socket;
    assert.equal((await w.post(`/api/t/${s.id}/start`, a)).status, 200);
    const m = CATALOG.sets.modern;
    // самая длинная линия, которую принимает сервер: MAX_PATH = 200 чисел (волна по всей ширине), MAX_CELLS = 600 клеток
    const wave = Array.from({ length: 100 }, (_, i) => [100 + i * 18, 1400 + Math.round(60 * Math.sin(i / 3))]).flat();
    const list = [
      { uid: 'free-a-t01', kind: 'toy', art: m.toy.find(t => !m.top.includes(t)), free: true, x: 0.41, y: 0.52, width: 0.11, angle: 4, cells: [10, 11] },
      { uid: 'free-a-h01', kind: 'heart', art: CATALOG.heart[0], free: true, x: 0.55, y: 0.6, width: 0.1, angle: 0, cells: [20] },
      { uid: 'free-a-r01', kind: 'toy', art: `${CATALOG.sets.retro.toy[0]}@retro`, free: true, x: 0.6, y: 0.7, width: 0.1, angle: 0, cells: [30] },
      { uid: 'free-a-p01', kind: 'toy', art: m.top[0], top: true, free: true, x: 0.5, y: 0.1, width: 0.2, angle: 0, cells: [40] },
      { uid: 'free-a-g01', kind: 'garland', art: m.garland[0], free: true, path: wave, cells: range(0, 600) },
      { uid: 'free-a-n01', kind: 'tinsel', art: m.tinsel[0], free: true, path: wave.map((v, i) => (i % 2 ? v + 900 : v)), cells: range(2000, 600) }
    ];
    const has = (b64, cells) => { const s = atob(b64); return cells.every(c => (s.charCodeAt(c >> 3) >> (c & 7)) & 1); };
    for (const p of list) {
      const before = sock.got.length;
      assert.equal((await w.post(`/api/t/${s.id}/place`, a, { placement: p })).status, 200, p.uid);
      // рассылка не позже 300 мс: у b сразу занятые клетки этой вещи, а самой вещи нет (кроме верхушки — её видят все)
      await w.advance(300);
      assert.ok(sock.got.length > before, `рассылка после ${p.uid}`);
      const pushed = JSON.parse(sock.got.at(-1)).state;
      assert.ok(has(isLine(p.kind) ? pushed.lines : pushed.toys, p.cells), `серое ${p.uid} в рассылке`);
      assert.deepEqual(pushed.placements.map(q => q.uid), p.top || list.slice(0, list.indexOf(p)).some(q => q.top) ? ['free-a-p01'] : [], `рассылка без чужих вещей после ${p.uid}`);
    }
    // длиннее предела — не принимается (приложение так длинно не шлёт: FriendsChecks)
    assert.equal((await w.post(`/api/t/${s.id}/place`, a, { placement: { ...list[4], uid: 'free-a-g02', path: [...wave, 1, 2], cells: [3000] } })).status, 400);
    assert.equal((await w.post(`/api/t/${s.id}/place`, a, { placement: { ...list[4], uid: 'free-a-g03', cells: range(3000, 601) } })).status, 400);
    for (const seen of [(await w.get(`/api/t/${s.id}`, b)).json, (await w.get(`/api/t/${s.id}`, b, { 'x-v': '2' })).json]) {
      assert.equal(seen.phase, 'decorating');
      assert.deepEqual(seen.placements.map(p => p.uid), ['free-a-p01'], 'из чужого — только верхушка');
      assert.equal(bits(seen.toys), 5, 'игрушки a — серым'); assert.equal(bits(seen.lines), 1200, 'линии a — серым');
      assert.equal(seen.me.no, 2); assert.equal(seen.left, 55, 'чужое не списано у меня');
    }
    // a видит своё целиком
    assert.deepEqual((await w.get(`/api/t/${s.id}`, a)).json.placements.map(p => p.uid), list.map(p => p.uid));
    // финал (время вышло): b получает всё по seq, точь-в-точь
    await w.advance(31 * MIN);
    const end = (await w.get(`/api/t/${s.id}`, b)).json;
    assert.equal(end.phase, 'finished');
    assert.deepEqual(end.placements.map(p => p.uid), list.map(p => p.uid), 'финал: все по seq');
    for (const p of list) {
      const q = end.placements.find(x => x.uid === p.uid);
      assert.equal(q.no, 1); assert.equal(q.kind, p.kind); assert.equal(q.art, p.art);
      if (p.path) assert.deepEqual(q.path, p.path, 'линия точь-в-точь'); else assert.deepEqual([q.x, q.y, q.width, q.angle], [p.x, p.y, p.width, p.angle]);
    }
  } finally { w.done(); }
});

test('р10 (владелец 24.12 19:30): серое чужое место — ни одной клетки любого вида; по своему можно', async () => {
  const w = await world();
  try {
    const [a, b] = [newDev(), newDev()];
    const s = (await w.post('/api/create', a, { tree: 'modern' })).json;
    await w.post('/api/join', b, { code: s.code });
    await w.post(`/api/t/${s.id}/start`, a);
    const toy = (uid, cells) => ({ uid, kind: 'toy', art: 'toy_03', free: true, x: 0.5, y: 0.5, width: 0.1, angle: 0, cells });
    const tin = (uid, cells) => ({ uid, kind: 'tinsel', art: CATALOG.sets.modern.tinsel[0], free: true, path: [1, 2, 300, 400], cells });
    const put = async (dev, p) => (await w.post(`/api/t/${s.id}/place`, dev, { placement: p }));
    // a: мишура 100 клеток и игрушка
    assert.equal((await put(a, tin('free-a-t01', range(1000, 100)))).status, 200);
    assert.equal((await put(a, toy('free-a-y01', range(200, 12)))).status, 200);
    // b: игрушка задела чужую мишуру одной клеткой из 12 — нельзя (р9 пускал до четверти)
    assert.deepEqual((await put(b, toy('free-b-y01', [1099, ...range(3000, 11)]))).json, { error: 'taken' });
    // b: мишура задела чужую игрушку одной клеткой из 60 — нельзя (р9 пускал до трети)
    assert.deepEqual((await put(b, tin('free-b-t01', [211, ...range(2000, 59)]))).json, { error: 'taken' });
    // b: мишура пересекла чужую мишуру (5 клеток из 60) — нельзя
    assert.deepEqual((await put(b, tin('free-b-t02', [...range(1050, 5), ...range(2100, 55)]))).json, { error: 'taken' });
    // a: своя игрушка на своей мишуре — можно; своя мишура через свою игрушку и мишуру (меньше трети) — можно
    assert.equal((await put(a, toy('free-a-y02', range(1010, 12)))).status, 200);
    assert.equal((await put(a, tin('free-a-t02', [...range(1080, 5), ...range(205, 3), ...range(2200, 52)]))).status, 200);
    // b: рядом, не задевая серого — можно
    assert.equal((await put(b, toy('free-b-y02', range(3000, 12)))).status, 200);
    // верхушку не отклоняем и на чужом
    assert.equal((await put(b, { ...toy('top-b-001', range(1000, 4)), art: CATALOG.sets.modern.top[0], top: true })).status, 200);
  } finally { w.done(); }
});

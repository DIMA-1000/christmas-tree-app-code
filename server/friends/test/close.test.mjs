/* р8 (владелец 24.12): красный ✕ на первом экране — создатель закрывает незаконченную ёлку у всех, участник выходит сам */
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { world, newDev } from './harness.mjs';

const v2 = { 'x-v': '2' };
const post = (w, path, dev, body = {}) => w.call('POST', path, dev, body, v2);

test('создатель закрывает комнату: ёлки нет у всех, код свободен, сразу можно создать новую', async () => {
  const w = await world();
  try {
    const [a, b] = [newDev(), newDev()];
    const s = (await post(w, '/api/create', a, { tree: 'modern' })).json;
    assert.equal((await post(w, '/api/join', b, { code: s.code })).status, 200);
    const sb = (await w.get(`/api/t/${s.id}/ws`, b, { upgrade: 'websocket' })).socket;
    // не создатель закрыть не может — только выйти
    const no = await post(w, `/api/t/${s.id}/close`, b);
    assert.equal(no.status, 403); assert.equal(no.json.error, 'owner');
    assert.equal((await w.get(`/api/t/${s.id}`, a)).json.members.length, 2, 'отказ ничего не меняет');
    assert.deepEqual((await post(w, `/api/t/${s.id}/close`, a)).json, { ok: true });
    assert.equal(sb.closedWith, 4010, 'у участника связь закрыта: ёлки нет');
    for (const d of [a, b]) { const r = await w.get(`/api/t/${s.id}`, d); assert.equal(r.status, 410); assert.equal(r.json.error, 'gone'); }
    assert.equal((await post(w, '/api/peek', newDev(), { code: s.code })).status, 404, 'по старому коду не войти');
    assert.equal(w.env.DB.raw.prepare('SELECT count(*) AS n FROM codes WHERE tree = ?').get(s.id).n, 0);
    assert.equal(w.env.DB.raw.prepare('SELECT count(*) AS n FROM seats WHERE tree = ?').get(s.id).n, 0);
    // повтор и закрытие уже закрытой — не вылет, а «ёлки нет»
    assert.equal((await post(w, `/api/t/${s.id}/close`, a)).status, 410);
    assert.equal((await post(w, `/api/t/${s.id}/leave`, b)).status, 410);
    const fresh = await post(w, '/api/create', a, { tree: 'modern' });
    assert.equal(fresh.status, 200); assert.notEqual(fresh.json.id, s.id);
    assert.equal(fresh.json.phase, 'lobby'); assert.equal(fresh.json.placements.length, 0);
  } finally { w.done(); }
});

test('создатель закрывает начатую ёлку: у всех 410, будильник не оживляет', async () => {
  const w = await world();
  try {
    const [a, b] = [newDev(), newDev()];
    const s = (await post(w, '/api/create', a, { tree: 'modern' })).json;
    await post(w, '/api/join', b, { code: s.code });
    assert.equal((await post(w, `/api/t/${s.id}/start`, a)).json.phase, 'decorating');
    assert.deepEqual((await post(w, `/api/t/${s.id}/close`, a)).json, { ok: true });
    assert.equal((await w.get(`/api/t/${s.id}`, b)).status, 410);
    assert.equal(w.env.TREE.hosts.get(s.id).storage.alarm, null);
    await w.advance(40 * 60_000);
    assert.equal((await w.get(`/api/t/${s.id}`, b)).status, 410);
  } finally { w.done(); }
});

test('участник выходит сам (leave), у остальных ёлка идёт; готовую ёлку close у других не стирает', async () => {
  const w = await world();
  try {
    const [a, b] = [newDev(), newDev()];
    const s = (await post(w, '/api/create', a, { tree: 'modern' })).json;
    await post(w, '/api/join', b, { code: s.code });
    assert.deepEqual((await post(w, `/api/t/${s.id}/leave`, b)).json, { ok: true });
    assert.equal((await w.get(`/api/t/${s.id}`, b)).status, 403);
    assert.equal((await w.get(`/api/t/${s.id}`, a)).json.members.length, 1);
    // одна ёлка до финала: создатель жмёт «закрыть» уже на готовой — у других она остаётся
    await post(w, '/api/join', b, { code: s.code });
    await post(w, `/api/t/${s.id}/start`, a);
    await w.advance(31 * 60_000);
    assert.equal((await w.get(`/api/t/${s.id}`, b)).json.phase, 'finished');
    assert.deepEqual((await post(w, `/api/t/${s.id}/close`, a)).json, { ok: true });
    assert.equal((await w.get(`/api/t/${s.id}`, b)).json.phase, 'finished');
  } finally { w.done(); }
});

test('сборки 50–53 (без close): прежние запросы работают как раньше; старая сборка видит закрытую ёлку как 410', async () => {
  const w = await world();
  try {
    const [a, b] = [newDev(), newDev()];
    // старая сборка без x-v: 2 (45/46/48) и новая — в одной ёлке
    const s = (await w.post('/api/create', a, { tree: 'modern' })).json;
    assert.equal((await w.post('/api/join', b, { code: s.code })).status, 200);
    assert.equal((await w.get(`/api/t/${s.id}`, b)).json.phase, 'lobby');
    assert.deepEqual((await post(w, `/api/t/${s.id}/close`, a)).json, { ok: true });
    const r = await w.get(`/api/t/${s.id}`, b);
    assert.equal(r.status, 410); assert.equal(r.json.error, 'gone');
    // GET и неизвестные запросы — как раньше
    assert.equal((await w.call('GET', `/api/t/${s.id}/close`, a)).status, 404);
  } finally { w.done(); }
});

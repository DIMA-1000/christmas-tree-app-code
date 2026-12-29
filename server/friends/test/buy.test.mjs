/* Раунд 6: покупка в «С друзьями» — проверка транзакции StoreKit 2, ёлка при создании, ретро только купившим, старые сборки */
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { world, newDev, START } from './harness.mjs';
import { APPLE_ROOT_G3, TRUST, paidProof, readCert, derSig } from '../src/apple.js';
import { deal, isRetro } from '../src/rules.js';

import { createStoreKitTestChain } from './generate-storekit-test-chain.mjs';
const chain = createStoreKitTestChain();
const TEST_ROOT = createHash('sha256').update(Buffer.from(chain.root, 'base64')).digest('hex');
if (!TRUST.roots.includes(TEST_ROOT)) TRUST.roots.push(TEST_ROOT);

const b64u = b => Buffer.from(b).toString('base64url');
const enc = s => new TextEncoder().encode(s);
const keyP = crypto.subtle.importKey('pkcs8', Buffer.from(chain.leafKey, 'base64'), { name: 'ECDSA', namedCurve: 'P-256' }, false, ['sign']);
const good = (extra = {}) => ({ transactionId: '2000000123456789', originalTransactionId: '2000000123456789', bundleId: 'com.example.christmastree', productId: 'com.example.christmastree.full', type: 'Non-Consumable', environment: 'Sandbox', purchaseDate: START - 1000, signedDate: Date.now(), ...extra });
async function jws(payload = good(), { x5c = [chain.leaf, chain.mid, chain.root], alg = 'ES256' } = {}) {
  const h = b64u(enc(JSON.stringify({ alg, x5c }))), p = b64u(enc(JSON.stringify(payload)));
  const sig = await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, await keyP, enc(`${h}.${p}`));
  return `${h}.${p}.${b64u(new Uint8Array(sig))}`;
}
const MIN = 60_000;
let cell = 0;
const piece = (kind, art, extra = {}) => {
  const line = kind === 'garland' || kind === 'tinsel', c = cell; cell += 3;
  return { uid: `f-${crypto.randomUUID()}`, kind, art, top: false, free: true, ...(line ? { path: [1, 2, 300, 400] } : { x: 0.5, y: 0.5, width: 0.1, angle: 0 }), cells: [c, c + 1, c + 2], ...extra };
};
const V2 = { 'x-v': '2' };

test('покупка: подпись StoreKit 2 до доверенного корня, наше приложение и товар', async () => {
  const w = await world();      // часы — START
  try {
    assert.equal(APPLE_ROOT_G3, '63343abfb89a6a03ebb57e9b3f5fa7be7c4f5c756f3017b3a8c488c3653e9179');
    assert.equal(await paidProof(await jws()), true);
    assert.equal(await paidProof(await jws(good({ environment: 'Production' }))), true);
    // чужое приложение, пробный товар, отзыв, локальная проверка Xcode
    for (const bad of [{ bundleId: 'com.example.otherapp' }, { productId: 'com.example.christmastree.trial3' }, { revocationDate: START - 10 }, { environment: 'Xcode' }, { signedDate: START + 60 * MIN }, { signedDate: 'x' }])
      assert.equal(await paidProof(await jws(good(bad))), false, JSON.stringify(bad));
    // подпись есть, а данные подменены
    const real = await jws(), [h, , s] = real.split('.');
    assert.equal(await paidProof(`${h}.${b64u(enc(JSON.stringify(good({ productId: 'com.example.christmastree.full', bundleId: 'com.example.christmastree', transactionId: '1' }))))}.${s}`), false);
    // испорченная подпись
    assert.equal(await paidProof(real.slice(0, -4) + (real.endsWith('AAAA') ? 'BBBB' : 'AAAA')), false);
    // лист без метки Apple, цепочка не в том порядке, без корня, не ES256
    assert.equal(await paidProof(await jws(good(), { x5c: [chain.plain, chain.mid, chain.root] })), false);
    assert.equal(await paidProof(await jws(good(), { x5c: [chain.mid, chain.leaf, chain.root] })), false);
    assert.equal(await paidProof(await jws(good(), { x5c: [chain.leaf, chain.mid] })), false);
    assert.equal(await paidProof(await jws(good(), { alg: 'HS256' })), false);
    // корень не доверен (по умолчанию доверен только Apple Root CA - G3)
    TRUST.roots.splice(TRUST.roots.indexOf(TEST_ROOT), 1);
    try { assert.equal(await paidProof(await jws()), false); } finally { TRUST.roots.push(TEST_ROOT); }
    // подписано после конца срока листа
    const leaf = readCert(Buffer.from(chain.leaf, 'base64'));
    const late = leaf.notAfter + 1000;
    assert.equal(await paidProof(await jws(good({ signedDate: late })), late), false);
    assert.equal(await paidProof(await jws(good({ signedDate: leaf.notBefore - 1000 }))), false);
    // мусор
    for (const junk of [undefined, null, 5, '', 'a.b.c', 'x'.repeat(20000), '..', `${b64u(enc('{"alg":"ES256","x5c":["AAAA","AAAA","AAAA"]}'))}.e30.AAAA`])
      assert.equal(await paidProof(junk), false);
    // подпись DER → r||s с ведущими нулями
    assert.deepEqual([...derSig(Uint8Array.from([0x30, 6, 2, 1, 5, 2, 1, 7]), 2)], [0, 5, 0, 7]);
  } finally { w.done(); }
});

test('создание: зелёная всем, особые ёлки только с покупкой; ёлку после создания не поменять (новые сборки)', async () => {
  const w = await world();
  try {
    const [a, b, c] = [newDev(), newDev(), newDev()];
    assert.deepEqual((await w.call('POST', '/api/create', a, { tree: 'white' }, V2)).json, { error: 'paid' });
    assert.deepEqual((await w.call('POST', '/api/create', a, { tree: 'candy', buy: 'not.a.jws' }, V2)).json, { error: 'paid' });
    assert.deepEqual((await w.call('POST', '/api/create', a, { tree: 'white', buy: await jws(good({ productId: 'com.example.christmastree.trial3' })) }, V2)).json, { error: 'paid' });
    const free = await w.call('POST', '/api/create', a, { tree: 'modern' }, V2);
    assert.equal(free.status, 200); assert.equal(free.json.tree, 'modern'); assert.equal(free.json.paid, false);
    const s = (await w.call('POST', '/api/create', b, { tree: 'candy', buy: await jws() }, V2)).json;
    assert.equal(s.tree, 'candy'); assert.equal(s.paid, true); assert.equal(s.owner, true);
    // ёлка одна для всех: смена запрещена новой сборке, даже создателю с покупкой
    assert.deepEqual((await w.call('POST', `/api/t/${s.id}/tree`, b, { tree: 'white' }, V2)).json, { error: 'closed' });
    // создатель новой сборки без заголовка (подделка «старой») — тоже нет: флаг у участника
    assert.deepEqual((await w.post(`/api/t/${s.id}/tree`, b, { tree: 'white' })).json, { error: 'closed' });
    assert.equal((await w.get(`/api/t/${s.id}`, b)).json.tree, 'candy');
    // старая сборка (45/46/48, без x-v): создаёт и меняет как раньше
    const old = (await w.post('/api/create', c, { tree: 'retro' })).json;
    assert.equal(old.tree, 'retro'); assert.equal(old.paid, false);
    assert.equal((await w.post(`/api/t/${old.id}/tree`, c, { tree: 'white' })).json.tree, 'white');
    // новая сборка на чужой (старой) ёлке ёлку не меняет
    assert.equal((await w.call('POST', '/api/join', a, { code: old.code }, V2)).status, 200);
  } finally { w.done(); }
});

test('ретро и сердечки вешает только купивший; купил позже — открыто, ёлка та же; старые сборки не проверяются', async () => {
  const w = await world();
  try {
    const [owner, poor, rich, legacy] = [newDev(), newDev(), newDev(), newDev()];
    const s = (await w.call('POST', '/api/create', owner, { tree: 'modern', buy: await jws() }, V2)).json;
    assert.equal((await w.call('POST', '/api/join', poor, { code: s.code }, V2)).json.paid, false);
    assert.equal((await w.call('POST', '/api/join', rich, { code: s.code, buy: await jws(good({ environment: 'Production' })) }, V2)).json.paid, true);
    assert.equal((await w.post('/api/join', legacy, { code: s.code })).json.paid, false);
    // покупка в комнате неверная — 403 paid
    assert.deepEqual((await w.call('POST', `/api/t/${s.id}/buy`, poor, { buy: 'x.y.z' }, V2)).json, { error: 'paid' });
    assert.deepEqual((await w.call('POST', `/api/t/${s.id}/buy`, poor, {}, V2)).json, { error: 'paid' });
    const go = (await w.call('POST', `/api/t/${s.id}/start`, owner, {}, V2)).json;
    assert.equal(go.phase, 'decorating');
    // раздача: у новой сборки без покупки нет ретро-кусков, остальным — как было; всего 110 поровну
    const hands = {};
    for (const [n, d] of Object.entries({ owner, poor, rich, legacy })) hands[n] = (await w.get(`/api/t/${s.id}`, d)).json;
    assert.ok(hands.poor.hand.every(p => !isRetro(p.kind, p.art, 'modern')), JSON.stringify(hands.poor.hand));
    assert.equal(Object.values(hands).reduce((n, h) => n + h.quota, 0), 110);
    assert.ok(Object.values(hands).every(h => h.quota === 27 || h.quota === 28));
    const left = hands.poor.left;
    // без покупки: сердечко, ретро с пометкой, половинка пары lx_ под видом «pair» — 403 paid, кусок не списан
    for (const p of [piece('heart', 'lx_s01'), piece('toy', 'toy_12@retro'), piece('garland', 'gar_01@retro'), piece('tinsel', 'tin_01@retro'), piece('pair', 'lx_p01'), piece('toy', 'toy_19@retro', { top: true })]) {
      const r = await w.call('POST', `/api/t/${s.id}/place`, poor, { placement: p }, V2);
      assert.deepEqual([r.status, r.json], [403, { error: 'paid' }], JSON.stringify(p));
    }
    // и без заголовка (флаг новой сборки уже у участника) — тоже нет
    assert.equal((await w.post(`/api/t/${s.id}/place`, poor, { placement: piece('heart', 'lx_s02') })).status, 403);
    // обычное — можно
    const ok = await w.call('POST', `/api/t/${s.id}/place`, poor, { placement: piece('toy', 'toy_03') }, V2);
    assert.equal(ok.status, 200); assert.equal(ok.json.left, left - 1);
    // купил позже: флаг, ёлка та же, ретро вешается
    const bought = await w.call('POST', `/api/t/${s.id}/buy`, poor, { buy: await jws() }, V2);
    assert.equal(bought.status, 200); assert.equal(bought.json.paid, true); assert.equal(bought.json.tree, 'modern');
    assert.equal((await w.call('POST', `/api/t/${s.id}/place`, poor, { placement: piece('heart', 'lx_s01') }, V2)).status, 200);
    assert.equal((await w.call('POST', `/api/t/${s.id}/place`, poor, { placement: piece('toy', 'toy_12@retro') }, V2)).status, 200);
    // купивший сразу и создатель — можно
    assert.equal((await w.call('POST', `/api/t/${s.id}/place`, rich, { placement: piece('heart', 'lx_s03') }, V2)).status, 200);
    assert.equal((await w.call('POST', `/api/t/${s.id}/place`, owner, { placement: piece('toy', 'toy_12@retro') }, V2)).status, 200);
    // старая сборка — как раньше (проверяет телефон)
    assert.equal((await w.post(`/api/t/${s.id}/place`, legacy, { placement: piece('heart', 'lx_s04') })).status, 200);
    // «купил» виден только мне
    assert.equal((await w.get(`/api/t/${s.id}`, legacy)).json.paid, false);
    // /buy не участника — 403 member
    assert.deepEqual((await w.call('POST', `/api/t/${s.id}/buy`, newDev(), { buy: await jws() }, V2)).json, { error: 'member' });
  } finally { w.done(); }
});

test('ёлка с набором retro: не купившему выдаются обычные с пометкой @modern; раздача поровну', async () => {
  const w = await world();
  try {
    const [a, b] = [newDev(), newDev()];
    const s = (await w.call('POST', '/api/create', a, { tree: 'retro', buy: await jws() }, V2)).json;
    await w.call('POST', '/api/join', b, { code: s.code }, V2);
    await w.call('POST', `/api/t/${s.id}/start`, a, {}, V2);
    const hb = (await w.get(`/api/t/${s.id}`, b)).json, ha = (await w.get(`/api/t/${s.id}`, a)).json;
    assert.equal(hb.quota, 55); assert.equal(ha.quota, 55);
    assert.ok(hb.hand.every(p => p.art.endsWith('@modern') && !isRetro(p.kind, p.art, 'retro')), JSON.stringify(hb.hand.slice(0, 5)));
    assert.ok(ha.hand.some(p => isRetro(p.kind, p.art, 'retro')));
    // у не купившего на ретро-ёлке ретро-игрушка без пометки — нет, обычная с пометкой — да
    assert.equal((await w.call('POST', `/api/t/${s.id}/place`, b, { placement: piece('toy', 'toy_12') }, V2)).status, 403);
    assert.equal((await w.call('POST', `/api/t/${s.id}/place`, b, { placement: piece('toy', 'toy_03@modern') }, V2)).status, 200);
    // выданный кусок (как вешают сборки 45/46) тоже вешается
    const p = hb.hand.find(x => !x.top && x.kind === 'toy');
    const r = await w.call('POST', `/api/t/${s.id}/place`, b, { placement: { uid: p.uid, kind: p.kind, art: p.art, top: false, x: 0.3, y: 0.6, width: 0.1, angle: 0, cells: [3500] } }, V2);
    assert.equal(r.status, 200);
  } finally { w.done(); }
});

test('deal: ретро-куски только покупателям, у остальных обычные того же вида, всего 110 поровну', () => {
  for (const tree of ['modern', 'retro', 'white']) for (const n of [1, 2, 7, 30]) {
    const plain = Array.from({ length: n }, (_, i) => i % 2 === 0);
    const hands = deal(tree, n, plain);
    assert.equal(hands.flat().length, 110);
    assert.ok(Math.max(...hands.map(h => h.length)) - Math.min(...hands.map(h => h.length)) <= 1);
    assert.equal(hands.flat().filter(p => p.top).length, 1);
    hands.forEach((h, k) => { if (plain[k]) assert.ok(h.every(p => !isRetro(p.kind, p.art, tree)), `${tree} ${n} ${k}`); });
    // гирлянды и мишура остаются гирляндами и мишурой
    assert.equal(hands.flat().filter(p => p.kind === 'garland').length, Math.round(110 * 0.13));
  }
  assert.ok(deal('modern', 3).flat().some(p => p.kind === 'heart'), 'без отметок — как раньше');
});

test('ёлки, созданные до выкладки (без столбцов «новая сборка/купил»), работают дальше', async () => {
  const w = await world();
  try {
    const [a, b] = [newDev(), newDev()];
    const s = (await w.post('/api/create', a, { tree: 'white' })).json;
    // база как у прежней выкладки
    const host = w.env.TREE.hosts.get(s.id);
    host.storage.sql.exec('CREATE TABLE m0 AS SELECT no, devh, emblem, joined, seen, doneAt FROM members; DROP TABLE members; ALTER TABLE m0 RENAME TO members;');
    w.env.TREE.evict(s.id);
    const st = await w.get(`/api/t/${s.id}`, a);
    assert.equal(st.status, 200); assert.equal(st.json.paid, false); assert.equal(st.json.tree, 'white');
    assert.equal((await w.call('POST', '/api/join', b, { code: s.code, buy: await jws() }, V2)).json.paid, true);
    w.env.TREE.evict(s.id);
    assert.equal((await w.get(`/api/t/${s.id}`, b)).json.paid, true);
    assert.equal((await w.post(`/api/t/${s.id}/start`, a)).json.phase, 'decorating');
  } finally { w.done(); }
});

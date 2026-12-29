import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { world, newDev } from './harness.mjs';
import { language, TEXTS } from '../src/page.js';
import { fresh } from '../tools/build-catalog.mjs';

test('язык страницы по Accept-Language', () => {
  const cases = { 'ja-JP,ja;q=0.9,en;q=0.8': 'ja', 'ko-KR': 'ko', 'zh-TW,zh;q=0.9': 'zh-Hant', 'zh-Hant-HK': 'zh-Hant', 'zh-CN': 'zh-Hans', 'zh': 'zh-Hans',
    'pt-BR': 'pt', 'fr-CA;q=0.5, de': 'de', 'xx, ru;q=0.1': 'ru', 'in-ID': 'id', 'th': 'th', 'vi-VN': 'vi', 'es-419': 'es', 'it-IT': 'it', '': 'en', 'en-GB': 'en', 'nl': 'en', 'de;q=0': 'en' };
  for (const [h, l] of Object.entries(cases)) assert.equal(language(h), l, h);
  assert.deepEqual(Object.keys(TEXTS).sort(), ['de', 'en', 'es', 'fr', 'id', 'it', 'ja', 'ko', 'pt', 'ru', 'th', 'vi', 'zh-Hans', 'zh-Hant'].sort());
  for (const t of Object.values(TEXTS)) {
    assert.deepEqual(Object.keys(t).sort(), ['get', 'invite', 'late', 'lateStep', 'name', 'open', 'step', 'tag'].sort());
    assert.equal(t.tag.length, 3);
    assert.ok(!/free|бесплат|無料|무료|免费|免費|gratis|gratuit|kostenlos|ฟรี|miễn phí|gratuito/i.test(JSON.stringify(t)), 'без «бесплатно»');
  }
});

test('страницы: корень, код, просроченный код, AASA, картинки', async () => {
  const w = await world();
  try {
    const a = newDev();
    const s = (await w.post('/api/create', a, { tree: 'modern' })).json;
    const home = await w.get('/', null, { 'accept-language': 'ko-KR' });
    assert.equal(home.status, 200);
    assert.match(home.text, /lang="ko"/); assert.match(home.text, /친구들과 동시에/); assert.ok(home.text.includes('https://example.invalid/app')); assert.doesNotMatch(home.text, /apple-itunes-app/);
    assert.match(home.text, /og:image" content="https:\/\/tree\.example\.invalid\/og\.jpg/);
    const page = await w.get(`/${s.code}`, null, { 'accept-language': 'ja' });
    assert.equal(page.status, 200);
    assert.match(page.text, new RegExp(`christmas-tree://t/${s.code}`));
    assert.match(page.text, /アプリをダウンロードしてコードを入力/);
    assert.ok([...s.code].every(d => page.text.includes(`<b>${d}</b>`)));
    assert.match(page.text, /noindex/); assert.equal(page.headers.get('cache-control'), 'no-store');
    const missing = s.code === '99999' ? '88888' : '99999';
    const late = await w.get(`/${missing}`, null, { 'accept-language': 'en-US' });
    assert.match(late.text, /This tree is closed to new guests/); assert.doesNotMatch(late.text, /christmas-tree:\/\//);
    assert.equal((await w.get('/nothing')).status, 404);
    assert.equal((await w.call('HEAD', '/')).text, '');
    const aasa = await w.get('/.well-known/apple-app-site-association');
    assert.equal(aasa.headers.get('content-type'), 'application/json; charset=utf-8');
    assert.equal(aasa.json.applinks.details[0].appIDs[0], 'TEAMIDPLACEHOLDER.com.example.christmastree');
    assert.equal(aasa.json.applinks.details[0].components[0]['/'], '/$(digit)$(digit)$(digit)$(digit)$(digit)');
    assert.equal((await w.get('/og.jpg')).status, 404, 'в исходниках картинок нет — их вписывает сборка');
  } finally { w.done(); }
});

test('сборка: один файл, картинки внутри, метаданные; каталог свежий', async () => {
  execFileSync(process.execPath, [new URL('../build.mjs', import.meta.url).pathname], { env: { ...process.env, D1_ID: 'test-d1' } });
  assert.equal(readFileSync(new URL('../src/catalog.js', import.meta.url), 'utf8'), fresh());
  const meta = JSON.parse(readFileSync(new URL('../dist/metadata.json', import.meta.url), 'utf8'));
  assert.equal(meta.main_module, 'worker.js');
  assert.deepEqual(meta.migrations, { new_tag: 'v1', new_sqlite_classes: ['Tree'] });
  assert.deepEqual(meta.bindings.map(b => [b.type, b.name]), [['durable_object_namespace', 'TREE'], ['d1', 'DB'], ['ratelimit', 'RL']]);
  assert.deepEqual(meta.bindings[2].simple, { limit: 120, period: 60 });
  assert.equal(meta.bindings[1].id, 'test-d1');
  const code = readFileSync(new URL('../dist/worker.js', import.meta.url), 'utf8');
  assert.doesNotMatch(code, /^import /m);
  const w = await world(new URL(`../dist/worker.js?${Date.now()}`, import.meta.url).href);
  try {
    const og = await w.get('/og.jpg');
    assert.equal(og.status, 200); assert.equal(og.headers.get('content-type'), 'image/jpeg');
    const icon = await w.get('/icon.webp');
    assert.equal(icon.status, 200);
    // собранный файл работает так же
    const a = newDev(), s = (await w.post('/api/create', a, { tree: 'retro' })).json;
    assert.equal(s.phase, 'lobby');
    assert.equal((await w.post(`/api/t/${s.id}/start`, a)).json.hand.length, 110);
  } finally { w.done(); }
});

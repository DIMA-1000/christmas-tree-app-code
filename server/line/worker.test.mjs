import { test } from 'node:test';
import assert from 'node:assert/strict';
import worker, { cleanLink } from './worker.js';

const env = {
  LINE_LIFF_ID: '12345-test', LINE_CONFIRM_URL: 'https://line.example.invalid/confirm',
  FRIENDS_BACKEND_HOST: 'tree.example.invalid', APP_STORE_URL: 'https://example.invalid/app', IMG: {}
};

test('no provider configuration fails closed', async () => {
  for (const path of ['/line/tree', '/api/tree/line/up']) {
    const r = await worker.fetch(new Request('https://example.invalid' + path), {});
    assert.equal(r.status, 503);
    assert.equal((await r.json()).error, 'unconfigured');
  }
});
test('configured page and approved links use only configured examples', async () => {
  const r = await worker.fetch(new Request('https://example.invalid/line/tree'), env);
  assert.equal(r.status, 200);
  const html = await r.text();
  assert.ok(html.includes('12345-test'));
  assert.ok(html.includes('https://line.example.invalid/confirm'));
  const cfg = { host: env.FRIENDS_BACKEND_HOST, appStore: env.APP_STORE_URL };
  assert.equal(cleanLink('https://tree.example.invalid/12345', cfg), 'https://tree.example.invalid/12345');
  assert.equal(cleanLink('https://other.example.invalid/12345', cfg), env.APP_STORE_URL);
});

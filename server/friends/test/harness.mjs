/* Заглушки Cloudflare для node --test: D1 и SQLite Durable Object поверх node:sqlite, сокеты, будильники. В сеть не ходит */
import { DatabaseSync } from 'node:sqlite';
import { readFileSync } from 'node:fs';
import { mock } from 'node:test';

/* ───────── D1 ───────── */
export function makeD1() {
  const db = new DatabaseSync(':memory:');
  db.exec(readFileSync(new URL('../schema.sql', import.meta.url), 'utf8'));
  const norm = a => a.map(x => (x === undefined ? null : x));
  const statement = sql => {
    const s = { args: [], bind(...a) { s.args = norm(a); return s; } };
    const rows = () => db.prepare(sql).all(...s.args);
    s.first = async () => { await 0; return rows()[0] ?? null; };
    s.all = async () => { await 0; return { results: rows(), meta: {} }; };
    s.run = async () => { await 0; const r = db.prepare(sql).run(...s.args); return { meta: { changes: r.changes } }; };
    s.now = () => (/^\s*(SELECT|WITH)\b/i.test(sql) || /RETURNING/i.test(sql) ? { results: rows() } : { results: [], meta: { changes: db.prepare(sql).run(...s.args).changes } });
    return s;
  };
  return {
    raw: db,
    prepare: statement,
    async batch(list) {
      await 0; db.exec('BEGIN');
      try { const out = list.map(s => s.now()); db.exec('COMMIT'); return out; } catch (e) { db.exec('ROLLBACK'); throw e; }
    }
  };
}

/* ───────── сокеты ───────── */
class Socket {
  constructor() { this.readyState = 1; this.got = []; this.closedWith = null; this.attachment = null; }
  serializeAttachment(v) { this.attachment = structuredClone(v); }
  deserializeAttachment() { return structuredClone(this.attachment); }
}
globalThis.WebSocketRequestResponsePair = class { constructor(request, response) { this.request = request; this.response = response; } };
globalThis.WebSocketPair = class {
  constructor() {
    const client = new Socket(), server = new Socket();
    client.peer = server; server.peer = client;
    server.send = m => { if (server.readyState !== 1) throw new Error('closed'); client.got.push(m); };
    server.close = (code) => { if (server.readyState !== 1) throw new Error('closed'); server.readyState = client.readyState = 3; client.closedWith = code; };
    client.send = m => {
      const host = server.host, auto = host?.auto;
      if (auto && m === auto.request) { server.pinged = new Date(); client.got.push(auto.response); return; }
      return host?.obj.webSocketMessage(server, m);
    };
    client.close = async (code = 1000) => { if (client.readyState !== 1) return; client.readyState = 3; server.readyState = 2; await server.host?.obj.webSocketClose(server, code, '', true); server.readyState = 3; };
    /** телефон пропал без закрытия */
    client.vanish = () => { client.readyState = 3; client.send = () => {}; };
    this[0] = client; this[1] = server;
  }
};
const RealResponse = globalThis.Response;
globalThis.Response = class extends RealResponse {
  constructor(body, init = {}) {
    if (init.status === 101) { super(null, { ...init, status: 200 }); Object.defineProperty(this, 'status', { value: 101 }); this.webSocket = init.webSocket; }
    else super(body, init);
  }
};

/* ───────── Durable Objects ───────── */
function storage(host) {
  let db = new DatabaseSync(':memory:');
  const s = {
    sql: {
      exec(q, ...args) {
        const many = q.split(';').filter(x => x.trim()).length > 1;
        if (many) { db.exec(q); return { toArray: () => [], one: () => null }; }
        const st = db.prepare(q), list = /^\s*(SELECT|WITH|PRAGMA)\b/i.test(q) || /RETURNING/i.test(q) ? st.all(...args) : (st.run(...args), []);
        return { toArray: () => list, one: () => list[0] };
      }
    },
    alarm: null,
    async setAlarm(t) { s.alarm = +t; },
    async deleteAlarm() { s.alarm = null; },
    async getAlarm() { return s.alarm; },
    async deleteAll() { db.close(); db = new DatabaseSync(':memory:'); host.wiped = true; }
  };
  return s;
}

export function makeNamespace(Class, env) {
  const hosts = new Map();
  const make = id => {
    const host = hosts.get(id) ?? { id, sockets: [], wiped: false };
    host.storage ??= storage(host);
    host.ctx = {
      storage: host.storage,
      id: { toString: () => id },
      setWebSocketAutoResponse(pair) { host.auto = pair; },
      acceptWebSocket(ws, tags = []) { ws.host = host; ws.tags = tags; host.sockets.push(ws); },
      getWebSockets(tag) { host.sockets = host.sockets.filter(w => w.readyState !== 3); return host.sockets.filter(w => tag === undefined || w.tags.includes(tag)); },
      getWebSocketAutoResponseTimestamp(ws) { return ws.pinged ?? null; },
      waitUntil() {}
    };
    host.obj = new Class(host.ctx, env);
    hosts.set(id, host);
    return host;
  };
  const ns = {
    hosts,
    newUniqueId() { const id = [...crypto.getRandomValues(new Uint8Array(32))].map(b => b.toString(16).padStart(2, '0')).join(''); make(id); return { toString: () => id }; },
    idFromString(s) { if (!hosts.has(s)) throw new TypeError('Invalid Durable Object ID'); return { toString: () => s }; },
    get(id) { const h = hosts.get(id.toString()); return { fetch: (url, init) => h.obj.fetch(new Request(url, init)) }; },
    /** объект выгружен из памяти: остаётся только база */
    evict(id) { const h = hosts.get(id); h.sockets.forEach(w => { w.host = null; }); make(id); h.sockets.forEach(w => { w.host = h; }); }
  };
  return ns;
}

/* ───────── всё вместе ───────── */
export const START = Date.UTC(2026, 11, 24, 18, 0, 0);
export async function world(module = '../src/worker.js') {
  mock.timers.reset();
  mock.timers.enable({ apis: ['Date', 'setTimeout'], now: START });
  const { default: worker, Tree } = await import(module);
  const env = { DB: makeD1() };
  env.TREE = makeNamespace(Tree, env);
  const later = [];
  const ctx = { waitUntil: p => later.push(p) };

  const w = {
    env,
    async call(method, path, dev, body, headers = {}) {
      const h = { ...(dev ? { 'x-app': '6', 'x-dev': dev } : {}), ...headers };
      if (body !== undefined) h['content-type'] = 'application/json';
      const res = await worker.fetch(new Request(`https://tree.example.invalid${path}`, { method, headers: h, body: body === undefined ? undefined : (typeof body === 'string' ? body : JSON.stringify(body)) }), env, ctx);
      await Promise.allSettled(later.splice(0));
      const text = res.status === 101 ? '' : await res.text();
      let json; try { json = JSON.parse(text); } catch { json = undefined; }
      return { status: res.status, json, text, headers: res.headers, socket: res.webSocket };
    },
    post: (path, dev, body = {}) => w.call('POST', path, dev, body),
    get: (path, dev, headers) => w.call('GET', path, dev, undefined, headers),
    /** время идёт: срабатывают таймеры рассылки и будильники объектов */
    async advance(ms) {
      const end = Date.now() + ms;
      for (;;) {
        const due = [...env.TREE.hosts.values()].filter(h => h.storage.alarm !== null && h.storage.alarm <= end).sort((a, b) => a.storage.alarm - b.storage.alarm)[0];
        if (!due) break;
        mock.timers.tick(Math.max(0, due.storage.alarm - Date.now()));
        due.storage.alarm = null;
        await due.obj.alarm();
        await flush();
      }
      mock.timers.tick(Math.max(0, end - Date.now()));
      await flush();
    },
    done() { mock.timers.reset(); }
  };
  return w;
}
export const flush = async () => { for (let i = 0; i < 5; i++) await new Promise(r => setImmediate(r)); };
export const newDev = () => [...crypto.getRandomValues(new Uint8Array(16))].map(b => b.toString(16).padStart(2, '0')).join('');

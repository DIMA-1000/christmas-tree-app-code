/* Одна ёлка = один Durable Object: все изменения идут по очереди, люди друг другу не мешают.
   Память — копия SQLite; после сна объекта поднимается из базы. Вызовы сюда делает только worker.js. */
import {
  AWAY_MS, EXTEND_MS, EXTENDS, FULL_SHARE, KEEP_MS, LINE_OVERLAP, LOBBY_MS, MOST, OTHER_OVERLAP, PLAY_MS, PUSH_MS, TOY_OVERLAP,
  cover, deal, emptyMask, fail, freePiece, isLine, isRetro, isTree, maskText, overlap, pickEmblem, readLook, readPlacement, reply, spend
} from './rules.js';
import { CATALOG } from './catalog.js';
import { closeCode, dropTree } from './codes.js';

const TABLES = `
CREATE TABLE IF NOT EXISTS tree (one INTEGER PRIMARY KEY CHECK (one = 1), body TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS members (no INTEGER PRIMARY KEY, devh TEXT, emblem TEXT NOT NULL, joined INTEGER NOT NULL, seen INTEGER NOT NULL, doneAt INTEGER, client INTEGER NOT NULL DEFAULT 0, paid INTEGER NOT NULL DEFAULT 0);
CREATE TABLE IF NOT EXISTS pieces (uid TEXT PRIMARY KEY, no INTEGER NOT NULL, kind TEXT NOT NULL, art TEXT NOT NULL, top INTEGER NOT NULL, hung INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS placements (seq INTEGER PRIMARY KEY, body TEXT NOT NULL);`;

export class Tree {
  constructor(ctx, env) {
    this.ctx = ctx; this.env = env; this.sql = ctx.storage.sql;
    this.reset();
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair('ping', 'pong'));
  }

  /** забыть память: следующий вызов прочитает базу */
  reset() { this.t = undefined; this.members = []; this.pieces = new Map(); this.placements = []; this.toys = emptyMask(); this.lines = emptyMask(); this.alarmAt = null; this.jobs = []; }

  load() {
    if (this.t !== undefined) return this.t;
    const rows = (q, ...a) => this.sql.exec(q, ...a).toArray();
    if (!rows("SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'tree'").length) return this.t = null;
    const r = rows('SELECT body FROM tree')[0];
    if (!r) return this.t = null;
    // раунд 6: у ёлок, созданных до выкладки, нет столбцов «новая сборка» и «купил»
    try { this.sql.exec('SELECT client, paid FROM members LIMIT 1'); } catch {
      this.sql.exec('ALTER TABLE members ADD COLUMN client INTEGER NOT NULL DEFAULT 0');
      this.sql.exec('ALTER TABLE members ADD COLUMN paid INTEGER NOT NULL DEFAULT 0');
    }
    this.members = rows('SELECT * FROM members ORDER BY joined, no');
    this.pieces = new Map(rows('SELECT * FROM pieces ORDER BY rowid').map(p => [p.uid, { ...p, top: !!p.top, hung: !!p.hung }]));
    this.placements = rows('SELECT body FROM placements ORDER BY seq').map(p => JSON.parse(p.body));
    for (const p of this.placements) cover(isLine(p.kind) ? this.lines : this.toys, p.cells);
    return this.t = JSON.parse(r.body);
  }

  /* ───────── входы ───────── */
  async fetch(req) {
    const op = new URL(req.url).pathname.slice(1);
    const body = req.method === 'POST' ? await req.json() : { devh: req.headers.get('x-devh') };
    let res;
    try {
      const now = Date.now();
      this.load(); this.tick(now);
      res = this.run(op, body, now);
      this.schedule(now);
    } catch (e) { console.error('tree', op, e?.message); this.reset(); res = fail('server', 500); }
    await this.settle();
    return res;
  }

  async alarm() {
    this.alarmAt = null;
    const now = Date.now();
    // ошибка — будильник повторит сам, а память перечитается из базы
    try { this.load(); this.tick(now); this.schedule(now); } catch (e) { this.reset(); throw e; } finally { await this.settle(); }
  }

  webSocketMessage(ws, text) { if (text === 'ping') ws.send('pong'); }
  webSocketClose(ws, code) { try { ws.close(code === 1005 || code === 1006 ? 1000 : code, ''); } catch { /* уже закрыт */ } return this.gone(ws); }
  webSocketError(ws) { return this.gone(ws); }

  /** связь пропала: с этой минуты человек «ушёл» */
  async gone(ws) {
    if (!this.load()) return;
    const now = Date.now(), m = this.byDev(ws.deserializeAttachment()?.devh);
    try {
      this.tick(now);
      if (m && this.t) this.touch(m, now);
      this.schedule(now, ws);
    } catch (e) { console.error('tree close', e?.message); this.reset(); }
    await this.settle();
  }

  /** дождаться базы кодов; её сбой ёлке не мешает — у кода есть свой срок */
  async settle() { const j = this.jobs; this.jobs = []; await Promise.allSettled(j); }

  run(op, b, now) {
    if (op === 'create') return this.create(b, now);
    if (!this.t) return op === 'forget' ? reply({ ok: true }) : fail('gone', 410);
    const me = this.byDev(b.devh);
    if (op === 'peek') return me || this.t.phase === 'lobby' ? reply({ tree: this.t.tree, count: this.members.length }) : fail('notfound', 404);
    if (op === 'join') return this.join(b, me, now);
    if (op === 'forget') { if (me) this.forget(me, now); return reply({ ok: true }); }
    if (!me) return fail('member', 403);
    this.touch(me, now);
    const marked = this.mark(me, b);
    switch (op) {
      case 'state': return reply(this.view(me, now));
      case 'start': return this.start(me, now);
      case 'extend': return this.extend(me, now);
      case 'place': return this.place(me, b.placement, now);
      case 'tree': return this.setTree(me, b, now);
      case 'look': return this.setLook(me, b, now);
      // купил позже: ретро открыто, ёлка та же
      case 'buy': if (marked) this.changed(); return reply(this.view(me, now));
      case 'leave': this.leave(me, now); return reply({ ok: true });
      case 'close': return this.close(me, now);
      case 'full': return this.full(me, now);
      case 'ws': return this.connect(me, now);
    }
    return fail('notfound', 404);
  }

  /* ───────── комната ───────── */
  create({ id, code, tree, devh, client, paid }, now) {
    if (this.t) return fail('closed', 409);
    this.sql.exec(TABLES);
    this.t = { id, code, tree, phase: 'lobby', lobbyEnds: now + LOBBY_MS, extends: 0, endsAt: null, finishedAt: null, owner: 1, total: 0, rev: 0 };
    const me = this.enter(devh, now, client, paid);
    this.changed();
    return reply(this.view(me, now));
  }

  enter(devh, now, client, paid) {
    const taken = new Set(this.members.map(m => m.no));
    let no = 1; while (taken.has(no)) no++;
    const joined = Math.max(now, ...this.members.map(m => m.joined + 1));
    const m = { no, devh, emblem: pickEmblem(new Set(this.members.map(x => x.emblem))), joined, seen: now, doneAt: null, client: client ? 1 : 0, paid: paid ? 1 : 0 };
    this.members.push(m);
    this.saveMember(m);
    return m;
  }

  join(b, me, now) {
    if (me) { this.touch(me, now); if (this.mark(me, b)) this.changed(); return reply(this.view(me, now)); }
    if (this.t.phase !== 'lobby') return fail('notfound', 404);
    if (this.members.length >= MOST) return fail('full', 409);
    me = this.enter(b.devh, now, b.client, b.paid);
    this.changed();
    return reply(this.view(me, now));
  }

  start(me, now) {
    if (me.no !== this.t.owner) return fail('owner', 403);
    // таймер мог успеть раньше пальца: ёлка уже началась — просто её состояние
    if (this.t.phase === 'lobby') this.begin(now);
    return this.t.phase === 'decorating' ? reply(this.view(me, now)) : fail('closed', 409);
  }

  extend(me, now) {
    if (me.no !== this.t.owner) return fail('owner', 403);
    if (this.t.phase !== 'lobby' || this.t.extends >= EXTENDS) return fail('closed', 409);
    this.t.extends++; this.t.lobbyEnds += EXTEND_MS;
    this.changed();
    return reply(this.view(me, now));
  }

  /** новая сборка (x-v: 2) и покупка, проверенная воркером: флаги участника только включаются. true — что-то поменялось */
  mark(me, b) {
    const client = me.client || (b.client ? 1 : 0), paid = me.paid || (b.paid ? 1 : 0);
    if (client === me.client && paid === me.paid) return false;
    me.client = client; me.paid = paid;
    this.saveMember(me);
    return true;
  }

  /** 23.12, только сборки 45/46/48: создатель меняет ёлку у всех. До старта — любую; пока украшают — только с тем же набором
   *  (обычная, белая, пастельная), иначе повешенное потеряло бы картинки. Раунд 6: в новой модели ёлка после создания одна для всех */
  setTree(me, b, now) {
    if (b.client || me.client) return fail('closed', 409);
    if (me.no !== this.t.owner) return fail('owner', 403);
    if (!isTree(b.tree)) return fail('bad', 400);
    if (this.t.phase === 'finished') return fail('closed', 409);
    if (this.t.phase === 'decorating' && CATALOG.trees[b.tree] !== CATALOG.trees[this.t.tree]) return fail('closed', 409);
    if (b.tree !== this.t.tree) { this.t.tree = b.tree; this.changed(); }
    return reply(this.view(me, now));
  }

  /** 23.12: фон и снег создателя — для итогового ролика у всех */
  setLook(me, b, now) {
    if (me.no !== this.t.owner) return fail('owner', 403);
    const look = readLook(b);
    if (!look) return fail('bad', 400);
    if (JSON.stringify(look) !== JSON.stringify(this.t.look ?? null)) { this.t.look = look; this.changed(); }
    return reply(this.view(me, now));
  }

  leave(me, now) {
    this.hangUp(me.devh, 4003, 'left');
    if (this.t.phase === 'lobby') this.remove(me);
    else this.touch(me, now);      // ушёл из начатой: его место за ним, ждём не дольше AWAY_MS после остальных
  }

  /** р8 (владелец 24.12): красный ✕ на первом экране. Создатель — незаконченная ёлка закрывается у всех: объект стирается,
   *  сокеты закрываются с 4010, следующий запрос любого участника — 410 gone (сборки 50–53 так же видят ёлку, которой не стало).
   *  Не создатель — 403 owner (приложение тогда просто выходит через leave). Готовая ёлка у остальных остаётся: создатель только выходит */
  close(me, now) {
    if (me.no !== this.t.owner) return fail('owner', 403);
    if (this.t.phase === 'finished') { this.leave(me, now); return reply({ ok: true }); }
    this.purge();
    return reply({ ok: true });
  }

  /** убрать из комнаты; ушёл создатель — им становится следующий, никого — ёлки нет */
  remove(me) {
    this.members = this.members.filter(m => m !== me);
    this.sql.exec('DELETE FROM members WHERE no = ?', me.no);
    this.jobs.push(this.env.DB.prepare('DELETE FROM seats WHERE devh = ? AND tree = ?').bind(me.devh, this.t.id).run());
    if (!this.members.length) return this.purge();
    if (this.t.owner === me.no) this.t.owner = this.members[0].no;
    this.changed();
  }

  /** «удалить все данные»: в комнате — вышел; дальше стираем номер установки и всё неповешенное, повешенное остаётся без хозяина */
  forget(me, now) {
    this.hangUp(me.devh, 4003, 'left');
    if (this.t.phase === 'lobby') return this.remove(me);
    me.devh = null; me.doneAt ??= now;
    this.saveMember(me);
    for (const p of this.pieces.values()) if (p.no === me.no && !p.hung) { this.pieces.delete(p.uid); if (this.t.phase === 'decorating') this.t.total--; }
    this.sql.exec('DELETE FROM pieces WHERE no = ? AND hung = 0', me.no);
    if (this.members.every(m => !m.devh)) return this.purge();
    this.changed();
    this.tick(now);
  }

  /* ───────── украшение ───────── */
  begin(now) {
    // новой сборке без покупки ретро-кусков не даём (сборки 45/46/48 — как раньше)
    const hands = deal(this.t.tree, this.members.length, this.members.map(m => !!m.client && !m.paid));
    this.members.forEach((m, i) => hands[i].forEach(p => {
      this.pieces.set(p.uid, { ...p, no: m.no, hung: false });
      this.sql.exec('INSERT INTO pieces (uid, no, kind, art, top, hung) VALUES (?, ?, ?, ?, ?, 0)', p.uid, m.no, p.kind, p.art, p.top ? 1 : 0);
    }));
    Object.assign(this.t, { phase: 'decorating', endsAt: now + PLAY_MS, total: this.pieces.size });
    this.jobs.push(closeCode(this.env.DB, this.t.code, this.t.id));
    this.changed();
  }

  place(me, p, now) {
    const piece = this.pieces.get(p?.uid);
    // сборки после 46: украшение выбрано свободно, списывается один кусок из руки
    if (!piece && p?.free === true) return this.placeFree(me, p, now);
    if (!piece || piece.no !== me.no) return this.t.phase === 'decorating' ? fail('bad', 400) : fail('closed', 409);
    if (piece.hung) return reply(this.view(me, now));
    if (this.t.phase !== 'decorating') return fail('closed', 409);
    const q = readPlacement(p, piece);
    if (!q) return fail('bad', 400);
    return this.hang(me, q, piece, now);
  }

  /** свободный выбор: любое украшение, верхушку может повесить любой (прежняя снимается). Повтор uid — 200 и состояние */
  placeFree(me, p, now) {
    if (this.placements.some(x => x.uid === p.uid && x.no === me.no)) return reply(this.view(me, now));
    if (this.t.phase !== 'decorating') return fail('closed', 409);
    const want = freePiece(p, this.t.tree);
    if (!want || this.pieces.has(want.uid) || this.placements.some(x => x.uid === want.uid)) return fail('bad', 400);
    const q = readPlacement(p, want);
    if (!q) return fail('bad', 400);
    const piece = spend(this.hand(me), want);
    if (!piece) return fail('spent', 409);
    return this.hang(me, q, piece, now);
  }

  /** повесить q, списав кусок piece */
  hang(me, q, piece, now) {
    // раунд 6: ретро и сердечки — только купившему (сборки 45/46/48 не проверяем). Кусок не списан
    if (me.client && !me.paid && isRetro(q.kind, q.art, this.t.tree)) return fail('paid', 403);
    const line = isLine(q.kind), mask = line ? this.lines : this.toys;
    // макушка одна и место верхушки приложение не выбирает: её не отклоняем, иначе она не повесится никогда
    if (!q.top && overlap(mask, q.cells) > (line ? LINE_OVERLAP : TOY_OVERLAP)) return fail('taken', 409);
    // р10 (владелец 24.12 19:30): серое чужое место занято для всего — ни игрушку на чужую мишуру, гирлянду или игрушку, ни линию по чужим
    // игрушкам и линиям, ни одной клетки (р9 пускал четверть игрушки и треть линии — мишура проходила по серому). По своему можно
    if (!q.top) { const other = emptyMask(); for (const x of this.placements) if (x.no !== me.no && !x.top) cover(other, x.cells);
      if (overlap(other, q.cells) > OTHER_OVERLAP) return fail('taken', 409); }
    if (q.top) this.dropTop();
    q.seq = (this.placements.at(-1)?.seq ?? 0) + 1; q.no = me.no;
    this.sql.exec('INSERT INTO placements (seq, body) VALUES (?, ?)', q.seq, JSON.stringify(q));
    this.sql.exec('UPDATE pieces SET hung = 1 WHERE uid = ?', piece.uid);
    this.placements.push(q); piece.hung = true; cover(line ? this.lines : this.toys, q.cells);
    if (!this.hand(me).length) { me.doneAt = now; this.saveMember(me); }
    this.changed();
    this.tick(now);
    return reply(this.view(me, now));
  }

  /** р7 (п.22): телефон участника не нашёл на ёлке места ни для одного своего украшения — он закончил, как будто всё повесил.
   *  Места не освобождаются, поэтому это навсегда. Ёлка готова, когда закончили все (readyAt): 110 повешено, у всех нет места или 30 минут.
   *  Рано (повешено меньше FULL_SHARE выданного) — не принимаем: это ошибка, а не полная ёлка */
  full(me, now) {
    if (this.t.phase === 'decorating' && !me.doneAt && this.hand(me).length && this.spent() >= Math.ceil(this.t.total * FULL_SHARE)) {
      me.doneAt = now; this.saveMember(me);
      this.changed();
      this.tick(now);
    }
    return reply(this.view(me, now));
  }

  /** верхушка на ёлке одна: новая снимает прежнюю (её кусок остаётся потраченным) */
  dropTop() {
    const old = this.placements.filter(x => x.top);
    if (!old.length) return;
    for (const o of old) this.sql.exec('DELETE FROM placements WHERE seq = ?', o.seq);
    this.placements = this.placements.filter(x => !x.top);
    this.toys = emptyMask(); this.lines = emptyMask();
    for (const x of this.placements) cover(isLine(x.kind) ? this.lines : this.toys, x.cells);
  }

  hand(m) { return [...this.pieces.values()].filter(p => p.no === m.no && !p.hung); }
  mine(m) { return [...this.pieces.values()].filter(p => p.no === m.no); }
  /** сколько кусков повешено (снятая верхушка тоже считается) */
  spent() { let n = 0; for (const p of this.pieces.values()) if (p.hung) n++; return n; }

  /** когда в последний раз был на связи. Сокет, который шлёт ping, проверяем по ping: телефон мог пропасть, не закрыв его */
  aliveAt(m, except) {
    let at = m.seen;
    for (const ws of m.devh ? this.sockets(m.devh) : []) {
      if (ws === except) continue;
      const ping = this.ctx.getWebSocketAutoResponseTimestamp(ws);
      if (!ping) return Infinity;
      at = Math.max(at, ping.getTime());
    }
    return at;
  }

  /** когда ёлка будет готова раньше срока: 0 — уже, Infinity — пока не известно */
  readyAt(except) {
    // закончил: всё повесил или места больше нет (full — doneAt при непустой руке)
    const waiting = this.members.filter(m => this.hand(m).length && !m.doneAt);
    if (!waiting.length) return 0;
    const done = this.members.filter(m => m.devh && m.doneAt && !waiting.includes(m)).map(m => m.doneAt);
    if (!done.length) return Infinity;
    const last = Math.max(...done);
    return Math.max(...waiting.map(m => Math.max(last, this.aliveAt(m, except)))) + AWAY_MS;
  }

  /** всё, чему пришёл срок */
  tick(now) {
    if (this.t?.phase === 'lobby' && now >= this.t.lobbyEnds) this.begin(now);
    if (this.t?.phase === 'decorating' && (now >= this.t.endsAt || now >= this.readyAt())) {
      Object.assign(this.t, { phase: 'finished', finishedAt: now });
      this.changed();
    }
    if (this.t?.phase === 'finished' && now >= this.t.finishedAt + KEEP_MS) this.purge();
  }

  /** следующий срок. Будильник, стоящий раньше нужного, не трогаем: проснётся и переставит сам */
  schedule(now, except) {
    if (!this.t) return;
    const { phase, lobbyEnds, endsAt, finishedAt } = this.t;
    const at = phase === 'lobby' ? lobbyEnds : phase === 'decorating' ? Math.max(now + 1, Math.min(endsAt, this.readyAt(except))) : finishedAt + KEEP_MS;
    if (this.alarmAt !== null && this.alarmAt <= at) return;
    this.alarmAt = at;
    this.ctx.storage.setAlarm(at);
  }

  /** ёлки больше нет */
  purge() {
    const { id } = this.t;
    for (const ws of this.ctx.getWebSockets()) try { ws.close(4010, 'gone'); } catch { /* уже закрыт */ }
    clearTimeout(this.timer); this.timer = null;
    const jobs = this.jobs;
    this.reset(); this.t = null;
    this.jobs = [...jobs, dropTree(this.env.DB, id), this.ctx.storage.deleteAlarm(), this.ctx.storage.deleteAll()];
  }

  /* ───────── память и рассылка ───────── */
  byDev(devh) { return devh ? this.members.find(m => m.devh === devh) : undefined; }
  touch(m, now) { m.seen = now; this.sql.exec('UPDATE members SET seen = ? WHERE no = ?', now, m.no); }
  saveMember(m) {
    this.sql.exec('INSERT OR REPLACE INTO members (no, devh, emblem, joined, seen, doneAt, client, paid) VALUES (?, ?, ?, ?, ?, ?, ?, ?)', m.no, m.devh, m.emblem, m.joined, m.seen, m.doneAt, m.client ? 1 : 0, m.paid ? 1 : 0);
  }

  /** записать ёлку и разослать */
  changed() {
    this.t.rev++;
    this.sql.exec('INSERT OR REPLACE INTO tree (one, body) VALUES (1, ?)', JSON.stringify(this.t));
    if (this.timer) return;
    const wait = PUSH_MS - (Date.now() - (this.sentAt ?? 0));
    // и первую рассылку — после ответа: в одном вызове изменений бывает несколько
    this.timer = setTimeout(() => this.push(), Math.max(0, wait));
  }

  push() {
    this.timer = null;
    if (!this.load()) return;
    const now = this.sentAt = Date.now();
    for (const ws of this.ctx.getWebSockets()) this.send(ws, this.byDev(ws.deserializeAttachment()?.devh), now);
  }
  send(ws, m, now) { if (m) try { ws.send(JSON.stringify({ state: this.view(m, now) })); } catch { /* закрывается */ } }

  sockets(devh) { return this.ctx.getWebSockets(devh).filter(ws => ws.readyState === 1); }
  hangUp(devh, code, why) { for (const ws of this.sockets(devh)) try { ws.close(code, why); } catch { /* уже закрыт */ } }

  connect(me, now) {
    this.hangUp(me.devh, 4001, 'replaced');      // один телефон — один сокет
    const { 0: client, 1: server } = new WebSocketPair();
    this.ctx.acceptWebSocket(server, [me.devh]);
    server.serializeAttachment({ devh: me.devh });
    this.send(server, me, now);
    return new Response(null, { status: 101, webSocket: client });
  }

  /** FriendsState глазами участника. Пока украшают, чужие вещи — сюрприз до финала (владелец 24.12, 04:50: так было и правильно):
   *  в placements только мои и верхушка, чужое — только занятые клетки (маски toys/lines), из них телефон рисует серые места.
   *  После финала — все по seq. (Выкладка из 2b0bffc, сборка 54, присылала всё всем — это отменено.) Сборки 50–54 разбирают оба вида */
  view(me, now) {
    const t = this.t, over = t.phase === 'finished';
    const face = m => ({ no: m.no, emblem: m.emblem, done: m.doneAt !== null });
    const s = {
      id: t.id, code: t.code, tree: t.tree, phase: t.phase, now, lobbyEnds: t.lobbyEnds, owner: me.no === t.owner,
      me: face(me), members: this.members.map(face),
      hand: t.phase === 'decorating' ? this.hand(me).map(({ uid, kind, art, top }) => ({ uid, kind, art, top })) : [],
      // верхушку видят все сразу: её может сменить любой
      placements: over ? this.placements : this.placements.filter(p => p.no === me.no || p.top),
      toys: maskText(this.toys), lines: maskText(this.lines), hung: this.spent(), total: t.total, rev: t.rev,
      // 23.12: свободный выбор и счётчик «осталось из выданного»
      free: true, quota: this.mine(me).length, left: this.hand(me).length,
      // раунд 6: сервер признал мою покупку в этой ёлке
      paid: !!me.paid
    };
    // р10: серое ровно как его проверяет hang — чужие вещи без верхушки, игрушки и линии отдельно (вычитание моих клеток из общей маски
    // теряло чужие клетки под моими). Сборки до 61 поле не читают
    if (!over) { const ot = emptyMask(), ol = emptyMask(); for (const x of this.placements) if (x.no !== me.no && !x.top) cover(isLine(x.kind) ? ol : ot, x.cells);
      s.otherToys = maskText(ot); s.otherLines = maskText(ol); }
    if (t.look) s.look = t.look;
    if (t.endsAt) s.endsAt = t.endsAt;
    if (t.finishedAt) s.finishedAt = t.finishedAt;
    return s;
  }
}

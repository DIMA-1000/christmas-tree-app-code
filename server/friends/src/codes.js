/* D1: коды комнат, пауза за неверные коды и список «установка → ёлки» для /api/forget */
import { CODE_HOLD_MS, DAY, KEEP_MS, MISS_PAUSE, MISS_WINDOW, MISSES, PLAY_MS, isCode, newCode } from './rules.js';

/** занять свободный код одной командой: новый или тот, чей срок вышел. Двум ёлкам один код не достанется */
export async function claim(db, code, tree, now) {
  const r = await db.prepare(`INSERT INTO codes (code, tree, until) VALUES (?1, ?2, ?3)
    ON CONFLICT (code) DO UPDATE SET tree = excluded.tree, until = excluded.until WHERE codes.until <= ?4 RETURNING code`)
    .bind(code, tree, now + CODE_HOLD_MS, now).first();
  return r?.code ?? null;
}
export async function takeCode(db, tree, now) {
  for (let i = 0; i < 40; i++) { const c = await claim(db, newCode(), tree, now); if (c) return c; }
  return null;
}

/** вход закрыт: код свободен, но пока его не взяла другая ёлка, по нему ещё вернутся свои */
export const closeCode = (db, code, tree) => db.prepare('UPDATE codes SET until = 0 WHERE code = ? AND tree = ?').bind(code, tree).run();
export const dropTree = (db, tree) => db.batch([
  db.prepare('DELETE FROM codes WHERE tree = ?').bind(tree),
  db.prepare('DELETE FROM seats WHERE tree = ?').bind(tree)
]);

/** чья это цифра: { wait } — пауза, { tree, open } — ёлка, {} — нет такой */
export async function findCode(db, code, devh, now) {
  const [t, c] = await db.batch([
    db.prepare('SELECT until FROM tries WHERE devh = ?').bind(devh),
    db.prepare('SELECT tree, until FROM codes WHERE code = ?').bind(isCode(code) ? code : '')
  ]);
  if (t.results[0]?.until > now) return { wait: true };
  const r = c.results[0];
  return r ? { tree: r.tree, open: r.until > now } : {};
}
export async function codeOpen(db, code, now) {
  return !!(isCode(code) && await db.prepare('SELECT 1 AS ok FROM codes WHERE code = ? AND until > ?').bind(code, now).first());
}

/** неверный код: на пятом за десять минут — минута паузы. Верный код счёт не сбрасывает, иначе перебор прикроют своей же ёлкой */
export const miss = (db, devh, now) => db.prepare(`INSERT INTO tries (devh, n, at, until) VALUES (?1, 1, ?2, 0)
  ON CONFLICT (devh) DO UPDATE SET at = ?2,
    n     = CASE WHEN at < ?3 THEN 1 WHEN n + 1 >= ?4 THEN 0 ELSE n + 1 END,
    until = CASE WHEN at >= ?3 AND n + 1 >= ?4 THEN ?5 ELSE until END`)
  .bind(devh, now, now - MISS_WINDOW, MISSES, now + MISS_PAUSE).run();

export const seat = (db, devh, tree, now) => db.prepare('INSERT OR IGNORE INTO seats (devh, tree, until) VALUES (?, ?, ?)')
  .bind(devh, tree, now + CODE_HOLD_MS + PLAY_MS + KEEP_MS + DAY).run();
export const seatsOf = async (db, devh) => (await db.prepare('SELECT tree FROM seats WHERE devh = ?').bind(devh).all()).results.map(r => r.tree);
export const wipeSeats = (db, devh, trees) => db.batch([
  db.prepare('DELETE FROM tries WHERE devh = ?').bind(devh),
  ...trees.map(t => db.prepare('DELETE FROM seats WHERE devh = ? AND tree = ?').bind(devh, t))
]);

/** заодно с новой ёлкой убираем просроченное */
export const sweep = (db, now) => db.batch([
  db.prepare('DELETE FROM tries WHERE at < ?').bind(now - DAY),
  db.prepare('DELETE FROM seats WHERE until < ?').bind(now)
]);

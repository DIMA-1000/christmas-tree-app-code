/* Правила ёлки с друзьями (FRIENDS.md) и проверка входных данных. Чистые функции */
import { CATALOG } from './catalog.js';

export const MOST = 30;                       // участников
export const PIECES = 110;  // украшений на ёлку, всегда делятся поровну на всех
export const GRID_W = 48, GRID_H = 80, CELLS = GRID_W * GRID_H;
export const MINUTE = 60_000, DAY = 86_400_000;
// 23.12 (владелец): ожидание 5 минут и «Начать сейчас». «+10 минут» остаётся только для сборок 45/46
export const LOBBY_MS = 5 * MINUTE, EXTEND_MS = 10 * MINUTE, EXTENDS = 3;
export const PLAY_MS = 30 * MINUTE;
export const AWAY_MS = 2 * MINUTE;            // сколько ждём ушедшего после того, как закончили остальные
export const KEEP_MS = 7 * DAY;               // сколько живёт готовая ёлка
export const PUSH_MS = 300;                   // рассылка не чаще
export const CODE_HOLD_MS = LOBBY_MS + EXTENDS * EXTEND_MS + 2 * MINUTE;   // дольше этого комната жить не может
export const MISSES = 5, MISS_PAUSE = MINUTE, MISS_WINDOW = 10 * MINUTE;
export const TOY_OVERLAP = 1 / 4, LINE_OVERLAP = 1 / 3;
// р10 (владелец 24.12 19:30): чужое место (серое у других) — ни одной клетки, любого вида. Приложение: FriendsCells.fits(…, hard:)
export const OTHER_OVERLAP = 0;
// р7 (п.22): «места больше нет» принимаем, когда повешено не меньше этой доли выданного (раньше — ошибка телефона, а не полная ёлка)
// р10: серое чужое место занято для всего (ни одной клетки) — места на ёлке меньше, тесная ёлка упирается раньше половины; 0,2 — защита только
// от ошибки телефона на пустой ёлке (конец всё равно лишь когда «места нет» у всех). Приложение: FriendsFit.fullShare
export const FULL_SHARE = 0.2;
export const MAX_PATH = 200, MAX_CELLS = 600, MAX_BODY = 32_768;

export const reply = (body, status = 200) => new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' } });
export const fail = (error, status) => reply({ error }, status);

export const isTree = t => typeof t === 'string' && Object.hasOwn(CATALOG.trees, t);

/* ───────── покупка (раунд 6, владелец 23.12) ─────────
   «С друзьями»: зелёная ёлка (modern) — всем, остальные ёлки — только с покупкой; ёлка после создания не меняется.
   Ретро (набор retro: пометка «@retro» или ёлка с набором retro без пометки) и сердечки (lx_…) вешает только купивший.
   Новые сборки шлют заголовок x-v: 2. Без него — сборки 45/46/48: для них всё как было (LEGACY_OK). Когда старые сборки
   уйдут, поставить false — тогда запросы без x-v считаются новыми */
export const FREE_TREE = 'modern';
export const LEGACY_OK = true;
export const isFreeTree = t => t === FREE_TREE;
/** украшение закрыто без покупки (как FriendsPalette.open в приложении) */
export function isRetro(kind, art, tree) {
  if (kind === 'heart' || typeof art !== 'string' || art.startsWith('lx_')) return true;
  const at = art.indexOf('@');
  return (at < 0 ? CATALOG.trees[tree] : art.slice(at + 1)) === 'retro';
}
/** 5 цифр без четвёрки, первая не ноль */
export const isCode = c => typeof c === 'string' && /^[1-35-9][0-35-9]{4}$/.test(c);

/** случайное целое [0, n) без перекоса */
export function below(n) {
  const b = new Uint32Array(1), top = Math.floor(2 ** 32 / n) * n;
  do crypto.getRandomValues(b); while (b[0] >= top);
  return b[0] % n;
}
export function shuffled(list) {
  const a = list.slice();
  for (let i = a.length - 1; i > 0; i--) { const j = below(i + 1); [a[i], a[j]] = [a[j], a[i]]; }
  return a;
}
const FIRST = '12356789', REST = '012356789';
export function newCode() { let c = FIRST[below(8)]; while (c.length < 5) c += REST[below(9)]; return c; }

/** значок новому участнику: сначала свободные одиночные, кончились — половинки пар */
export function pickEmblem(used) {
  const one = CATALOG.heart.filter(e => !used.has(e));
  if (one.length) return one[below(one.length)];
  return CATALOG.halves.find(e => !used.has(e)) ?? CATALOG.heart[0];
}

/** сколько чего на ёлку из total предметов */
export function mix(total) {
  const c = { top: 1, garland: Math.round(total * 0.13), tinsel: Math.round(total * 0.08), heart: Math.round(total * 0.10) };
  c.toy = total - c.top - c.garland - c.tinsel - c.heart;
  return c;
}

/** выдача: n наборов поровну. Гирлянды и мишура разложены ровно, у одного человека и на всей ёлке повторов как можно меньше.
 *  plain[k] — человек k без покупки (новая сборка): ретро-кусков ему не даём, они заменены обычными того же вида
 *  (сердечко — игрушкой; на ёлке с набором retro — обычные с пометкой «@modern») */
export function deal(tree, n, plain = []) {
  const total = PIECES, count = mix(total), set = CATALOG.sets[CATALOG.trees[tree]];
  const quota = shuffled(Array.from({ length: n }, (_, i) => Math.floor(total / n) + (i < total % n ? 1 : 0)));
  const hands = quota.map(() => []), used = new Map();
  const has = (h, kinds) => h.reduce((s, p) => s + (kinds.includes(p.top ? 'top' : p.kind) ? 1 : 0), 0);
  const least = (list, score) => {
    let best = Infinity, out = [];
    for (const x of list) { const s = score(x); if (s < best) { best = s; out = [x]; } else if (s === best) out.push(x); }
    return out[below(out.length)];
  };
  for (const kind of ['garland', 'tinsel', 'top', 'heart', 'toy']) {
    const arts = kind === 'heart' ? CATALOG.heart : set[kind];
    for (let i = 0; i < count[kind]; i++) {
      const who = least(quota.map((_, k) => k).filter(k => hands[k].length < quota[k]),
        k => has(hands[k], [kind]) * 1e6 + (kind === 'garland' || kind === 'tinsel' ? has(hands[k], ['garland', 'tinsel']) * 1e3 : 0) - (quota[k] - hands[k].length));
      const art = least(arts, a => hands[who].filter(p => p.art === a).length * 1e3 + (used.get(a) ?? 0));
      used.set(art, (used.get(art) ?? 0) + 1);
      hands[who].push({ kind: kind === 'top' ? 'toy' : kind, art, top: kind === 'top' });
    }
  }
  hands.forEach((h, k) => { if (plain[k]) hands[k] = h.map(p => ordinary(p, tree, used)); });
  let id = 0;
  const mark = crypto.randomUUID().slice(0, 8);
  return hands.map(h => shuffled(h).map(p => ({ uid: `${mark}-${++id}`, ...p })));
}

/** ретро-кусок → обычный того же вида (сердечко → игрушка), реже встречавшийся на ёлке */
function ordinary(p, tree, used) {
  if (!isRetro(p.kind, p.art, tree)) return p;
  const own = CATALOG.trees[tree] !== 'retro', set = CATALOG.sets[own ? CATALOG.trees[tree] : 'modern'];
  const kind = p.kind === 'heart' ? 'toy' : p.kind, list = shuffled(p.top ? set.top : set[kind]);
  let art = list[0];
  for (const a of list) if ((used.get(a + '~') ?? 0) < (used.get(art + '~') ?? 0)) art = a;
  used.set(art + '~', (used.get(art + '~') ?? 0) + 1);
  return { kind, art: own ? art : `${art}@modern`, top: p.top };
}

/* ───────── занятые места ───────── */
export const emptyMask = () => new Uint8Array(CELLS / 8);
export const overlap = (mask, cells) => cells.reduce((s, c) => s + ((mask[c >> 3] >> (c & 7)) & 1), 0) / cells.length;
export function cover(mask, cells) { for (const c of cells) mask[c >> 3] |= 1 << (c & 7); }
export function maskText(mask) { let s = ''; for (const b of mask) s += String.fromCharCode(b); return btoa(s); }

/* ───────── что повесили ───────── */
const real = v => typeof v === 'number' && Number.isFinite(v);
const pinch = (v, a, b) => Math.min(b, Math.max(a, v));
export const isLine = kind => kind === 'garland' || kind === 'tinsel';

/** размещение от приложения для куска piece → чистая запись или null. Пределы те же, что у DecorItem.clamped() */
export function readPlacement(p, piece) {
  if (!p || typeof p !== 'object' || p.uid !== piece.uid || p.kind !== piece.kind || p.art !== piece.art || (p.top ?? false) !== piece.top) return null;
  if (!Array.isArray(p.cells) || !p.cells.length || p.cells.length > MAX_CELLS || !p.cells.every(c => Number.isInteger(c) && c >= 0 && c < CELLS)) return null;
  const cells = [...new Set(p.cells)], base = { uid: piece.uid, kind: piece.kind, art: piece.art, top: piece.top };
  if (isLine(piece.kind)) {
    const a = p.path;
    // точность линии — 1/2000 ширины сцены; запас в две сцены на случай хвоста за краем
    if (!Array.isArray(a) || a.length < 4 || a.length > MAX_PATH || a.length % 2 || !a.every(v => Number.isInteger(v) && Math.abs(v) <= 8000)) return null;
    return { ...base, path: a, cells };
  }
  if (![p.x, p.y, p.width].every(real) || !(p.angle === undefined || p.angle === null || real(p.angle)) || Math.abs(p.angle ?? 0) > 100) return null;
  return { ...base, x: pinch(p.x, 0.02, 0.98), y: pinch(p.y, 0.02, 0.98), width: pinch(p.width, 0.05, 0.6), angle: p.angle ?? 0, cells };
}

/* ───────── свободный выбор (23.12, сборки после 46) ─────────
   Человек выбирает любое украшение сам; сервер списывает один кусок из выданного ему (счётчик «9/10»).
   Сборки 45/46 вешают кусок из руки по его uid — так и работает дальше */
// украшение чужого набора приходит с пометкой набора: «toy_12@retro» (ретро-игрушки на любой ёлке)
const SET = '(@[a-z]{2,12})?';
const ART = Object.fromEntries(Object.entries({ toy: 'toy_', garland: 'gar_', tinsel: 'tin_', heart: 'lx_', pair: '[a-z]{2,4}_' }).map(([k, p]) => [k, new RegExp(`^${p}[a-z0-9_]{1,24}${k === 'heart' ? '' : SET}$`)]));
export const isFreeUid = u => typeof u === 'string' && /^[A-Za-z0-9-]{6,40}$/.test(u);
/** верхушки ёлки tree: только из её набора (у верхушки своё место на макушке) */
export const tops = tree => CATALOG.sets[CATALOG.trees[tree]]?.top ?? [];
/** свободное украшение → «кусок», который проверит readPlacement, или null */
export function freePiece(p, tree) {
  if (!p || typeof p !== 'object' || !isFreeUid(p.uid) || !Object.hasOwn(ART, p.kind) || typeof p.art !== 'string' || !ART[p.kind].test(p.art)) return null;
  const top = p.top === true;
  if (top) {
    // верхушка — из набора ёлки или из помеченного набора
    const [art, set] = p.art.split('@');
    const list = set ? CATALOG.sets[set]?.top ?? [] : tops(tree);
    if (p.kind !== 'toy' || !list.includes(art)) return null;
  }
  return { uid: p.uid, kind: p.kind, art: p.art, top };
}
/** какой кусок руки списать: такой же, потом того же вида, потом любой не верхушку, потом любой */
export function spend(hand, q) {
  return hand.find(h => h.kind === q.kind && h.art === q.art && h.top === q.top)
    ?? hand.find(h => h.kind === q.kind && h.top === q.top)
    ?? hand.find(h => !h.top) ?? hand[0] ?? null;
}
/** вид создателя для итогового ролика: номер фона и снег */
export function readLook(b) {
  if (!b || !Number.isInteger(b.back) || b.back < 0 || b.back > 999 || typeof b.snow !== 'string' || !/^[a-z]{1,16}$/.test(b.snow)) return null;
  return { back: b.back, snow: b.snow };
}

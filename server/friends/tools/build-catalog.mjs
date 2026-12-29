/* Res/catalog.json → src/catalog.js: только то, что нужно серверу. Запуск: node tools/build-catalog.mjs */
import { readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const SOURCE = new URL('../../../Res/catalog.json', import.meta.url);
const TARGET = new URL('../src/catalog.js', import.meta.url);

/** верхушка — как Catalog.Entry.isTop в приложении: у записи есть sit */
const isTop = e => e.sit !== undefined && e.sit !== null;
const ids = list => list.map(e => e.id);

export function makeCatalog(c) {
  // только ёлки «С друзьями» — как Catalog.together в приложении: ёлка-фото (shape.photo, Pink Snow) только для себя
  const together = t => !(t.shape && t.shape.photo);
  const trees = Object.fromEntries(c.trees.filter(together).map(t => [t.id, t.set]));
  const sets = {};
  for (const name of new Set(Object.values(trees))) {
    const s = c.sets[name];
    sets[name] = { top: ids(s.toys.filter(isTop)), toy: ids(s.toys.filter(e => !isTop(e))), garland: ids(s.garlands), tinsel: ids(s.tinsel) };
    for (const [k, v] of Object.entries(sets[name])) if (!v.length) throw new Error(`пустой список ${name}.${k}`);
  }
  const heart = ids(c.common.filter(e => !e.parts && e.id.startsWith('lx_s')));
  // одиночных меньше тридцати: дальше значками идут половинки пар, сначала по одной от каждой пары
  const pairs = c.common.filter(e => e.parts).map(e => e.parts);
  const halves = [0, 1].flatMap(i => pairs.map(p => p[i]).filter(Boolean));
  if (heart.length + halves.length < 30) throw new Error('значков меньше тридцати');
  return '/* Собрано из Res/catalog.json: node tools/build-catalog.mjs. Руками не править */\n'
    + `export const CATALOG = ${JSON.stringify({ trees, sets, heart, halves }, null, 1)};\n`;
}
export const fresh = () => makeCatalog(JSON.parse(readFileSync(SOURCE, 'utf8')));

if (process.argv[1] === fileURLToPath(import.meta.url)) { writeFileSync(TARGET, fresh()); console.log('src/catalog.js готов'); }

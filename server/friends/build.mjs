/* Собирает dist/worker.js (один файл, без внешних пакетов) и dist/metadata.json для загрузки через API.
   node build.mjs            — первая выкладка (с миграцией Durable Object)
   node build.mjs --update   — следующие (без миграции)
   D1_ID=<id базы> node build.mjs — вписать id базы D1 */
import { readFileSync, writeFileSync, mkdirSync, existsSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { fresh } from './tools/build-catalog.mjs';

const here = p => new URL(p, import.meta.url);
const ORDER = ['catalog', 'rules', 'apple', 'assets', 'codes', 'page', 'tree', 'worker'];

// каталог из приложения должен совпадать с src/catalog.js
if (readFileSync(here('src/catalog.js'), 'utf8') !== fresh()) { writeFileSync(here('src/catalog.js'), fresh()); console.log('src/catalog.js обновлён из Res/catalog.json'); }

const assets = {};
for (const name of ['og.jpg', 'icon.webp']) if (existsSync(here(`assets/${name}`))) assets[name] = readFileSync(here(`assets/${name}`)).toString('base64');

// Local/source defaults are intentionally non-live; configure them only for your own deployment.
const bundle = process.env.APP6_BUNDLE_ID || 'com.example.christmastree';
const product = process.env.STOREKIT_PRODUCT_ID || bundle + '.full';
const team = process.env.APP6_DEVELOPMENT_TEAM || 'TEAMIDPLACEHOLDER';
const appStore = process.env.APP_STORE_URL || 'https://example.invalid/app';
if (!/^[A-Za-z0-9.-]+$/.test(bundle) || !/^[A-Za-z0-9.-]+$/.test(product) ||
    !/^[A-Z0-9]+$/.test(team) || !/^https:\/\/[A-Za-z0-9.\-/:?&=%_]+$/.test(appStore))
  throw new Error('Invalid deployment identifiers or App Store URL');
const parts = ORDER.map(name => {
  let s = name === 'assets' ? `export const ASSETS = ${JSON.stringify(assets)};\n` : readFileSync(here(`src/${name}.js`), 'utf8');
  if (name === 'apple') {
    s = s.replace(/export const BUNDLE_ID = '[^']+';/, 'export const BUNDLE_ID = ' + JSON.stringify(bundle) + ';');
    s = s.replace(/export const FULL_ID = '[^']+';/, 'export const FULL_ID = ' + JSON.stringify(product) + ';');
  }
  if (name === 'page') {
    s = s.replace(/export const APP_STORE = '[^']+';/, 'export const APP_STORE = ' + JSON.stringify(appStore) + ';');
    s = s.replace('TEAMIDPLACEHOLDER.com.example.christmastree', team + '.' + bundle);
  }
  if (/\bimport\s*\(|\bas\s+\w+\s*[,}]/.test(s.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/.*$/gm, '').replace(/(['"`])(?:\\.|(?!\1).)*\1/g, '""')))
    throw new Error(`${name}.js: переименования при импорте сборщик не умеет`);
  s = s.replace(/^import\s*\{[^}]*\}\s*from\s*'\.\/[\w-]+\.js';\s*$/gm, '');
  if (/^import\b/m.test(s)) throw new Error(`${name}.js: внешний импорт`);
  if (name !== 'worker') s = s.replace(/^export\s+(?=(const|let|function|async function|class)\b)/gm, '');
  else s = s.replace(/^export\s*\{\s*Tree\s*\};\s*$/m, '');
  return `// ── ${name}.js ──\n${s.trim()}\n`;
});
const out = `// Собрано build.mjs ${new Date().toISOString()} из server/friends/src. Не править руками\n${parts.join('\n')}\nexport { Tree };\n`;

mkdirSync(here('dist'), { recursive: true });
writeFileSync(here('dist/worker.js'), out);
execFileSync(process.execPath, ['--check', here('dist/worker.js').pathname]);     // синтаксис и одинаковые имена

const metadata = {
  main_module: 'worker.js',
  compatibility_date: '2026-12-01',
  bindings: [
    { type: 'durable_object_namespace', name: 'TREE', class_name: 'Tree' },
    { type: 'd1', name: 'DB', id: process.env.D1_ID || 'D1_DATABASE_ID' },
    // Configure a distinct rate-limit namespace for this worker.
    { type: 'ratelimit', name: 'RL', namespace_id: process.env.FRIENDS_RL_NAMESPACE_ID || 'RATE_LIMIT_NAMESPACE_ID', simple: { limit: 120, period: 60 } }
  ],
  observability: { enabled: false },
  logpush: false
};
if (!process.argv.includes('--update')) metadata.migrations = { new_tag: 'v1', new_sqlite_classes: ['Tree'] };
writeFileSync(here('dist/metadata.json'), JSON.stringify(metadata, null, 2) + '\n');
console.log(`dist/worker.js ${(out.length / 1024).toFixed(0)} КБ, картинки: ${Object.keys(assets).join(', ') || 'нет'}; dist/metadata.json${metadata.migrations ? ' с миграцией v1' : ''}`);

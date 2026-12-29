/* Страницы для людей: / и /<код>, картинки и AASA */
import { ASSETS } from './assets.js';

export const APP_STORE = 'https://example.invalid/app';
const APP_STORE_ID = APP_STORE.match(/\/id(\d+)(?:[/?#]|$)/)?.[1] ?? '';
export const AASA = {
  applinks: { details: [{ appIDs: ['TEAMIDPLACEHOLDER.com.example.christmastree'], components: [{ '/': '/$(digit)$(digit)$(digit)$(digit)$(digit)', comment: 'код ёлки — пять цифр' }] }] }
};

const TYPES = { 'og.jpg': 'image/jpeg', 'icon.webp': 'image/webp' };
const bytes = {};
export function picture(name) {
  const b64 = ASSETS[name];
  if (!b64) return new Response('', { status: 404 });
  bytes[name] ??= Uint8Array.from(atob(b64), c => c.charCodeAt(0));
  return new Response(bytes[name], { headers: { 'content-type': TYPES[name], 'cache-control': 'public, max-age=86400' } });
}

/* тексты: name — короткое имя приложения, tag — три строки, invite/step — приглашение, late — код не действует: ёлки нет, её уже начали украшать или она закончилась — «вход на эту ёлку уже закрыт» (23.12: было «уже украшают») */
export const TEXTS = {
  ja: { name: '108 ツリーを飾ろう', tag: ['友だちと同時に', '30分で', '最大30人'], invite: 'ツリーの飾り付けに招待されました', step: 'アプリをダウンロードしてコードを入力', open: 'ツリーを開く', get: 'App Storeで入手', late: 'このツリーにはもう参加できません', lateStep: 'アプリをダウンロードして、友だちと自分のツリーを作ろう' },
  ko: { name: '108 트리 꾸미기', tag: ['친구들과 동시에', '30분 동안', '최대 30명'], invite: '트리 꾸미기에 초대받았어요', step: '앱을 다운로드하고 코드를 입력하세요', open: '트리 열기', get: 'App Store에서 받기', late: '이 트리는 이미 참여가 마감됐어요', lateStep: '앱을 다운로드하고 친구들과 나만의 트리를 만들어 보세요' },
  en: { name: '108 Trim My Christmas Tree', tag: ['Together with friends', 'in 30 minutes', 'up to 30 people'], invite: 'You’re invited to decorate a tree', step: 'Download the app and enter the code', open: 'Open the tree', get: 'Get it on the App Store', late: 'This tree is closed to new guests', lateStep: 'Download the app and start your own tree with friends' },
  ru: { name: '108 Укрась ёлку', tag: ['Одновременно с друзьями', 'за 30 минут', 'до 30 человек'], invite: 'Тебя зовут украсить ёлку', step: 'Скачай приложение и введи код', open: 'Открыть ёлку', get: 'Скачать в App Store', late: 'Вход на эту ёлку уже закрыт', lateStep: 'Скачай приложение и создай свою ёлку с друзьями' },
  'zh-Hans': { name: '108 装扮圣诞树', tag: ['和朋友同时装扮', '30分钟内', '最多30人'], invite: '朋友邀请你一起装扮圣诞树', step: '下载应用并输入代码', open: '打开圣诞树', get: '在 App Store 下载', late: '这棵树已停止加入', lateStep: '下载应用，和朋友一起装扮你自己的树' },
  'zh-Hant': { name: '108 裝飾聖誕樹', tag: ['和朋友同時裝飾', '30分鐘內', '最多30人'], invite: '朋友邀請你一起裝飾聖誕樹', step: '下載 App 並輸入代碼', open: '打開聖誕樹', get: '在 App Store 下載', late: '這棵樹已停止加入', lateStep: '下載 App，和朋友一起裝飾你自己的樹' },
  es: { name: '108 Decora tu árbol', tag: ['Con tus amigos a la vez', 'en 30 minutos', 'hasta 30 personas'], invite: 'Te invitan a decorar un árbol', step: 'Descarga la app e introduce el código', open: 'Abrir el árbol', get: 'Descargar en el App Store', late: 'Ya no se puede entrar a este árbol', lateStep: 'Descarga la app y crea tu propio árbol con tus amigos' },
  fr: { name: '108 Décore ton sapin', tag: ['Avec tes amis, en même temps', 'en 30 minutes', 'jusqu’à 30 personnes'], invite: 'On t’invite à décorer un sapin', step: 'Télécharge l’app et saisis le code', open: 'Ouvrir le sapin', get: 'Télécharger dans l’App Store', late: 'Ce sapin n’accepte plus de participants', lateStep: 'Télécharge l’app et crée ton propre sapin avec tes amis' },
  de: { name: '108 Schmück den Baum', tag: ['Gleichzeitig mit Freunden', 'in 30 Minuten', 'bis zu 30 Personen'], invite: 'Du bist eingeladen, einen Baum zu schmücken', step: 'Lade die App und gib den Code ein', open: 'Baum öffnen', get: 'Im App Store laden', late: 'Dieser Baum ist für neue Gäste geschlossen', lateStep: 'Lade die App und schmück deinen eigenen Baum mit Freunden' },
  pt: { name: '108 Enfeite a árvore', tag: ['Com amigos ao mesmo tempo', 'em 30 minutos', 'até 30 pessoas'], invite: 'Chamaram você para enfeitar uma árvore', step: 'Baixe o app e digite o código', open: 'Abrir a árvore', get: 'Baixar na App Store', late: 'A entrada nesta árvore já foi fechada', lateStep: 'Baixe o app e crie sua própria árvore com amigos' },
  it: { name: '108 Decora l’albero', tag: ['Insieme agli amici', 'in 30 minuti', 'fino a 30 persone'], invite: 'Ti invitano a decorare un albero', step: 'Scarica l’app e inserisci il codice', open: 'Apri l’albero', get: 'Scarica dall’App Store', late: 'L’ingresso a questo albero è già chiuso', lateStep: 'Scarica l’app e crea il tuo albero con gli amici' },
  th: { name: '108 แต่งต้นคริสต์มาส', tag: ['พร้อมกันกับเพื่อน', 'ภายใน 30 นาที', 'สูงสุด 30 คน'], invite: 'เพื่อนชวนคุณมาแต่งต้นคริสต์มาส', step: 'ดาวน์โหลดแอปแล้วใส่รหัส', open: 'เปิดต้นไม้', get: 'ดาวน์โหลดจาก App Store', late: 'ต้นนี้ปิดรับคนเข้าร่วมแล้ว', lateStep: 'ดาวน์โหลดแอปแล้วสร้างต้นของคุณเองกับเพื่อน' },
  vi: { name: '108 Trang trí cây thông', tag: ['Cùng bạn bè một lúc', 'trong 30 phút', 'tối đa 30 người'], invite: 'Bạn được mời trang trí cây thông', step: 'Tải ứng dụng và nhập mã', open: 'Mở cây thông', get: 'Tải trên App Store', late: 'Cây thông này đã đóng lượt tham gia', lateStep: 'Tải ứng dụng và tạo cây thông của riêng bạn cùng bạn bè' },
  id: { name: '108 Hias Pohon Natal', tag: ['Bersama teman sekaligus', 'dalam 30 menit', 'hingga 30 orang'], invite: 'Kamu diundang menghias pohon Natal', step: 'Unduh aplikasinya dan masukkan kodenya', open: 'Buka pohon', get: 'Unduh di App Store', late: 'Pohon ini sudah ditutup untuk peserta baru', lateStep: 'Unduh aplikasinya dan buat pohonmu sendiri bersama teman' }
};

/** язык по Accept-Language: первый из списка, который есть у нас; иначе английский */
export function language(header) {
  const asked = String(header ?? '').split(',').map((part, i) => {
    const [tag, ...params] = part.trim().split(';');
    const q = Number((params.find(p => p.trim().startsWith('q=')) ?? 'q=1').trim().slice(2));
    return { tag: tag.trim().toLowerCase(), q: Number.isFinite(q) ? q : 0, i };
  }).filter(a => a.tag && a.q > 0).sort((a, b) => b.q - a.q || a.i - b.i);
  for (const { tag } of asked) {
    if (tag.startsWith('zh')) return /hant|-tw|-hk|-mo/.test(tag) ? 'zh-Hant' : 'zh-Hans';
    const base = tag.split('-')[0];
    if (base === 'in') return 'id';
    if (TEXTS[base]) return base;
  }
  return 'en';
}

const STYLE = `
:root{color-scheme:dark}
*{box-sizing:border-box;margin:0}
html,body{min-height:100%}
body{min-height:100svh;display:flex;align-items:center;justify-content:center;padding:40px 22px calc(40px + env(safe-area-inset-bottom));
background:radial-gradient(120% 70% at 50% 108%,rgba(255,176,92,.20),transparent 62%),radial-gradient(90% 55% at 50% -12%,rgba(120,104,170,.28),transparent 70%),linear-gradient(#1b1924,#0d0c12);
color:#f4efe9;font:17px/1.45 -apple-system,BlinkMacSystemFont,"Hiragino Sans","Apple SD Gothic Neo","PingFang SC","Noto Sans",system-ui,sans-serif;text-align:center;-webkit-font-smoothing:antialiased}
main{width:100%;max-width:360px;display:flex;flex-direction:column;align-items:center;gap:20px}
.icon{width:88px;height:88px;border-radius:21px;box-shadow:0 10px 34px rgba(0,0,0,.45),0 0 0 .5px rgba(255,255,255,.14)}
.name{font-size:15px;letter-spacing:.02em;color:rgba(244,239,233,.66)}
.tag{font-size:21px;line-height:1.38;font-weight:600;letter-spacing:.01em}
.tag span{display:block}.tag span+span{font-weight:400;color:rgba(244,239,233,.78)}
.lead{font-size:16px;color:rgba(244,239,233,.82)}
.code{display:flex;gap:8px;user-select:all;-webkit-user-select:all}
.code b{width:52px;height:66px;display:flex;align-items:center;justify-content:center;font:600 38px/1 ui-rounded,-apple-system,system-ui,sans-serif;
border-radius:16px;background:rgba(255,255,255,.07);box-shadow:inset 0 0 0 .5px rgba(255,255,255,.22),0 8px 26px rgba(0,0,0,.30);backdrop-filter:blur(14px);-webkit-backdrop-filter:blur(14px)}
.late{font-size:20px;font-weight:600}
.keys{display:flex;flex-wrap:wrap;justify-content:center;gap:10px;margin-top:4px}
.key{display:inline-block;padding:11px 20px;border-radius:999px;font-size:16px;font-weight:600;text-decoration:none;color:#f4efe9;
background:rgba(255,255,255,.10);box-shadow:inset 0 0 0 .5px rgba(255,255,255,.28);backdrop-filter:blur(14px);-webkit-backdrop-filter:blur(14px)}
.key.main{color:#1a1720;background:linear-gradient(#fff6ec,#f2dcc4);box-shadow:0 6px 22px rgba(255,190,120,.22)}
@media (max-width:350px){.code b{width:46px;height:60px;font-size:33px}}`;

function page({ lang, title, description, origin, path, status = 200, body, robots, banner }) {
  const html = `<!doctype html>
<html lang="${lang}"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<title>${title}</title>
<meta name="description" content="${description}">
${robots ? '<meta name="robots" content="noindex">\n' : ''}${APP_STORE_ID ? `<meta name="apple-itunes-app" content="app-id=${APP_STORE_ID}${banner ? `, app-argument=${origin}${path}` : ''}">` : ''}
<meta name="theme-color" content="#14121a">
<meta property="og:type" content="website">
<meta property="og:title" content="${title}">
<meta property="og:description" content="${description}">
<meta property="og:url" content="${origin}${path}">
<meta property="og:image" content="${origin}/og.jpg">
<meta property="og:image:width" content="1200"><meta property="og:image:height" content="630">
<meta name="twitter:card" content="summary_large_image">
<link rel="apple-touch-icon" href="/icon.webp"><link rel="icon" href="/icon.webp">
<style>${STYLE}</style></head>
<body><main>
<img class="icon" src="/icon.webp" alt="" width="88" height="88">
${body}
</main></body></html>`;
  return new Response(html, { status, headers: {
    'content-type': 'text/html; charset=utf-8', 'cache-control': robots ? 'no-store' : 'public, max-age=600', vary: 'accept-language',
    'content-security-policy': "default-src 'none'; img-src 'self'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'",
    'x-content-type-options': 'nosniff', 'referrer-policy': 'no-referrer'
  } });
}

const tagLines = t => `<p class="tag">${t.tag.map(s => `<span>${s}</span>`).join('')}</p>`;
const storeKey = (t, main) => `<a class="key${main ? ' main' : ''}" href="${APP_STORE}">${t.get}</a>`;

export function homePage(origin, header, status = 200) {
  const lang = language(header), t = TEXTS[lang];
  return page({ lang, origin, path: '/', status, title: t.name, description: t.tag.join(' · '),
    body: `<p class="name">${t.name}</p>\n${tagLines(t)}\n<div class="keys">${storeKey(t, true)}</div>` });
}

/** code — уже проверенные пять цифр */
export function codePage(origin, header, code, open) {
  const lang = language(header), t = TEXTS[lang];
  if (!open) return page({ lang, origin, path: `/${code}`, robots: true, title: `${t.late} · ${t.name}`, description: t.lateStep,
    body: `<p class="name">${t.name}</p>\n<p class="late">${t.late}</p>\n<p class="lead">${t.lateStep}</p>\n${tagLines(t)}\n<div class="keys">${storeKey(t, true)}</div>` });
  return page({ lang, origin, path: `/${code}`, robots: true, banner: true, title: `${t.invite} · ${t.name}`, description: `${t.step}: ${code}`,
    body: `<p class="name">${t.name}</p>\n<p class="lead">${t.invite}</p>\n<div class="code" aria-label="${code}">${[...code].map(d => `<b>${d}</b>`).join('')}</div>\n<p class="lead">${t.step}</p>\n`
      + `<div class="keys"><a class="key main" href="christmas-tree://t/${code}">${t.open}</a>${storeKey(t, false)}</div>\n${tagLines(t)}` });
}

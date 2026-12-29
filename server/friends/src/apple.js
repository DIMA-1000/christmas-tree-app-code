/* Проверка покупки StoreKit 2 (раунд 6): подписанная транзакция (JWS, ES256) от приложения.
   Цепочка x5c [лист, промежуточный, корень] до Apple Root CA - G3 (сверяем SHA-256 корня), подписи сертификатов и JWS,
   сроки сертификатов на момент подписи, метки Apple в расширениях, bundleId/productId, окружение, отзыв.
   Транзакция нигде не хранится: наружу идёт только «да/нет» */

export const BUNDLE_ID = 'com.example.christmastree';
export const FULL_ID = 'com.example.christmastree.full';
// Apple Root CA - G3 (ECDSA P-384), SHA-256 отпечаток — по списку корней Apple (support.apple.com, «Apple Root CA - G3»)
export const APPLE_ROOT_G3 = '63343abfb89a6a03ebb57e9b3f5fa7be7c4f5c756f3017b3a8c488c3653e9179';
// доверенные корни; тесты добавляют свой
export const TRUST = { roots: [APPLE_ROOT_G3] };
export const MAX_JWS = 16_384;

const OID = {
  p256: '1.2.840.10045.3.1.7', p384: '1.3.132.0.34',
  es256: '1.2.840.10045.4.3.2', es384: '1.2.840.10045.4.3.3',
  basic: '2.5.29.19',
  leaf: '1.2.840.113635.100.6.11.1',        // Apple: подпись транзакций App Store
  wwdr: '1.2.840.113635.100.6.2.1'          // Apple: промежуточный WWDR
};

/* ───────── DER ───────── */
function tlv(b, at) {
  if (at + 2 > b.length) throw new Error('der');
  const tag = b[at];
  let len = b[at + 1], p = at + 2;
  if (len & 0x80) {
    const n = len & 0x7f;
    if (n < 1 || n > 3 || p + n > b.length) throw new Error('der');
    len = 0; for (let i = 0; i < n; i++) len = len * 256 + b[p++];
  }
  if (p + len > b.length) throw new Error('der');
  return { tag, at, body: p, end: p + len };
}
function kids(b, node) {
  const out = [];
  for (let p = node.body; p < node.end;) { const k = tlv(b, p); out.push(k); p = k.end; }
  return out;
}
function oid(b, node) {
  if (node.tag !== 0x06) throw new Error('der');
  const v = b.subarray(node.body, node.end), out = [];
  let x = 0;
  for (const byte of v) { x = x * 128 + (byte & 0x7f); if (!(byte & 0x80)) { out.push(x); x = 0; } }
  const first = out.shift();
  return [Math.min(2, Math.floor(first / 40)), first - 40 * Math.min(2, Math.floor(first / 40)), ...out].join('.');
}
function time(b, node) {
  const s = new TextDecoder().decode(b.subarray(node.body, node.end));
  const m = node.tag === 0x17 ? /^(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})Z$/.exec(s) : node.tag === 0x18 ? /^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})Z$/.exec(s) : null;
  if (!m) throw new Error('der');
  let y = +m[1]; if (node.tag === 0x17) y += y < 50 ? 2000 : 1900;
  return Date.UTC(y, +m[2] - 1, +m[3], +m[4], +m[5], +m[6]);
}
const raw = (b, n) => b.subarray(n.at, n.end);
const same = (a, b) => a.length === b.length && a.every((x, i) => x === b[i]);

/** сертификат X.509 → нужные поля */
export function readCert(der) {
  const top = tlv(der, 0);
  if (top.tag !== 0x30 || top.end !== der.length) throw new Error('der');
  const [tbs, alg, sig] = kids(der, top);
  if (tbs.tag !== 0x30 || sig.tag !== 0x03 || der[sig.body] !== 0) throw new Error('der');
  const f = kids(der, tbs);
  let i = f[0].tag === 0xa0 ? 1 : 0;
  const [, , issuer, validity, subject, spki] = f.slice(i, i + 6);
  const [from, to] = kids(der, validity);
  const spkiAlg = kids(der, kids(der, spki)[0]);
  const ext = {};
  const x = f.find(n => n.tag === 0xa3);
  if (x) for (const e of kids(der, kids(der, x)[0])) {
    const p = kids(der, e);
    ext[oid(der, p[0])] = { critical: p.length === 3 && der[p[1].body] !== 0, value: der.subarray(p.at(-1).body, p.at(-1).end) };
  }
  let ca = false;
  if (ext[OID.basic]) { const v = ext[OID.basic].value, s = tlv(v, 0), k = kids(v, s); ca = k.length > 0 && k[0].tag === 0x01 && v[k[0].body] !== 0; }
  return {
    tbs: raw(der, tbs), sigAlg: oid(der, kids(der, alg)[0]), sig: der.subarray(sig.body + 1, sig.end),
    issuer: raw(der, issuer), subject: raw(der, subject), notBefore: time(der, from), notAfter: time(der, to),
    spki: raw(der, spki), curve: spkiAlg[1] ? oid(der, spkiAlg[1]) : '', ext, ca
  };
}

/** подпись ECDSA из DER (SEQUENCE{r,s}) в r||s для WebCrypto */
export function derSig(der, size) {
  const s = tlv(der, 0);
  if (s.tag !== 0x30 || s.end !== der.length) throw new Error('der');
  const out = new Uint8Array(size * 2);
  kids(der, s).forEach((n, k) => {
    if (n.tag !== 0x02 || k > 1) throw new Error('der');
    let v = der.subarray(n.body, n.end);
    while (v.length > size && v[0] === 0) v = v.subarray(1);
    if (v.length > size) throw new Error('der');
    out.set(v, k * size + size - v.length);
  });
  return out;
}

const CURVE = { [OID.p256]: ['P-256', 32], [OID.p384]: ['P-384', 48] };
const HASH = { [OID.es256]: 'SHA-256', [OID.es384]: 'SHA-384' };
const key = c => { const k = CURVE[c.curve]; if (!k) throw new Error('curve'); return crypto.subtle.importKey('spki', c.spki, { name: 'ECDSA', namedCurve: k[0] }, false, ['verify']); };

/** child подписан ключом parent */
async function signedBy(child, parent) {
  const hash = HASH[child.sigAlg], size = CURVE[parent.curve]?.[1];
  if (!hash || !size || !same(child.issuer, parent.subject)) return false;
  return crypto.subtle.verify({ name: 'ECDSA', hash }, await key(parent), derSig(child.sig, size), child.tbs);
}

const b64 = s => Uint8Array.from(atob(s), c => c.charCodeAt(0));
const b64url = s => { if (!/^[A-Za-z0-9_-]*$/.test(s)) throw new Error('b64'); const t = s.replace(/-/g, '+').replace(/_/g, '/'); return b64(t + '='.repeat((4 - t.length % 4) % 4)); };
const hex = async b => [...new Uint8Array(await crypto.subtle.digest('SHA-256', b))].map(x => x.toString(16).padStart(2, '0')).join('');

/** JWS транзакции → её данные или null. now — для проверки, что подпись не из будущего */
export async function readSigned(jws, now = Date.now()) {
  if (typeof jws !== 'string' || jws.length > MAX_JWS) return null;
  const parts = jws.split('.');
  if (parts.length !== 3) return null;
  const head = JSON.parse(new TextDecoder().decode(b64url(parts[0])));
  if (head?.alg !== 'ES256' || !Array.isArray(head.x5c) || head.x5c.length !== 3 || !head.x5c.every(c => typeof c === 'string')) return null;
  const ders = head.x5c.map(b64), [leaf, mid, root] = ders.map(readCert);
  if (!TRUST.roots.includes(await hex(ders[2]))) return null;
  // метки Apple: лист — подпись транзакций, промежуточный — WWDR и CA
  if (!leaf.ext[OID.leaf] || !mid.ext[OID.wwdr] || !mid.ca || !root.ca || leaf.curve !== OID.p256) return null;
  if (!(await signedBy(leaf, mid)) || !(await signedBy(mid, root)) || !(await signedBy(root, root))) return null;
  const sig = b64url(parts[2]);
  if (sig.length !== 64) return null;
  if (!(await crypto.subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, await key(leaf), sig, new TextEncoder().encode(`${parts[0]}.${parts[1]}`)))) return null;
  const pay = JSON.parse(new TextDecoder().decode(b64url(parts[1])));
  if (!pay || typeof pay !== 'object') return null;
  // сроки сертификатов — на момент подписи (как библиотека Apple без онлайн-проверки); подпись не из будущего
  const at = pay.signedDate;
  if (typeof at !== 'number' || !Number.isFinite(at) || at > now + 5 * 60_000) return null;
  if (![leaf, mid, root].every(c => c.notBefore <= at && at <= c.notAfter)) return null;
  return pay;
}

/** действительная покупка всего приложения: подпись Apple, наше приложение, наш товар, не отозвана */
export async function paidProof(jws, now = Date.now()) {
  let t;
  try { t = await readSigned(jws, now); } catch { return false; }
  return !!t && t.bundleId === BUNDLE_ID && t.productId === FULL_ID && (t.environment === 'Production' || t.environment === 'Sandbox')
    && (t.revocationDate === undefined || t.revocationDate === null)
    && (t.expiresDate === undefined || t.expiresDate === null || t.expiresDate > now);
}

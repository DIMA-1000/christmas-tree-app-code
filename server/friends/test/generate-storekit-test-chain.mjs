// Synthetic X.509 chain for local tests ONLY. No fixture keys are read or written to disk.
import { generateKeyPairSync, sign } from 'node:crypto';

const bytes = (...v) => Buffer.from(v);
const seq = (...all) => der(0x30, ...all);
function der(tag, ...all) {
  const body = Buffer.concat(all);
  if (body.length < 128) return Buffer.concat([bytes(tag, body.length), body]);
  const len = [];
  for (let n = body.length; n; n >>>= 8) len.unshift(n & 255);
  return Buffer.concat([bytes(tag, 0x80 | len.length, ...len), body]);
}
function num(n) {
  const v = [];
  do { v.unshift(n & 255); n >>>= 8; } while (n);
  if (v[0] & 128) v.unshift(0);
  return der(2, bytes(...v));
}
function oid(value) {
  const [a, b, ...rest] = value.split('.').map(Number);
  const list = [a * 40 + b, ...rest];
  const body = [];
  for (let n of list) {
    const part = [n & 127];
    while ((n >>>= 7)) part.unshift((n & 127) | 128);
    body.push(...part);
  }
  return der(6, bytes(...body));
}
const text = (tag, value) => der(tag, Buffer.from(value));
const name = value => seq(der(0x31, seq(oid('2.5.4.3'), text(0x0c, value))));
const bit = signature => der(3, bytes(0), signature);
const nullDER = der(5);
function extension(id, content, critical = false) {
  return seq(oid(id), ...(critical ? [der(1, bytes(255))] : []), der(4, content));
}
const CA = extension('2.5.29.19', seq(der(1, bytes(255))), true);
const LEAF = extension('1.2.840.113635.100.6.11.1', nullDER);
const WWDR = extension('1.2.840.113635.100.6.2.1', nullDER);
const makeKey = namedCurve => generateKeyPairSync('ec', { namedCurve });
function certificate({ serial, issuer, subject, subjectKey, issuerKey, issuer384 = false, extensions }) {
  const algorithm = seq(oid(issuer384 ? '1.2.840.10045.4.3.3' : '1.2.840.10045.4.3.2'));
  const validity = seq(text(0x17, '200101000000Z'), text(0x17, '490101000000Z'));
  const spki = subjectKey.publicKey.export({ type: 'spki', format: 'der' });
  const tbs = seq(der(0xa0, num(2)), num(serial), algorithm, name(issuer), validity, name(subject), spki,
    der(0xa3, seq(...extensions)));
  const signature = sign(issuer384 ? 'sha384' : 'sha256', tbs, issuerKey.privateKey);
  return seq(tbs, algorithm, bit(signature)).toString('base64');
}
export function createStoreKitTestChain() {
  const rootKey = makeKey('secp384r1'), midKey = makeKey('prime256v1'), leafKey = makeKey('prime256v1');
  const rootName = 'Synthetic Local Test Root', midName = 'Synthetic Local Test Intermediate', leafName = 'Synthetic Local Test Leaf';
  const root = certificate({ serial: 1, issuer: rootName, subject: rootName, subjectKey: rootKey, issuerKey: rootKey, issuer384: true, extensions: [CA] });
  const mid = certificate({ serial: 2, issuer: rootName, subject: midName, subjectKey: midKey, issuerKey: rootKey, issuer384: true, extensions: [CA, WWDR] });
  const leaf = certificate({ serial: 3, issuer: midName, subject: leafName, subjectKey: leafKey, issuerKey: midKey, extensions: [LEAF] });
  const plain = certificate({ serial: 4, issuer: midName, subject: leafName, subjectKey: leafKey, issuerKey: midKey, extensions: [] });
  return { root, mid, leaf, plain, leafKey: leafKey.privateKey.export({ type: 'pkcs8', format: 'der' }).toString('base64') };
}

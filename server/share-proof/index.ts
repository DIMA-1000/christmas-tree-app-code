// Standalone share confirmation endpoint. Use a dedicated Supabase project and server-side secrets only.
// Confirmation producers for Kakao/LINE must populate the dedicated event tables; no other app is bundled.
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const MAX_BODY = 4096;
const MAX_IDS = 10;
const TABLES: Record<string, string> = { kakaotalk: "kakao_share_events", line: "line_share_events" };
// KakaoTalk: «Чат с собой» (chat_type = MemoChat) не засчитывается — открытка должна уйти другу.
// Пустой chat_type (Kakao не прислал тип) засчитывается, как раньше
const EXTRA: Record<string, string> = { kakaotalk: "&or=(chat_type.is.null,chat_type.neq.MemoChat)" };

const reply = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
  });

function ids(v: unknown): string[] {
  if (!Array.isArray(v)) return [];
  return [...new Set(v.filter((x): x is string => typeof x === "string" && UUID.test(x)))].slice(0, MAX_IDS);
}

async function confirmed(place: string, table: string, list: string[]): Promise<string[]> {
  if (!list.length) return [];
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const q = `share_id=in.(${list.join(",")})&confirmed=is.true${EXTRA[place] ?? ""}&select=share_id`;
  const r = await fetch(`${Deno.env.get("SUPABASE_URL")}/rest/v1/${table}?${q}`, {
    headers: { apikey: key, Authorization: `Bearer ${key}` },
    signal: AbortSignal.timeout(4000),
  });
  if (!r.ok) {
    console.error("share-proof read failed", table, r.status);
    await r.body?.cancel();
    throw new Error("storage");
  }
  const rows: { share_id: string }[] = await r.json();
  const done = [...new Set(rows.map((x) => x.share_id))];
  if (done.length) await forget(table, done);
  return done;
}

// Приложение сохраняет подтверждение у себя на телефоне, поэтому запись на сервере сразу после ответа удаляем
// (решение владельца 23.12: не хранить). Удаляются только присланные Ёлкой номера; чужие записи (Vlog) не трогаем.
// Ошибка удаления не мешает ответу — запись просто останется до следующего запроса.
async function forget(table: string, list: string[]): Promise<void> {
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  try {
    const r = await fetch(`${Deno.env.get("SUPABASE_URL")}/rest/v1/${table}?share_id=in.(${list.join(",")})`, {
      method: "DELETE",
      headers: { apikey: key, Authorization: `Bearer ${key}`, Prefer: "return=minimal" },
      signal: AbortSignal.timeout(4000),
    });
    if (!r.ok) console.error("share-proof delete failed", table, r.status);
    await r.body?.cancel();
  } catch {
    console.error("share-proof delete error", table);
  }
}

// Остатки (отправки, о которых приложение так и не спросило) удаляем через 7 дней — столько телефон ждёт подтверждения
// (ShareProof.keep = 7 дней), поэтому раньше удалять нельзя: человек, вернувшийся через несколько дней, потерял бы засчитанную отправку.
// ВЫКЛЮЧЕНО до разрешения владельца (проверка 23.12): в таблицах нет метки приложения, поэтому эта чистка стёрла бы и записи Vlog
// старше 7 дней (сервер квеста Vlog сверяет по ним отложенные отправки). Vlog без его команды не трогаем. Разрешит — поставить true.
const SWEEP_SHARED_TABLES = false;
const KEEP_DAYS = 7;
async function sweep(): Promise<void> {
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const old = new Date(Date.now() - KEEP_DAYS * 86_400_000).toISOString();
  for (const table of Object.values(TABLES)) {
    try {
      const r = await fetch(`${Deno.env.get("SUPABASE_URL")}/rest/v1/${table}?received_at=lt.${old}`, {
        method: "DELETE",
        headers: { apikey: key, Authorization: `Bearer ${key}`, Prefer: "return=minimal" },
        signal: AbortSignal.timeout(4000),
      });
      await r.body?.cancel();
    } catch {
      console.error("share-proof sweep error", table);
    }
  }
}

declare const EdgeRuntime: { waitUntil(p: Promise<unknown>): void };

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return reply(405, { error: "method_not_allowed" });
  if (!Deno.env.get("SUPABASE_URL") || !Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")) return reply(503, { error: "unconfigured" });
  if (Number(req.headers.get("content-length") ?? 0) > MAX_BODY) return reply(413, { error: "too_large" });
  let body: Record<string, unknown>;
  try {
    const raw = await req.text();
    if (raw.length > MAX_BODY) return reply(413, { error: "too_large" });
    const p = JSON.parse(raw);
    if (!p || typeof p !== "object" || Array.isArray(p)) return reply(400, { error: "bad_json" });
    body = p;
  } catch {
    return reply(400, { error: "bad_json" });
  }
  try {
    const out: Record<string, string[]> = {};
    for (const [place, table] of Object.entries(TABLES)) out[place] = await confirmed(place, table, ids(body[place]));
    if (SWEEP_SHARED_TABLES) EdgeRuntime.waitUntil(sweep());
    return reply(200, out);
  } catch {
    return reply(500, { error: "storage_error" });
  }
});

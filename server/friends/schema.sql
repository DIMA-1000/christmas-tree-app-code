-- D1 «christmas-tree-friends»: только коды, пауза за неверные коды и список «в каких ёлках эта установка» (нужен для /api/forget). Ёлки живут в Durable Object.
-- devh — SHA-256 номера установки; сам номер и IP нигде не хранятся.
CREATE TABLE IF NOT EXISTS codes (
  code  TEXT PRIMARY KEY,
  tree  TEXT NOT NULL,
  until INTEGER NOT NULL          -- занят до (мс); 0 — вход закрыт, код можно отдать другой ёлке
) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS codes_tree ON codes(tree);

CREATE TABLE IF NOT EXISTS tries (
  devh  TEXT PRIMARY KEY,
  n     INTEGER NOT NULL,         -- неверных кодов подряд
  at    INTEGER NOT NULL,         -- когда был последний
  until INTEGER NOT NULL          -- пауза до
) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS tries_at ON tries(at);

CREATE TABLE IF NOT EXISTS seats (
  devh  TEXT NOT NULL,
  tree  TEXT NOT NULL,
  until INTEGER NOT NULL,         -- после этого срока ёлки точно нет
  PRIMARY KEY (devh, tree)
) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS seats_tree ON seats(tree);
CREATE INDEX IF NOT EXISTS seats_until ON seats(until);

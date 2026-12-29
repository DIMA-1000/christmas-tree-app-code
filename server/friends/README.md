# Multiplayer worker (standalone copy)

Build locally: from this directory run `node build.mjs` (use `--update` only for later migrations). Node.js 22+ supports the local SQLite-based tests: `node --test test/*.test.mjs`. The test-only StoreKit certificate chain is generated in memory on each run; no signing keys are stored in the repository.

For your own Cloudflare deployment, configure a dedicated D1 database using `schema.sql`, a Durable Object binding named TREE, DB bound to D1, and optional RL rate-limit binding. The build reads D1_ID, FRIENDS_RL_NAMESPACE_ID, APP6_BUNDLE_ID, APP6_DEVELOPMENT_TEAM, STOREKIT_PRODUCT_ID and APP_STORE_URL. The default settings are placeholders, not live destinations. Do not deploy generated metadata until all relevant identifiers are replaced and you control the destination. Keep observability/logging disabled unless your privacy assessment permits it.

The worker provides create/join/peek/start/place/leave/close and purchase validation, an AASA response and share/card pages. Its Apple trust root is the public Apple Root CA G3 fingerprint; it is not a secret. Real purchases still require your own StoreKit configuration. Internal worker routing is unchanged. The server does not store the signed StoreKit transaction.

See client project settings and server/SETUP.md before making any deployment.

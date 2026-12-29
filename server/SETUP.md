# Configuration (no credentials in this repository)

This clean source export has no access to original production services. Defaults are disabled or non-live placeholders.

## iOS
Generate the Xcode project using XcodeGen. For simulator builds the Apple team may remain empty. Set APP6_BUNDLE_ID and APP6_DEVELOPMENT_TEAM in local build settings for signing and your own associated domain in FRIENDS_ASSOCIATED_DOMAIN. Set FRIENDS_BACKEND_HOST to your own multiplayer host. Set KAKAO_APP_KEY, KAKAO_CALLBACK_SCHEME, LINE_LIFF_ID, LINE_SHARE_API_BASE and SHARE_PROOF_URL, APP_STORE_URL, SUPPORT_EMAIL, TERMS_URL and PRIVACY_BASE_URL only for integrations you control. Missing values leave those network features disabled.

## Cloudflare
Create an independent D1 DB (schema.sql), TREE Durable Object, and dedicated rate-limit namespace. Build multiplayer files with D1_ID, FRIENDS_RL_NAMESPACE_ID, APP6_BUNDLE_ID, APP6_DEVELOPMENT_TEAM, STOREKIT_PRODUCT_ID and APP_STORE_URL configured; example values are not deployment-ready. The LINE worker requires its own LINE_LIFF_ID, LINE_CONFIRM_URL, FRIENDS_BACKEND_HOST, APP_STORE_URL, R2 IMG bucket and rate-limit LIMIT binding. Do not configure or point at the original account's resources.

## Supabase
Deploy the share-proof function only to your own separate project. Its runtime uses SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY. Keep the service role value in Supabase Secrets, never in the app, git or examples. Dedicated kakao_share_events and line_share_events tables must contain share_id, confirmed, received_at, and chat_type for Kakao; enable RLS and deny direct client access. Provider-specific confirmation/webhook producers are separate services and must be configured independently. Do not connect the example to another application's tables. Existing cleanup stays disabled; confirmed submitted share IDs are removed after their response.

No distribution certificates, provisioning profiles, production credentials, cloud upload scripts, store review notes or other app history are included. The StoreKit test certificate chain is generated in memory at test runtime.

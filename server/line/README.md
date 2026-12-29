# Standalone LINE sharing worker

Deploy only to an environment you control. Configure LINE_LIFF_ID, LINE_CONFIRM_URL, FRIENDS_BACKEND_HOST (bare host name), APP_STORE_URL and dedicated IMG (R2) and LIMIT (rate-limit) bindings. Replace resource placeholders in metadata.json. Set a 30-day lifecycle rule on your own image bucket. The worker returns 503 if necessary configuration is missing.

Use `/api/tree/line/*` for the app and `/line/tree` for the standalone LIFF page. Register your own LIFF endpoint for that page. LINE_CONFIRM_URL must identify a separately configured sender-confirmation endpoint that verifies ID tokens and records confirmed share IDs in your Supabase project; that provider-specific service is not included here. No production IDs, endpoints or shared storage are copied. Use your own provider credentials kept only in secure service settings; never commit them.

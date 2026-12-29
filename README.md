# Christmas Tree Decorating — iOS source

Standalone source snapshot of a Christmas tree decorating app. The original service configuration, credentials, personal contact details and repository history are intentionally excluded.

## Build locally

- macOS with Xcode and the iOS SDK (deployment target: iOS 17 or later).
- Install XcodeGen, run `xcodegen generate` from this repository, then open the generated `App6.xcodeproj`.
- Configure your own development team, bundle identifier and optional service integrations.
- The solo editor can be developed independently. Network-dependent features require your own configured services.

## Configuration

No production keys or personal account configuration is included. Example identifiers and blank values are intentional. For optional integrations, supply your own build settings:

- `KAKAO_APP_KEY`, `KAKAO_CALLBACK_SCHEME`
- `LINE_LIFF_ID`, `LINE_SHARE_API_BASE`
- `SHARE_PROOF_URL`
- `FRIENDS_BACKEND_HOST`

Configure your own server environment variables, databases, signing settings, associated domains and product identifiers before deployment. Keep real credentials out of source control. The server directories contain separate service components and local tests; use your own infrastructure.

## Checks

Run `bash tools/check.sh` and `bash tools/typecheck.sh` in a suitable Swift/Xcode environment. The source includes regression checks for lower branches, horizontal tree switching and the ornament size slider. The standalone export has not yet been compiled on a device or released.

Asset and third-party trademark rights must be reviewed before public redistribution. No new license is granted by this README.

# hints for iOS

A native SwiftUI app that helps you discover music by ear: listen first, collect clues, then find out who it is. The mascot is Hum.

The full specification is in [`docs/spec.md`](docs/spec.md).

## First-time setup

1. [Apple Developer portal](https://developer.apple.com/account/resources/identifiers/list): register the App ID `com.egenesio.hints` and tick **MusicKit** on the **App Services** tab.
2. [App Store Connect](https://appstoreconnect.apple.com/apps): create the app with that bundle ID.
3. Add the repository secrets `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_KEY_P8` (the same values as sudoku-ios).
4. Push a tag such as `testflight-1`, or use Actions → **TestFlight** → Run workflow once the workflow is on `main`.
5. Deploy the server in [`proxy/`](proxy/README.md) and save its address as the repository secret `HINTS_PROXY_URL`. Until then the app plays the 20 songs in `App/Resources/demo_cards.json`.

## Languages

English and Italian. The texts are in `App/Resources/Localizable.xcstrings`; `scripts/check_strings.py` checks that none is missing.

## Development

No Mac needed. The Xcode project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen) from `App/project.yml`.

| Workflow | When | What |
| --- | --- | --- |
| Core | pushes, PRs | `swift test` on Linux and macOS, and the proxy's tests |
| App | pushes, PRs | Simulator build and screenshots |
| TestFlight | by hand | signs and uploads to TestFlight |

```bash
swift test                 # the HintsCore package, on Linux
cd proxy && npm test       # the server, with Node 22.6 or newer
```

[Claude](https://claude.ai), Anthropic's AI assistant, is used to assist in the development of this project.

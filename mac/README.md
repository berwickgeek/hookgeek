# hookgeek · macOS menu-bar app

SwiftUI menu-bar-only client for the hookgeek service.

## Requirements

- Xcode 15+ (tested with Xcode 26.2)
- macOS 14+ at runtime
- [`xcodegen`](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`

## Build

```bash
cd mac
xcodegen generate
open Hookgeek.xcodeproj
# or build from CLI, unsigned:
xcodebuild -project Hookgeek.xcodeproj -scheme Hookgeek -configuration Debug \
  CODE_SIGNING_ALLOWED=NO build
```

The first time you launch, macOS will prompt to allow notifications. After that, banners
attribute to "hookgeek" and live in System Settings → Notifications under that name.

## Configuration

Preferences (menu bar → Preferences) holds:

- **Service URL** — default `http://localhost:3100`
- **API key** — the service's `ADMIN_API_TOKEN`, or a key minted with
  `npm run create-key` in `service/`. Stored in your Keychain.
- **Poll interval** — seconds between control-API polls

Click "Save & Connect" after entering both; the app calls `GET /listeners/me` to confirm
the key resolves to an account before it starts polling.

## Local dev round-trip

```bash
# 1. Start the service
cd ../service && docker compose up -d

# 2. Build + launch the app
cd ../mac
xcodegen generate
xcodebuild -project Hookgeek.xcodeproj -scheme Hookgeek -configuration Debug \
  CODE_SIGNING_ALLOWED=NO build
open ~/Library/Developer/Xcode/DerivedData/Hookgeek-*/Build/Products/Debug/Hookgeek.app
```

In the menu bar, click the dot, "Add", give the listener a name, then `curl` the displayed
URL — the wizard advances and shows the captured payload tree.

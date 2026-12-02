# Mac App Store Submission Guide

`UsageGauge.swift` is written to support macOS App Sandbox out of the box using a security-scoped bookmark.

## Architecture (App Sandbox Compliant)

```text
Claude Code ──(statusLine hook, outside sandbox)──► ~/.usagegauge/quota.json
UsageGauge.app ──(user-selected read-only bookmark)──► reads ~/.usagegauge/quota.json
```

Because App Sandbox blocks arbitrary home-directory reads, the onboarding window prompts the user once to select `~/.usagegauge/quota.json` via `NSOpenPanel` and persists a security-scoped bookmark.

## Included Files

- `UsageGauge.swift` — menu bar app, popover, onboarding, and security-scoped bookmark reader
- `Info.plist` — `LSUIElement` menu bar agent metadata (`com.volkanyalcin.usagegauge`)
- `UsageGauge.entitlements` — `app-sandbox`, `files.user-selected.read-only`, `files.bookmarks.app-scope`
- `usage_statusline.py` — bundled into `Contents/Resources/` for the user to install into `~/.usagegauge/`

## Steps to Submit

1. **Apple Developer Program & App ID**
   - Register your bundle identifier (update `CFBundleIdentifier` in `Info.plist` if using your own reverse-DNS domain).
   - Create an **Apple Distribution** certificate in Xcode → Settings → Accounts.
2. **Create an Xcode Project (recommended for App Store Connect)**
   - Create a new macOS App target in Xcode and add `UsageGauge.swift` (keep `app.run()` or adapt to `@main`).
   - Add an `AppIcon` asset catalog (required by App Store Connect).
   - Under **Signing & Capabilities**, enable **App Sandbox** and set **User Selected File** to **Read Only** (keep `com.apple.security.files.bookmarks.app-scope` in entitlements).
   - Add `usage_statusline.py` to **Copy Bundle Resources**.
3. **Archive & Upload**
   - Use **Product → Archive → Distribute App → App Store Connect**.
4. **App Review Notes**
   - Include a clear review note: *"This menu bar utility reads a single local JSON file explicitly chosen by the user via NSOpenPanel (security-scoped bookmark). It has no network access, collects no credentials, and displays usage metrics generated locally by the user's Claude Code statusLine hook."*

If you prefer distributing outside the App Store with zero sandbox friction, see [`DISTRIBUTION.md`](DISTRIBUTION.md).

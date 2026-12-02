# Developer ID Distribution (Outside the Mac App Store)

Distributing a notarized Developer ID build is the lowest-friction option for macOS users: no App Sandbox file-picker prompt is needed because the app can read `~/.usagegauge/quota.json` directly. The same `UsageGauge.swift` source supports both sandboxed and non-sandboxed modes.

## Prerequisites

- An Apple Developer Program membership ($99/year)
- A **Developer ID Application** certificate installed in your login keychain (Xcode → Settings → Accounts)

## 1. Build and Sign

```bash
bash build-devid.sh "Developer ID Application: Your Name (TEAMID)"
```

This compiles `UsageGauge.swift`, bundles `usage_statusline.py`, signs with hardened runtime + timestamp (without App Sandbox), and produces `UsageGauge.zip`.

## 2. Notarize and Staple

Store your notarization credentials once:

```bash
xcrun notarytool store-credentials "UG" \
  --apple-id "you@example.com" \
  --team-id "TEAMID" \
  --password "app-specific-password"
```

Submit, staple, and verify Gatekeeper acceptance:

```bash
xcrun notarytool submit UsageGauge.zip --keychain-profile "UG" --wait
xcrun stapler staple UsageGauge.app
spctl -a -vv UsageGauge.app
# Expected: accepted, source=Notarized Developer ID
```

## 3. Share

- **GitHub Releases:** zip the stapled `UsageGauge.app` and upload it to a release tag.
- **Homebrew Cask:** point a cask formula at the GitHub Release archive.
- **Launch at Login:** users can add `UsageGauge.app` in **System Settings → General → Login Items**.

For Mac App Store sandboxed submission instead, see [`SUBMISSION.md`](SUBMISSION.md).

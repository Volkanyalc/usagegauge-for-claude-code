# UsageGauge for Claude Code

**A lightweight native macOS menu bar battery indicator for your Claude Code subscription limits.**

UsageGauge displays your **5-hour** and **weekly (7-day)** Claude Code usage directly in the macOS menu bar as two compact battery gauges. The gauges fill up as you use your quota and shift from green to orange to red as you approach the limit.

> **Zero extra API calls. Zero network access. Zero Keychain reads.**
> UsageGauge never touches your credentials or sends network requests — it only reads the local file updated by Claude Code's built-in `statusLine` hook.

## How It Works

```text
Claude Code ──(statusLine hook)──► ~/.usagegauge/quota.json ──► UsageGauge.app (menu bar)
```

1. Claude Code's built-in `statusLine` hook feeds session metadata — including your current `rate_limits` (`five_hour` and `seven_day`) — to `usage_statusline.py` via `stdin`.
2. `usage_statusline.py` filters strictly to usage percentages and reset timestamps, writes them atomically to `~/.usagegauge/quota.json` with owner-only (`0600`) permissions, and prints a short status line (`Claude · 5h 24% · 7d 61%`).
3. `UsageGauge.app` (native Swift / AppKit, zero third-party dependencies) reads `~/.usagegauge/quota.json` locally and updates the menu bar batteries and popover details.

## How Fresh Is the Data?

- **While using Claude Code:** updates automatically after each response with zero extra token cost.
- **While idle:** shows the last known snapshot (since you are not consuming quota while idle).

UsageGauge deliberately avoids background API polling or reading OAuth tokens from macOS Keychain so it stays 100% local, private, and free of extra quota consumption.

## Features

- Dual compact menu bar gauges: **5h** (5-hour window) and **7d** (weekly window).
- Color-coded fill levels: **green** (< 50%), **orange** (50%–79%), **red** (≥ 80%).
- Click popover showing **% left**, **% used**, reset timestamp, subscription tier, last update time, plus quick buttons (`Usage Page`, `Setup…`, `Quit`).
- Works in both **App Sandbox** (via macOS security-scoped bookmark) and **non-sandboxed** builds.
- Pure native AppKit (`UsageGauge.swift`) + Python 3 standard library (`usage_statusline.py`) — zero external dependencies.

## Quick Start

### Requirements

- macOS 13 (Ventura) or newer
- Xcode Command Line Tools (`swiftc`)
- Python 3 (included with macOS Command Line Tools)
- [Claude Code](https://claude.com/claude-code)

### 1. Clone and Build

```bash
git clone https://github.com/Volkanyalc/usagegauge-for-claude-code.git
cd usagegauge-for-claude-code
bash build.sh
```

### 2. Install the `statusLine` Script

```bash
mkdir -p ~/.usagegauge
cp usage_statusline.py ~/.usagegauge/usage_statusline.py
chmod +x ~/.usagegauge/usage_statusline.py
```

Add `statusLine` to `~/.claude/settings.json`:

```json
{
  "statusLine": {
    "type": "command",
    "command": "python3 \"$HOME/.usagegauge/usage_statusline.py\""
  }
}
```

### 3. Launch UsageGauge

```bash
open UsageGauge.app
```

Start or send a message in Claude Code so `~/.usagegauge/quota.json` is generated. On first launch with the sandboxed build (`build.sh`), click **Choose quota.json…** in the setup window to grant read-only access once.

> **Tip:** To skip the one-time file-picker prompt for personal local builds, compile without App Sandbox entitlements or use Developer ID signing (see [`DISTRIBUTION.md`](DISTRIBUTION.md)).

## Privacy & Security

- **No network access:** the app makes zero HTTP/network calls (no network entitlements requested).
- **No credential access:** never reads macOS Keychain, cookies, environment secrets, or OAuth tokens.
- **Strict allow-list:** `usage_statusline.py` extracts only `used_percentage`, `resets_at`, and `subscription` — never stores prompts, paths, or session text — and writes `~/.usagegauge/quota.json` atomically with `0600` (owner-only) permissions.
- **Bounded & safe reads:** `UsageGauge.swift` only reads regular files up to 64 KB and never invokes shell commands.

## Project Files

| File | Purpose |
|---|---|
| `UsageGauge.swift` | Native AppKit menu bar app, popover UI, and onboarding window |
| `usage_statusline.py` | Claude Code `statusLine` hook that writes `~/.usagegauge/quota.json` |
| `build.sh` | Local/sandboxed `.app` build and signing script |
| `build-devid.sh` | Developer ID signing + notarization zip builder |
| `Info.plist` | macOS bundle metadata (`LSUIElement` menu bar agent) |
| `UsageGauge.entitlements` | App Sandbox + user-selected read-only bookmark entitlements |
| `DISTRIBUTION.md` | Developer ID signing, notarization, and direct distribution guide |
| `SUBMISSION.md` | Mac App Store sandboxed submission guide |

## Distribution

- **Direct download / GitHub Releases (recommended):** see [`DISTRIBUTION.md`](DISTRIBUTION.md).
- **Mac App Store (sandboxed):** see [`SUBMISSION.md`](SUBMISSION.md).

## Author

Built by **Volkan Yalçın** — founder & solo developer of [ClarityBriefs](https://claritybriefs.com).
Connect on [LinkedIn](https://www.linkedin.com/in/volkan-yalcin/).

## License

MIT — see [`LICENSE`](LICENSE).

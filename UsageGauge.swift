// UsageGauge — standalone native macOS menu bar app for Claude Code subscription limits.
// Displays 5-hour and weekly (7-day) usage as compact battery indicators.
// Zero extra API calls, zero network access, zero Keychain reads — reads only the local
// ~/.usagegauge/quota.json file updated by Claude Code's statusLine hook.
import AppKit
import Foundation
import UniformTypeIdentifiers

let USAGE_PAGE = "https://claude.ai/settings/usage"
let BOOKMARK_KEY = "quotaFileBookmark"
let STATUSLINE_CMD = "python3 \"$HOME/.usagegauge/usage_statusline.py\""
let DEFAULT_QUOTA_PATH = (NSHomeDirectory() as NSString)
    .appendingPathComponent(".usagegauge/quota.json")
let MAX_QUOTA_BYTES = 65_536
let MAX_VALID_EPOCH: Double = 4_102_444_800 // 2100-01-01 UTC

// MARK: - Data Model
struct Win: Decodable {
    let used_percentage: Double?
    let resets_at: Double?
}

struct Quota: Decodable {
    let captured_at: Double?
    let five_hour: Win?
    let seven_day: Win?
    let subscription: String?
}

// MARK: - Battery Drawing (filled = used; green -> orange -> red)
func clampedPct(_ w: Win?) -> Double? {
    guard let p = w?.used_percentage, p.isFinite else { return nil }
    return max(0, min(100, p))
}

func usedFrac(_ w: Win?) -> Double? {
    guard let p = clampedPct(w) else { return nil }
    return p / 100.0
}

func meterColor(_ f: Double) -> NSColor {
    if f >= 0.8 { return .systemRed }
    if f >= 0.5 { return .systemOrange }
    return .systemGreen
}

func drawBattery(_ rect: NSRect, frac: Double, color: NSColor) {
    let nubW = rect.height * 0.28
    let body = NSRect(x: rect.minX, y: rect.minY, width: rect.width - nubW, height: rect.height)
    let r = body.height * 0.3
    let outline = NSBezierPath(roundedRect: body.insetBy(dx: 0.75, dy: 0.75), xRadius: r, yRadius: r)
    outline.lineWidth = 1.2
    NSColor.tertiaryLabelColor.setStroke()
    outline.stroke()

    let nub = NSRect(x: body.maxX - 0.5, y: rect.midY - nubW * 0.7, width: nubW, height: nubW * 1.4)
    NSColor.tertiaryLabelColor.setFill()
    NSBezierPath(roundedRect: nub, xRadius: 1, yRadius: 1).fill()

    if frac >= 0 {
        let inner = body.insetBy(dx: 2.2, dy: 2.2)
        let fw = max(0, min(1, frac)) * inner.width
        if fw > 0.5 {
            color.setFill()
            NSBezierPath(
                roundedRect: NSRect(x: inner.minX, y: inner.minY, width: fw, height: inner.height),
                xRadius: r * 0.5,
                yRadius: r * 0.5
            ).fill()
        }
    }
}

func statusBarBattery(_ q: Quota?) -> NSImage {
    let img = NSImage(size: NSSize(width: 50, height: 22))
    img.lockFocus()
    func lbl(_ s: String, _ y: CGFloat) {
        NSAttributedString(string: s, attributes: [
            .font: NSFont.systemFont(ofSize: 7, weight: .semibold),
            .foregroundColor: NSColor.secondaryLabelColor
        ]).draw(at: NSPoint(x: 0, y: y))
    }
    func row(_ y: CGFloat, _ w: Win?, _ l: String) {
        lbl(l, y + 0.5)
        let rc = NSRect(x: 13, y: y, width: 34, height: 8.5)
        if let f = usedFrac(w) { drawBattery(rc, frac: f, color: meterColor(f)) }
        else { drawBattery(rc, frac: -1, color: .clear) }
    }
    row(11.5, q?.five_hour, "5h")
    row(1, q?.seven_day, "7d")
    img.unlockFocus()
    img.isTemplate = false
    return img
}

// MARK: - Popover Gauge Panel
final class PanelView: NSView {
    var quota: Quota?
    private static let resetFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "MMM d, HH:mm"
        return df
    }()
    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        return df
    }()

    override var intrinsicContentSize: NSSize { NSSize(width: 320, height: 184) }

    override func draw(_ dirtyRect: NSRect) {
        func text(_ s: String, _ x: CGFloat, _ y: CGFloat, _ sz: CGFloat, _ c: NSColor,
                  _ w: NSFont.Weight = .regular) {
            NSAttributedString(string: s, attributes: [
                .font: NSFont.systemFont(ofSize: sz, weight: w),
                .foregroundColor: c
            ]).draw(at: NSPoint(x: x, y: y))
        }

        text("🔋 UsageGauge", 16, bounds.height - 26, 13, .labelColor, .semibold)
        if let rawSub = quota?.subscription?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawSub.isEmpty {
            let badge = String(rawSub.prefix(12)).uppercased()
            text(badge, bounds.width - 76, bounds.height - 24, 10, .secondaryLabelColor, .medium)
        }

        func block(_ title: String, _ w: Win?, _ top: CGFloat) {
            text(title, 16, top, 11, .secondaryLabelColor, .medium)
            let bat = NSRect(x: 16, y: top - 26, width: 138, height: 18)
            if let pct = clampedPct(w) {
                let f = pct / 100.0
                drawBattery(bat, frac: f, color: meterColor(f))
                let used = Int(pct.rounded())
                text("\(100 - used)% left", 166, top - 4, 13, meterColor(f), .semibold)
                text("\(used)% used", 166, top - 20, 10, .secondaryLabelColor)
                if let r = w?.resets_at, r.isFinite, r > 0, r < MAX_VALID_EPOCH {
                    text("↻ " + Self.resetFormatter.string(from: Date(timeIntervalSince1970: r)),
                         166, top - 33, 9, .tertiaryLabelColor)
                }
            } else {
                drawBattery(bat, frac: -1, color: .clear)
                text("no data — click Setup…", 166, top - 12, 10, .tertiaryLabelColor)
            }
        }

        block("⏱  5-hour limit", quota?.five_hour, bounds.height - 54)
        block("📅  Weekly (7-day) limit", quota?.seven_day, bounds.height - 112)

        if let ts = quota?.captured_at, ts.isFinite, ts > 0, ts < MAX_VALID_EPOCH {
            text("Last updated: " + Self.timeFormatter.string(from: Date(timeIntervalSince1970: ts)),
                 16, 8, 9, .tertiaryLabelColor)
        } else {
            text("Updates automatically while using Claude Code", 16, 8, 9, .tertiaryLabelColor)
        }
    }
}

// MARK: - File Access (supports both App Sandbox bookmark and direct Developer ID read)
final class DataAccess {
    private var url: URL?
    private var lastModDate: Date?
    private var cachedQuota: Quota?

    deinit {
        url?.stopAccessingSecurityScopedResource()
    }

    func resolve() {
        guard let data = UserDefaults.standard.data(forKey: BOOKMARK_KEY) else { return }
        var stale = false
        if let u = try? URL(resolvingBookmarkData: data, options: [.withSecurityScope],
                            relativeTo: nil, bookmarkDataIsStale: &stale) {
            url?.stopAccessingSecurityScopedResource()
            url = u
            _ = u.startAccessingSecurityScopedResource()
        }
    }

    func grant(_ u: URL) -> Bool {
        guard let data = try? u.bookmarkData(
            options: [.withSecurityScope],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) else { return false }
        UserDefaults.standard.set(data, forKey: BOOKMARK_KEY)
        url?.stopAccessingSecurityScopedResource()
        url = u
        lastModDate = nil
        cachedQuota = nil
        _ = u.startAccessingSecurityScopedResource()
        return true
    }

    private func safeRead(url target: URL) -> Quota? {
        guard let vals = try? target.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]),
              vals.isRegularFile == true,
              let size = vals.fileSize, size > 0, size <= MAX_QUOTA_BYTES else {
            return nil
        }
        if let mod = vals.contentModificationDate, mod == lastModDate, let cached = cachedQuota {
            return cached
        }
        guard let d = try? Data(contentsOf: target),
              let q = try? JSONDecoder().decode(Quota.self, from: d) else {
            return nil
        }
        lastModDate = vals.contentModificationDate
        cachedQuota = q
        return q
    }

    func read() -> Quota? {
        // 1) Security-scoped bookmark (App Sandbox / Mac App Store builds)
        if let u = url, let q = safeRead(url: u) {
            return q
        }
        // 2) Direct path read (non-sandbox / Developer ID builds)
        let defaultURL = URL(fileURLWithPath: DEFAULT_QUOTA_PATH)
        if let q = safeRead(url: defaultURL) {
            return q
        }
        return nil
    }
}

// MARK: - App Delegate
class AppDelegate: NSObject, NSApplicationDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let popover = NSPopover()
    let panel = PanelView(frame: NSRect(x: 0, y: 40, width: 320, height: 184))
    let data = DataAccess()
    var onboarding: NSWindow?
    var copyButton: NSButton?

    func applicationDidFinishLaunching(_ n: Notification) {
        data.resolve()

        let container = NSView(frame: NSRect(x: 0, y: 0, width: 320, height: 224))
        container.addSubview(panel)

        let sep = NSBox(frame: NSRect(x: 12, y: 38, width: 296, height: 1))
        sep.boxType = .separator
        container.addSubview(sep)

        let usageBtn = makeFooterButton("Usage Page", x: 12, w: 98, action: #selector(openUsagePage))
        let setupBtn = makeFooterButton("Setup…", x: 118, w: 72, action: #selector(openSetup))
        let quitBtn = makeFooterButton("Quit", x: 246, w: 62, action: #selector(quitApp))
        container.addSubview(usageBtn)
        container.addSubview(setupBtn)
        container.addSubview(quitBtn)

        let vc = NSViewController()
        vc.view = container
        popover.contentViewController = vc
        popover.behavior = .transient

        item.button?.image = statusBarBattery(nil)
        item.button?.target = self
        item.button?.action = #selector(togglePopover)

        Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in self.tick() }
        if data.read() == nil { showOnboarding() }
        tick()
    }

    private func makeFooterButton(_ title: String, x: CGFloat, w: CGFloat, action: Selector) -> NSButton {
        let b = NSButton(title: title, target: self, action: action)
        b.frame = NSRect(x: x, y: 7, width: w, height: 24)
        b.bezelStyle = .rounded
        b.controlSize = .small
        b.font = NSFont.systemFont(ofSize: 11)
        return b
    }

    func tick() {
        let q = data.read()
        panel.quota = q
        panel.needsDisplay = true
        item.button?.image = statusBarBattery(q)
        if q != nil, let o = onboarding, o.isVisible { o.close() }
    }

    @objc func togglePopover() {
        if popover.isShown {
            popover.performClose(nil)
        } else if let b = item.button {
            tick()
            popover.show(relativeTo: b.bounds, of: b, preferredEdge: .minY)
        }
    }

    @objc func openUsagePage() {
        popover.performClose(nil)
        if let u = URL(string: USAGE_PAGE) { NSWorkspace.shared.open(u) }
    }

    @objc func openSetup() {
        popover.performClose(nil)
        showOnboarding()
    }

    @objc func quitApp() {
        NSApp.terminate(nil)
    }

    func showOnboarding() {
        if onboarding == nil {
            let w = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 520, height: 340),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            w.title = "UsageGauge — Setup"
            w.center()
            w.isReleasedWhenClosed = false

            let info = NSTextField(wrappingLabelWithString: """
            UsageGauge shows your Claude Code subscription usage (5-hour and weekly) in the menu bar.
            Zero extra API calls or tokens — it only reads local data already produced by Claude Code.

            Note: The gauge refreshes automatically whenever you use Claude Code. While idle, it displays the last known value (since your usage is not changing).

            1) Copy usage_statusline.py to ~/.usagegauge/ and add statusLine to ~/.claude/settings.json:
               \(STATUSLINE_CMD)

            2) Open a Claude Code session and send a message so ~/.usagegauge/quota.json is created.

            3) (Sandboxed builds) Grant read access to:
               ~/.usagegauge/quota.json
            """)
            info.frame = NSRect(x: 20, y: 66, width: 480, height: 254)

            let copyBtn = NSButton(title: "Copy statusLine Command", target: self, action: #selector(copyCmd))
            copyBtn.frame = NSRect(x: 20, y: 20, width: 230, height: 28)
            self.copyButton = copyBtn

            let grantBtn = NSButton(title: "Choose quota.json…", target: self, action: #selector(grantAccess))
            grantBtn.frame = NSRect(x: 270, y: 20, width: 230, height: 28)
            grantBtn.keyEquivalent = "\r"

            w.contentView?.addSubview(info)
            w.contentView?.addSubview(copyBtn)
            w.contentView?.addSubview(grantBtn)
            onboarding = w
        }
        onboarding?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func copyCmd() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(STATUSLINE_CMD, forType: .string)
        copyButton?.title = "Copied!"
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            self.copyButton?.title = "Copy statusLine Command"
        }
    }

    @objc func grantAccess() {
        let p = NSOpenPanel()
        p.canChooseFiles = true
        p.canChooseDirectories = false
        p.allowedContentTypes = [.json]
        p.allowsMultipleSelection = false
        p.showsHiddenFiles = true
        p.directoryURL = URL(fileURLWithPath: (NSHomeDirectory() as NSString)
            .appendingPathComponent(".usagegauge"))
        p.message = "Select quota.json for UsageGauge"
        if p.runModal() == .OK, let u = p.url, data.grant(u) {
            onboarding?.close()
            tick()
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()

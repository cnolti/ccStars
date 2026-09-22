// ccStars - Menueleisten-Favoriten fuer Claude-Code-Sessions in iTerm.
// Duenne UI: alle Daten kommen aus der CLI `ccstars` (state/open/add/remove).
import Cocoa

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let menu = NSMenu()
    private let cli: String
    private var bookmarksFile = ""

    override init() {
        // CLI liegt neben dem .app-Bundle (Projektordner); Fallback: fester Pfad.
        let env = ProcessInfo.processInfo.environment["CCSTARS_HOME"]
        let beside = (Bundle.main.bundlePath as NSString).deletingLastPathComponent + "/ccstars"
        let home = NSHomeDirectory() + "/Documents/Projekte/ccStars/ccstars"
        cli = [env.map { $0 + "/ccstars" }, beside, home].compactMap { $0 }
            .first { FileManager.default.isExecutableFile(atPath: $0) } ?? home
        super.init()
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        NSApp.setActivationPolicy(.accessory)
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let btn = statusItem.button {
            if let img = NSImage(systemSymbolName: "star.fill", accessibilityDescription: "ccStars") {
                img.isTemplate = true
                btn.image = img
            } else {
                btn.title = "★"
            }
            btn.toolTip = "ccStars - Claude-Session-Favoriten"
        }
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
    }

    // Menue bei jedem Oeffnen frisch aus der CLI aufbauen (~0,2 s).
    func menuWillOpen(_ menu: NSMenu) {
        menu.removeAllItems()
        guard let state = runJSON(["state"]) else {
            let e = NSMenuItem(title: "ccstars-CLI nicht erreichbar", action: nil, keyEquivalent: "")
            e.isEnabled = false
            menu.addItem(e)
            menu.addItem(NSMenuItem(title: "Pfad: \(cli)", action: nil, keyEquivalent: ""))
            addFooter(menu)
            return
        }
        bookmarksFile = state["file"] as? String ?? ""
        let bookmarks = state["bookmarks"] as? [[String: Any]] ?? []
        let running = state["running"] as? [[String: Any]] ?? []

        addHeader(menu, "Favoriten")
        if bookmarks.isEmpty {
            let e = NSMenuItem(title: "noch keine - unten aus laufenden Sessions waehlen", action: nil, keyEquivalent: "")
            e.isEnabled = false
            menu.addItem(e)
        }
        for b in bookmarks {
            let id = b["id"] as? String ?? ""
            let title = b["title"] as? String ?? id
            let cwd = b["cwd"] as? String ?? ""
            let isRunning = b["running"] as? Bool ?? false
            let note = b["note"] as? String ?? ""
            let tab = b["tab"] as? String ?? ""
            let label = (isRunning ? "● " : "○ ") + (tab.isEmpty ? "" : "[\(tab)]  ") + title

            let item = NSMenuItem(title: label, action: #selector(openBookmark(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = id
            item.toolTip = cwd + (note.isEmpty ? "" : "\n\n" + note) + "\n\n⌥ = entfernen   ⌃ = Ordner im Finder"
            item.attributedTitle = twoLine(main: label, sub: shortPath(cwd) + (note.isEmpty ? "" : "  ·  " + note))
            menu.addItem(item)

            // ⌥-Alternative: entfernen
            let del = NSMenuItem(title: "✕  \(title) entfernen", action: #selector(removeBookmark(_:)), keyEquivalent: "")
            del.target = self
            del.representedObject = id
            del.isAlternate = true
            del.keyEquivalentModifierMask = [.option]
            menu.addItem(del)

            // ⌃-Alternative: Ordner im Finder
            let fin = NSMenuItem(title: "📁  \(shortPath(cwd)) im Finder", action: #selector(revealFolder(_:)), keyEquivalent: "")
            fin.target = self
            fin.representedObject = cwd
            fin.isAlternate = true
            fin.keyEquivalentModifierMask = [.control]
            menu.addItem(fin)
        }

        menu.addItem(.separator())
        let unmarked = running.filter { !($0["bookmarked"] as? Bool ?? false) }
        let sub = NSMenu()
        sub.autoenablesItems = false
        if unmarked.isEmpty {
            let e = NSMenuItem(title: "keine weiteren laufenden Sessions", action: nil, keyEquivalent: "")
            e.isEnabled = false
            sub.addItem(e)
        }
        for r in unmarked {
            let id = r["id"] as? String ?? ""
            let title = r["title"] as? String ?? id
            let cwd = r["cwd"] as? String ?? ""
            let tab = r["tab"] as? String ?? ""
            let label = "☆ " + (tab.isEmpty ? "" : "[\(tab)]  ") + title
            let it = NSMenuItem(title: label, action: #selector(addBookmark(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = id
            it.toolTip = cwd
            it.attributedTitle = twoLine(main: label, sub: shortPath(cwd))
            sub.addItem(it)
        }
        let runItem = NSMenuItem(title: "Laufende Session merken  (\(running.count) aktiv)", action: nil, keyEquivalent: "")
        runItem.submenu = sub
        menu.addItem(runItem)
        addFooter(menu)
    }

    private func addHeader(_ menu: NSMenu, _ text: String) {
        let h = NSMenuItem(title: text, action: nil, keyEquivalent: "")
        h.isEnabled = false
        menu.addItem(h)
    }

    private func addFooter(_ menu: NSMenu) {
        menu.addItem(.separator())
        let f = NSMenuItem(title: "bookmarks.jsonl bearbeiten", action: #selector(editFile), keyEquivalent: "")
        f.target = self
        menu.addItem(f)
        let q = NSMenuItem(title: "ccStars beenden", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(q)
    }

    private func twoLine(main: String, sub: String) -> NSAttributedString {
        let s = NSMutableAttributedString(string: main, attributes: [.font: NSFont.menuFont(ofSize: 0)])
        if !sub.isEmpty {
            s.append(NSAttributedString(string: "\n" + sub, attributes: [
                .font: NSFont.menuFont(ofSize: NSFont.smallSystemFontSize),
                .foregroundColor: NSColor.secondaryLabelColor]))
        }
        return s
    }

    private func shortPath(_ p: String) -> String {
        let home = NSHomeDirectory()
        return p.hasPrefix(home) ? "~" + p.dropFirst(home.count) : p
    }

    // MARK: Aktionen

    @objc private func openBookmark(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        run(["open", id], reportError: true)
    }

    @objc private func removeBookmark(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        run(["remove", id], reportError: true)
    }

    @objc private func addBookmark(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        run(["add", "--id", id], reportError: true)
    }

    @objc private func revealFolder(_ sender: NSMenuItem) {
        guard let p = sender.representedObject as? String else { return }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: p)])
    }

    @objc private func editFile() {
        guard !bookmarksFile.isEmpty else { return }
        NSWorkspace.shared.open(URL(fileURLWithPath: bookmarksFile))
    }

    // MARK: CLI

    @discardableResult
    private func run(_ args: [String], reportError: Bool = false) -> (out: String, ok: Bool) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: cli)
        p.arguments = args
        // launchd vererbt nur /usr/bin:/bin - fuer den python3-Shebang der CLI reicht das,
        // aber osascript/ps/pgrep sollen auch bei Homebrew-Setups gefunden werden.
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        p.environment = env
        let out = Pipe(), err = Pipe()
        p.standardOutput = out
        p.standardError = err
        // stderr nebenlaeufig leeren, stdout hier lesen - beides VOR waitUntilExit,
        // sonst blockiert ein voller Pipe-Puffer Python und Swift gegenseitig.
        var errData = Data()
        let errDone = DispatchSemaphore(value: 0)
        DispatchQueue.global().async {
            errData = err.fileHandleForReading.readDataToEndOfFile()
            errDone.signal()
        }
        do { try p.run() } catch {
            errDone.wait()
            if reportError { alert("ccstars konnte nicht gestartet werden", "\(cli)\n\(error.localizedDescription)") }
            return ("", false)
        }
        let outData = out.fileHandleForReading.readDataToEndOfFile()
        errDone.wait()
        p.waitUntilExit()
        let o = String(data: outData, encoding: .utf8) ?? ""
        let e = String(data: errData, encoding: .utf8) ?? ""
        if p.terminationStatus != 0 && reportError {
            alert("ccstars " + args.joined(separator: " "), e.isEmpty ? o : e)
        }
        return (o, p.terminationStatus == 0)
    }

    private func runJSON(_ args: [String]) -> [String: Any]? {
        let r = run(args)
        guard r.ok, let data = r.out.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return obj
    }

    private func alert(_ title: String, _ text: String) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        a.alertStyle = .warning
        NSApp.activate(ignoringOtherApps: true)
        a.runModal()
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()

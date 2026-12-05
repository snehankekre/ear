// Menu-bar icon for tools/ear.sh: shows on/off, toggles it, grabs the last N minutes.
// Build: ./build.sh (installs ~/Applications/Ear.app with ear.sh inside it)
import AppKit

let earDir = ProcessInfo.processInfo.environment["EAR_DIR"] ?? NSString(string: "~/.ear").expandingTildeInPath
let script = Bundle.main.path(forResource: "ear", ofType: "sh")!
let pidFile = earDir + "/buffer/ffmpeg.pid"

@discardableResult
func ear(_ args: String...) -> String {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/bin/sh")
    p.arguments = [script] + args
    var env = ProcessInfo.processInfo.environment
    env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin" // apps launch without the shell's PATH
    p.environment = env
    let out = Pipe()
    p.standardOutput = out
    p.standardError = out
    try? p.run()
    p.waitUntilExit()
    return String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        .trimmingCharacters(in: .whitespacesAndNewlines)
}

func isOn() -> Bool {
    guard let s = try? String(contentsOfFile: pidFile, encoding: .utf8),
          let pid = Int32(s.trimmingCharacters(in: .whitespacesAndNewlines)) else { return false }
    return kill(pid, 0) == 0
}

func notify(_ text: String) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    p.arguments = ["-e", "display notification \(String(reflecting: text)) with title \"Ear\""]
    try? p.run()
}

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    var grabbing = false

    func applicationDidFinishLaunching(_ n: Notification) {
        item.menu = NSMenu()
        item.menu!.delegate = self
        refresh()
        Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { _ in self.refresh() }
    }

    func refresh() {
        let on = isOn()
        let img = NSImage(systemSymbolName: grabbing ? "waveform" : (on ? "ear.fill" : "ear"),
                          accessibilityDescription: on ? "Ear on" : "Ear off")
        img?.isTemplate = true
        item.button?.image = img
        item.button?.alphaValue = on || grabbing ? 1 : 0.45
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let status = NSMenuItem(title: grabbing ? "Transcribing…" : ear("status"), action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)
        menu.addItem(.separator())
        if isOn() {
            for m in [5, 15, 30, 60] {
                let i = NSMenuItem(title: "Grab last \(m) min", action: #selector(grab(_:)), keyEquivalent: "")
                i.tag = m
                i.target = self
                i.isEnabled = !grabbing
                menu.addItem(i)
            }
            menu.addItem(.separator())
            add(menu, "Turn off (deletes buffer)", #selector(off))
        } else {
            add(menu, "Turn on", #selector(on))
        }
        add(menu, "Open saved folder", #selector(openSaved))
        menu.addItem(.separator())
        add(menu, "Quit icon (recording keeps running)", #selector(NSApp.terminate(_:)), target: NSApp)
    }

    func add(_ menu: NSMenu, _ title: String, _ sel: Selector, target: AnyObject? = nil) {
        let i = NSMenuItem(title: title, action: sel, keyEquivalent: "")
        i.target = target ?? self
        menu.addItem(i)
    }

    @objc func on() { notify(ear("on")); refresh() }
    @objc func off() { notify(ear("off")); refresh() }
    @objc func openSaved() { NSWorkspace.shared.open(URL(fileURLWithPath: earDir + "/saved")) }

    @objc func grab(_ sender: NSMenuItem) {
        let m = sender.tag
        grabbing = true
        refresh()
        DispatchQueue.global().async {
            let r = ear(String(m), "grab")
            DispatchQueue.main.async {
                self.grabbing = false
                self.refresh()
                notify(r)
            }
        }
    }
}

let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()

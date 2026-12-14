import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let monitor = ShiftMonitor()
    private let lock = PunctuationLock()
    private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let permission = NSMenuItem()
    private let toggleShift = NSMenuItem()
    private let toggleSlash = NSMenuItem()
    private let toggleLock = NSMenuItem()
    private let login = NSMenuItem()
    private let prefs = UserDefaults.standard
    private var waitingForAccess: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        prefs.register(defaults: ["ShiftEnabled": true, "SlashEnabled": true])
        let menu = NSMenu()
        menu.delegate = self
        add(permission, "允许辅助功能…", #selector(openAccess), to: menu)
        add(toggleShift, "轻点左 Shift 切换输入法", #selector(changeShift), to: menu)
        add(toggleSlash, "双拼下 / 输入顿号「、」", #selector(changeSlash), to: menu)
        add(toggleLock, "双拼锁定中文标点", #selector(changeLock), to: menu)
        menu.addItem(.separator())
        add(login, "登录时启动", #selector(changeLogin), to: menu)
        menu.addItem(withTitle: "退出双拼标点", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        status.menu = menu
        monitor.onTap = { [weak self] in
            let result = selectNextInputSource()
            if result != noErr { self?.showError("输入法切换失败（\(result)）") }
        }
        configureKeyboard()
    }

    private func add(_ item: NSMenuItem, _ title: String, _ action: Selector, to menu: NSMenu) {
        item.title = title
        item.action = action
        item.target = self
        menu.addItem(item)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        status.button?.performClick(nil)
        return true
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshLogin()
    }

    private func configureKeyboard() {
        monitor.stop()
        waitingForAccess?.invalidate()
        waitingForAccess = nil
        monitor.shiftEnabled = prefs.bool(forKey: "ShiftEnabled")
        monitor.slashEnabled = prefs.bool(forKey: "SlashEnabled")
        toggleShift.state = monitor.shiftEnabled ? .on : .off
        toggleSlash.state = monitor.slashEnabled ? .on : .off
        toggleLock.state = lock.enabled ? .on : .off
        permission.isHidden = true
        refreshLogin()
        setIcon("shift.fill", "双拼标点")
        guard monitor.shiftEnabled || monitor.slashEnabled else {
            setIcon(lock.enabled ? "text.quote" : "pause.circle", lock.enabled ? "仅锁定中文标点" : "全部功能已关闭")
            return
        }
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        guard AXIsProcessTrustedWithOptions(options as CFDictionary) else {
            permission.isHidden = false
            permission.title = "允许辅助功能…"
            setIcon("exclamationmark.triangle", "切换和改键等待辅助功能授权")
            waitingForAccess = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
                if AXIsProcessTrusted() { self?.configureKeyboard() }
            }
            return
        }
        if !monitor.start() {
            permission.isHidden = false
            permission.title = "重新启用键盘功能…"
            setIcon("exclamationmark.triangle", "键盘功能未能启动")
        }
    }

    private func setIcon(_ symbol: String, _ description: String) {
        status.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "双拼标点")
        status.button?.toolTip = description
    }

    @objc private func openAccess() {
        if AXIsProcessTrusted() {
            configureKeyboard()
        } else {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
        }
    }

    @objc private func changeShift() {
        prefs.set(!monitor.shiftEnabled, forKey: "ShiftEnabled")
        configureKeyboard()
    }

    @objc private func changeSlash() {
        prefs.set(!monitor.slashEnabled, forKey: "SlashEnabled")
        configureKeyboard()
    }

    @objc private func changeLock() {
        lock.enabled.toggle()
        toggleLock.state = lock.enabled ? .on : .off
        if !monitor.shiftEnabled && !monitor.slashEnabled { configureKeyboard() }
    }

    private func refreshLogin() {
        let state = SMAppService.mainApp.status
        login.state = state == .enabled ? .on : .off
        login.title = state == .requiresApproval ? "在系统设置中允许登录启动…" : "登录时启动"
    }

    @objc private func changeLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else if service.status != .requiresApproval {
                try service.register()
            }
            if service.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
        } catch {
            showError(error.localizedDescription)
        }
        refreshLogin()
    }

    private func showError(_ text: String) {
        let alert = NSAlert()
        alert.messageText = "双拼标点"
        alert.informativeText = text
        alert.runModal()
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()

import AppKit
import Carbon

func isShuangpin() -> Bool {
    let source = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
    let id = TISGetInputSourceProperty(source, kTISPropertyInputSourceID)
    return Unmanaged<CFString>.fromOpaque(id!).takeUnretainedValue() as String == "com.apple.inputmethod.SCIM.Shuangpin"
}

/// The Chinese input methods share this setting. Only change it while Simplified
/// Shuangpin is selected, including on the way back from an English keyboard.
final class PunctuationLock: NSObject {
    private let engine = UserDefaults(suiteName: "com.apple.inputmethod.CoreChineseEngineFramework")!
    private let halfWidth = "usesHalfwidthPunctuation"
    private let setting = "LockShuangpinPunctuation"

    var enabled: Bool {
        get { UserDefaults.standard.bool(forKey: setting) }
        set {
            UserDefaults.standard.set(newValue, forKey: setting)
            enforce()
        }
    }

    override init() {
        super.init()
        UserDefaults.standard.register(defaults: [setting: true])
        engine.addObserver(self, forKeyPath: halfWidth, options: [], context: nil)
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(sourceChanged(_:)),
            name: Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil, suspensionBehavior: .deliverImmediately
        )
        enforce()
    }

    deinit {
        engine.removeObserver(self, forKeyPath: halfWidth)
        DistributedNotificationCenter.default().removeObserver(self)
    }

    override func observeValue(forKeyPath keyPath: String?, of object: Any?,
                               change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        // Cross-process preference notifications can arrive on a background thread.
        DispatchQueue.main.async { [weak self] in self?.enforce() }
    }

    @objc private func sourceChanged(_ notification: Notification) {
        enforce()
    }

    private func enforce() {
        if enabled && engine.bool(forKey: halfWidth) && isShuangpin() {
            engine.set(false, forKey: halfWidth)
        }
    }
}

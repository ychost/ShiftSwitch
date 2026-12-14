import AppKit
import Carbon

// Check for combinations without reading the characters typed.
private func otherEvents() -> UInt64 {
    let types: [CGEventType] = [
        .keyDown, .keyUp, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel
    ]
    return types.reduce(0) { count, type in
        count + UInt64(CGEventSource.counterForEventType(.combinedSessionState, eventType: type))
    }
}

final class ShiftMonitor {
    private var port: CFMachPort?
    private var tap = ShiftTap()
    private var slash = SlashKey()
    private var startCount: UInt64 = 0
    var shiftEnabled = true
    var slashEnabled = true
    var onTap: () -> Void = {}

    func start() -> Bool {
        var mask: CGEventMask = 0
        if shiftEnabled { mask |= 1 << CGEventType.flagsChanged.rawValue }
        if slashEnabled { mask |= (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue) }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, context in
                let monitor = Unmanaged<ShiftMonitor>.fromOpaque(context!).takeUnretainedValue()
                monitor.receive(type, event)
                return Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }
        let source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        guard CGEvent.tapIsEnabled(tap: port) else {
            CFMachPortInvalidate(port)
            return false
        }
        self.port = port
        return true
    }

    func stop() {
        if let port { CFMachPortInvalidate(port) }
        port = nil
        tap.reset()
        slash.reset()
    }

    private func receive(_ type: CGEventType, _ event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            tap.reset()
            slash.reset()
            if let port { CGEvent.tapEnable(tap: port, enable: true) }
            return
        }
        if type == .keyDown || type == .keyUp {
            tap.reset()
            slash.remap(event, isShuangpin: isShuangpin())
            return
        }

        let otherModifiers: CGEventFlags = [
            .maskCommand, .maskControl, .maskAlternate, .maskSecondaryFn,
            CGEventFlags(rawValue: UInt64(NX_DEVICERSHIFTKEYMASK))
        ]
        let input: ShiftTap.Event
        if event.getIntegerValueField(.keyboardEventKeycode) != kVK_Shift ||
            !event.flags.intersection(otherModifiers).isEmpty || NSEvent.pressedMouseButtons != 0 {
            input = .other
        } else if event.flags.contains(.maskShift) {
            startCount = otherEvents()
            input = .leftDown
        } else {
            input = otherEvents() == startCount ? .leftUp : .other
        }
        if tap.handle(input, at: Double(event.timestamp) / 1_000_000_000) {
            // Let macOS finish delivering the modifier release first.
            DispatchQueue.main.async { [weak self] in self?.onTap() }
        }
    }
}

func selectNextInputSource() -> OSStatus {
    let filter: [String: Any] = [
        kTISPropertyInputSourceCategory as String: kTISCategoryKeyboardInputSource as String,
        kTISPropertyInputSourceIsSelectCapable as String: true
    ]
    let sources = TISCreateInputSourceList(filter as CFDictionary, false)
        .takeRetainedValue() as! [TISInputSource]
    let current = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
    guard let index = sources.firstIndex(where: { CFEqual($0, current) }) else {
        return OSStatus(paramErr)
    }
    return TISSelectInputSource(sources[(index + 1) % sources.count])
}

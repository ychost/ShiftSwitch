import Carbon
import CoreGraphics

struct SlashKey {
    private var redirected = false

    mutating func reset() {
        redirected = false
    }

    // Only query the input source on a plain slash press. Keep its mapping
    // through autorepeat and key-up even if the user releases Shift first.
    mutating func remap(_ event: CGEvent, isShuangpin: @autoclosure () -> Bool) {
        guard event.getIntegerValueField(.keyboardEventKeycode) == kVK_ANSI_Slash else { return }
        if event.type == .keyDown && event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
            let modifiers: CGEventFlags = [.maskShift, .maskCommand, .maskAlternate, .maskControl, .maskSecondaryFn]
            redirected = event.flags.intersection(modifiers).isEmpty && isShuangpin()
        }
        if redirected {
            event.setIntegerValueField(.keyboardEventKeycode, value: Int64(kVK_ANSI_Backslash))
        }
        if event.type == .keyUp { reset() }
    }
}

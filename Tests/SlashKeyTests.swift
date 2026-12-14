import Carbon
import CoreGraphics

@main
struct SlashKeyTests {
    static func main() {
        var slash = SlashKey()

        func check(down: Bool, key: Int = kVK_ANSI_Slash, flags: CGEventFlags = [],
                   shuangpin: Bool = true, autorepeat: Bool = false, mapped: Bool = false, line: UInt = #line) {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(key), keyDown: down)!
            event.flags = flags
            if autorepeat { event.setIntegerValueField(.keyboardEventAutorepeat, value: 1) }
            slash.remap(event, isShuangpin: shuangpin)
            let expected = mapped ? kVK_ANSI_Backslash : key
            precondition(event.getIntegerValueField(.keyboardEventKeycode) == Int64(expected),
                         "Unexpected key for flags \(flags.rawValue)", line: line)
            precondition(event.flags == flags, "Modifiers changed", line: line)
        }

        check(down: false)
        check(down: true, mapped: true)
        check(down: false, mapped: true)
        check(down: true, shuangpin: false)
        check(down: false, shuangpin: false)
        for flag: CGEventFlags in [.maskShift, .maskCommand, .maskAlternate, .maskControl, .maskSecondaryFn] {
            check(down: true, flags: flag)
            check(down: false)
        }

        // The original press determines the release even after other input.
        check(down: true, mapped: true)
        check(down: true, key: kVK_ANSI_A)
        check(down: false, key: kVK_ANSI_A)
        check(down: true, shuangpin: false, autorepeat: true, mapped: true)
        check(down: false, flags: .maskShift, shuangpin: false, mapped: true)
        check(down: false)
        check(down: true, key: kVK_ANSI_KeypadDivide)
        check(down: false, key: kVK_ANSI_KeypadDivide)
        check(down: true, mapped: true)
        slash.reset()
        check(down: false)

        print("SlashKey tests passed")
    }
}

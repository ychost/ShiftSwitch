import Foundation

@main
struct ShiftTapTests {
    static func main() {
        var tap = ShiftTap()

        func check(_ event: ShiftTap.Event, at time: TimeInterval,
                   switches: Bool = false, line: UInt = #line) {
            let result = tap.handle(event, at: time)
            precondition(result == switches, "Unexpected switch result for \(event) at \(time)", line: line)
        }

        // The timeout is inclusive. Only the release can trigger a switch.
        check(.leftDown, at: 0)
        check(.leftUp, at: 0.30, switches: true)
        check(.leftUp, at: 0.31)

        check(.leftDown, at: 1)
        check(.leftUp, at: 1.301)
        check(.leftDown, at: 1.40)
        check(.leftUp, at: 1.48, switches: true)

        // A key, mouse button or wheel event cancels the current tap only.
        check(.leftDown, at: 2)
        check(.other, at: 2.03)
        check(.leftUp, at: 2.07)
        check(.leftDown, at: 2.10)
        check(.other, at: 2.12)
        check(.other, at: 2.15)
        check(.leftUp, at: 2.18)

        // Two quick taps are independent, including after an interrupted tap.
        check(.leftDown, at: 2.20)
        check(.leftUp, at: 2.25, switches: true)
        check(.leftDown, at: 2.30)
        check(.leftUp, at: 2.35, switches: true)

        // Pausing mid-press discards the pending release.
        check(.leftDown, at: 3)
        tap.reset()
        check(.leftUp, at: 3.10)
        check(.other, at: 3.15)
        check(.leftUp, at: 3.20)
        check(.leftDown, at: 3.30)
        check(.leftUp, at: 3.40, switches: true)

        print("ShiftTap tests passed")
    }
}

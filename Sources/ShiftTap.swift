import Foundation

struct ShiftTap {
    enum Event { case leftDown, leftUp, other }

    private var pressedAt: TimeInterval?

    mutating func reset() {
        pressedAt = nil
    }

    mutating func handle(_ event: Event, at time: TimeInterval) -> Bool {
        switch event {
        case .leftDown:
            pressedAt = time
        case .leftUp:
            guard let start = pressedAt else { return false }
            reset()
            return time <= start + 0.30
        case .other:
            reset()
        }
        return false
    }
}

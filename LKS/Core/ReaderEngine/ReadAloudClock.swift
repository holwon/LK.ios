import Foundation

protocol ReadAloudClock: Sendable {
    func now() -> Date
    func schedule(after seconds: TimeInterval, _ execute: @escaping @Sendable () -> Void) -> ReadAloudCancellable
}

protocol ReadAloudCancellable: AnyObject, Sendable {
    func cancel()
}

final class SystemReadAloudClock: ReadAloudClock, @unchecked Sendable {
    func now() -> Date {
        Date()
    }

    func schedule(after seconds: TimeInterval, _ execute: @escaping @Sendable () -> Void) -> ReadAloudCancellable {
        let task = DispatchWorkItem(block: execute)
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: task)
        return DispatchReadAloudCancellable(task)
    }
}

final class DispatchReadAloudCancellable: ReadAloudCancellable, @unchecked Sendable {
    private let workItem: DispatchWorkItem
    init(_ workItem: DispatchWorkItem) {
        self.workItem = workItem
    }
    func cancel() {
        workItem.cancel()
    }
}

final class FakeReadAloudClock: ReadAloudClock, @unchecked Sendable {
    private let lock = NSLock()
    private var current: Date
    private var entries: [(fireAt: Date, action: @Sendable () -> Void)] = []

    init(start: Date = Date(timeIntervalSince1970: 1_700_000_000)) {
        current = start
    }

    func now() -> Date {
        lock.lock()
        defer { lock.unlock() }
        return current
    }

    func advance(by seconds: TimeInterval) {
        lock.lock()
        current = current.addingTimeInterval(seconds)
        let due = entries.filter { $0.fireAt <= current }
        entries.removeAll { $0.fireAt <= current }
        lock.unlock()
        for entry in due {
            entry.action()
        }
    }

    func schedule(after seconds: TimeInterval, _ execute: @escaping @Sendable () -> Void) -> ReadAloudCancellable {
        let token = FakeCancellable()
        lock.lock()
        let fireAt = current.addingTimeInterval(seconds)
        entries.append((fireAt: fireAt, action: { [weak token] in
            guard let token, !token.isCancelled else {
                return
            }
            execute()
        }))
        lock.unlock()
        return token
    }
}

final class FakeCancellable: ReadAloudCancellable, @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false
    var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    func cancel() {
        lock.lock()
        cancelled = true
        lock.unlock()
    }
}

enum ReadAloudSleepTimerCalculator {
    static func deadline(for timer: ReadAloudSleepTimer, from start: Date) -> Date? {
        switch timer {
        case .off, .endOfChapter:
            return nil
        case .minutes(let minutes):
            return start.addingTimeInterval(TimeInterval(minutes * 60))
        }
    }
}

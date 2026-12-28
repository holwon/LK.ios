import Foundation

actor SignInStateStore {
    private static let file = "sign-in-state.json"

    private var store: FileStore
    private var cache: [Int: SignInWelfareState] = [:]

    init(scope: String) {
        store = .applicationSupport(scope: scope)
    }

    init(directory: URL) {
        store = FileStore(directory: directory)
    }

    func useScope(_ scope: String) {
        store = .applicationSupport(scope: scope)
        cache.removeAll()
    }

    func state(uid: Int) throws -> SignInWelfareState {
        if let cached = cache[uid] {
            return cached
        }
        let values = (try store.load([String: SignInWelfareState].self, from: Self.file)) ?? [:]
        let state = values[String(uid)] ?? SignInWelfareState()
        cache[uid] = state
        return state
    }

    func update(_ state: SignInWelfareState, uid: Int) throws {
        var values = (try store.load([String: SignInWelfareState].self, from: Self.file)) ?? [:]
        values[String(uid)] = state
        try store.save(values, to: Self.file)
        cache[uid] = state
    }

    func clear() throws {
        cache.removeAll()
        try store.save([String: SignInWelfareState](), to: Self.file)
    }
}

import os

// tiny unfair lock, shared by the sensor thread and the screen
final class Lock {
    private let p: UnsafeMutablePointer<os_unfair_lock>
    init() {
        p = .allocate(capacity: 1)
        p.initialize(to: os_unfair_lock())
    }
    deinit {
        p.deinitialize(count: 1)
        p.deallocate()
    }
    func lock() { os_unfair_lock_lock(p) }
    func unlock() { os_unfair_lock_unlock(p) }
    func tryLock() -> Bool { os_unfair_lock_trylock(p) }

    @discardableResult
    func with<T>(_ f: () -> T) -> T {
        lock(); defer { unlock() }
        return f()
    }
}

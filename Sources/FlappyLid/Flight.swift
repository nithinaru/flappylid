import Foundation

// everything that turns lid movement into flying. no UI in here, so it's easy to test

// A) a quick dip = one flap, faster dip = bigger flap
struct FlapDetector {
    enum Kick { case flap(Double), grow(Double) }   // upward speed to set, or to add

    var threshold = 60.0        // closing this fast (deg/s) counts as a flap
    let full = 260.0            // this fast = biggest flap
    let small = 560.0, big = 900.0   // jump speeds, px/s
    let cooldown = 0.18
    let growFor = 0.12          // the flap fires right away, then grows while the dip's still speeding up

    private(set) var velocity = 0.0     // signed deg/s, minus = closing
    private(set) var best = 0.0         // fastest bit of the last dip
    private(set) var count = 0
    private var last: Double?
    private var since = 9.0
    private var dipping = false

    func jump(_ speed: Double) -> Double {
        small + (big - small) * min(max((speed - threshold) / (full - threshold), 0), 1)
    }
    var strength: Double { (jump(best) - small) / (big - small) }

    mutating func step(angle: Double, dt: Double) -> Kick? {
        let raw = (angle - (last ?? angle)) / dt
        last = angle
        velocity += (raw - velocity) * (1 - exp(-dt / 0.025))
        since += dt
        let closing = -velocity
        if dipping {
            if closing > best, since < growFor {
                let extra = jump(closing) - jump(best)
                best = closing
                return .grow(extra)
            }
            // one motion = one flap: the lid has to stop closing before the next one
            if closing < threshold * 0.3 { dipping = false }
            return nil
        }
        guard closing > threshold, since > cooldown else { return nil }
        dipping = true; since = 0; best = closing; count += 1
        return .flap(jump(closing))
    }
}

// B) lid angle = height. the sensor only does whole degrees, so smooth the steps out
struct Altitude {
    var low = 55.0, high = 125.0
    private(set) var value = 0.5        // 0 = bottom, 1 = top
    private var mid = 0.5

    mutating func step(angle: Double, dt: Double) {
        let goal = min(max((angle - low) / (high - low), 0), 1), k = 1 - exp(-dt / 0.035)
        mid += (goal - mid) * k
        value += (mid - value) * k
    }
}

// learns your range: open wide + hold, then tilt low + hold
struct Calibration {
    enum Phase { case open, low, done }
    static let floor = 50.0     // the display can sleep if the lid goes much lower
    private(set) var phase = Phase.open
    private(set) var high = 125.0, low = 55.0
    private(set) var hold = 0.0         // 0...1, how long you've been still
    private var ref = 0.0, still = 0.0, age = 0.0

    mutating func step(angle: Double, dt: Double) {
        guard phase != .done else { return }
        age += dt
        if abs(angle - ref) > 1 { ref = angle; still = 0 }
        let ready = phase == .open ? angle >= 90 && age > 1.5 : angle <= high - 25
        still = ready ? still + dt : 0
        hold = min(still / 1.2, 1)
        guard hold >= 1 else { return }
        if phase == .open { high = angle; phase = .low } else { low = max(angle, Calibration.floor); phase = .done }
        still = 0; hold = 0; age = 0
    }
    mutating func skip(low: Double, high: Double) { self.low = low; self.high = high; phase = .done }
}

enum Mode: String { case flap = "FLAP", altitude = "ALTITUDE" }

// plain test course. nothing kills you, it just counts hits so you can compare modes
struct Course {
    static let w = 1512.0, h = 800.0    // h = the floor, the readout sits under it
    static let x = 520.0, r = 34.0
    static let gateW = 110.0, gap = 360.0, spacing = 640.0, speed = 270.0
    struct Gate { var x, mid: Double; var hit = false, counted = false }

    private(set) var y = h / 2, vy = 0.0
    private(set) var gates: [Gate] = []
    private(set) var clean = 0, hits = 0, flash = 0.0
    private(set) var started = false
    let gravity = 1500.0, maxFall = 720.0

    mutating func reset() { self = Course() }

    mutating func step(_ dt: Double, mode: Mode, kicks: [FlapDetector.Kick], altitude: Double) {
        flash = max(0, flash - dt * 4)
        for k in kicks {
            switch k {
            case .flap(let v): vy = v; started = true
            case .grow(let v): vy += v
            }
        }
        if mode == .altitude {
            started = true
            y = Course.h - 50 - altitude * (Course.h - 100)
        }
        guard started else { return }
        if mode == .flap {
            vy = max(vy - gravity * dt, -maxFall)
            y -= vy * dt
            if y > Course.h - Course.r { y = Course.h - Course.r; vy = max(vy, 0) }
            if y < Course.r { y = Course.r; vy = min(vy, 0) }
        }

        if gates.isEmpty || gates.last!.x < Course.w - Course.spacing {
            gates.append(Gate(x: Course.w + Course.gateW, mid: gates.isEmpty ? Course.h / 2 : .random(in: 230...(Course.h - 230))))
        }
        for i in gates.indices {
            gates[i].x -= Course.speed * dt
            let g = gates[i]
            // closest point on each half, so corners feel fair
            let dx = Course.x - min(max(Course.x, g.x - Course.gateW / 2), g.x + Course.gateW / 2)
            let top = g.mid - Course.gap / 2, bot = g.mid + Course.gap / 2
            let dy = min(max(0, y - top), max(0, bot - y))
            if !g.hit, dx * dx + dy * dy < Course.r * Course.r { gates[i].hit = true; hits += 1; flash = 1 }
            if !g.counted, g.x + Course.gateW / 2 < Course.x - Course.r {
                gates[i].counted = true
                if !gates[i].hit { clean += 1 }
            }
        }
        gates.removeAll { $0.x < -Course.gateW }
    }
}

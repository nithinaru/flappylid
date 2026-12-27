import Foundation

// everything that turns lid movement into flying. no UI in here, so it's easy to test

// a quick dip = one flap, faster dip = bigger flap
struct FlapDetector {
    enum Kick { case flap(Double), grow(Double) }   // upward speed to set, or to add

    var threshold = 60.0        // closing this fast (deg/s) counts as a flap
    let full = 260.0            // this fast = biggest flap
    let small = 480.0, big = 660.0   // jump speeds, px/s. short hops so you keep flapping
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

// the whole game: bird, pipes, score
struct World {
    static let w = 1512.0, floor = 800.0, x = 600.0, r = 38.0
    static let pipeW = 132.0
    static let easy = 3         // the first few gaps are huge, and the floor only bounces you
    enum Phase { case ready, playing, dead }
    enum Event { case flap, point, crash }
    struct Pipe { var x, mid, gap: Double; var passed = false }

    private(set) var phase = Phase.ready
    private(set) var y = 400.0, vy = 0.0, tilt = 0.0
    private(set) var pipes: [Pipe] = []
    private(set) var score = 0, flaps = 0
    private(set) var scroll = 0.0, time = 0.0, deadFor = 0.0, flash = 0.0
    var best = 0
    private var made = 0
    let gravity = 1700.0, maxFall = 750.0    // heavy like the real thing, but not brutal

    // 0 at the start, 1 by about 40 points
    private var ramp: Double { min(Double(max(score - World.easy, 0)) / 37, 1) }
    var speed: Double { 230 + 100 * ramp }

    private mutating func start() {
        phase = .playing; pipes = []; score = 0; made = 0; y = 400; vy = 0; tilt = 0; deadFor = 0
    }

    mutating func step(_ dt: Double, _ kicks: [FlapDetector.Kick]) -> [Event] {
        var out: [Event] = []
        time += dt; flash = max(0, flash - dt * 6)
        for k in kicks {
            switch k {
            case .flap(let v):
                if phase == .dead, deadFor < 0.7 { continue }   // so the crash wobble doesn't restart it
                if phase != .playing { start() }
                vy = v; flaps += 1; out.append(.flap)
            case .grow(let v): if phase == .playing { vy += v }
            }
        }
        if phase == .ready { y = 400 + sin(time * 4) * 12; scroll += speed * dt; return out }

        vy = max(vy - gravity * dt, -maxFall)
        y -= vy * dt
        if y < World.r { y = World.r; vy = min(vy, 0) }
        let nose = min(max(-vy * 0.09, -24), phase == .dead ? 85 : 55)
        tilt += (nose - tilt) * (1 - exp(-dt / 0.07))

        if phase == .dead {
            deadFor += dt
            if y > World.floor - World.r { y = World.floor - World.r; vy = 0 }
            return out
        }

        scroll += speed * dt
        addPipes()
        var hit = false
        for i in pipes.indices {
            pipes[i].x -= speed * dt
            let p = pipes[i], dx = World.x - min(max(World.x, p.x - World.pipeW / 2), p.x + World.pipeW / 2)
            let dy = min(max(0, y - (p.mid - p.gap / 2)), max(0, p.mid + p.gap / 2 - y))
            if dx * dx + dy * dy < World.r * World.r { hit = true }
            if !p.passed, p.x < World.x { pipes[i].passed = true; if !hit { score += 1; out.append(.point) } }
        }
        pipes.removeAll { $0.x < -World.pipeW * 2 }
        if y > World.floor - World.r {
            y = World.floor - World.r
            if score < World.easy { vy = 560 } else { hit = true }
        }
        if hit {
            phase = .dead; flash = 1; vy = 420; out.append(.crash)
            best = max(best, score)
        }
        return out
    }

    private mutating func addPipes() {
        guard pipes.isEmpty || pipes.last!.x < World.w + 160 - 620 else { return }
        let first = made < World.easy
        let gap = first ? 600 : 450 - 110 * ramp
        var mid = first ? 400 + Double.random(in: -30...30) : Double.random(in: (gap / 2 + 70)...(World.floor - gap / 2 - 70))
        // never ask for a jump you can't make in time
        if let l = pipes.last { mid = min(max(mid, l.mid - 200), l.mid + 200) }
        pipes.append(Pipe(x: World.w + 160, mid: mid, gap: gap))
        made += 1
    }

    // for --shot
    mutating func pose(score s: Int, y: Double, tilt: Double, pipes: [Pipe], dead: Bool = false, best: Int = 0) {
        phase = dead ? .dead : .playing; score = s; self.y = y; self.tilt = tilt; self.pipes = pipes; self.best = best; scroll = 700
    }
}

// F1. stage text moves on by itself, for a one-take phone video
struct Film {
    static let stages: [(title: String, line: String)] = [
        ("THE LID", "WATCH THE NUMBER"), ("FLAP", "ONE DIP = ONE FLAP"), ("FLY", "NO KEYBOARD. JUST THE LID."), ("HIGH SCORE", ""),
    ]
    static let badge = "THE LID IS THE CONTROLLER"
    private(set) var stage = 0, age = 0.0
    private var lo = 999.0, hi = -999.0
    private let flaps0: Int
    init(flaps: Int) { flaps0 = flaps }

    mutating func step(_ dt: Double, angle: Double, _ w: World) {
        age += dt
        lo = min(lo, angle); hi = max(hi, angle)
        let done: Bool
        switch stage {
        case 0: done = age > 1 && (hi - lo > 20 || w.flaps > flaps0)
        case 1: done = w.flaps - flaps0 >= 3 && age > 1
        case 2: done = w.phase == .playing && w.score >= 3 && age > 1
        default: done = false
        }
        if done { stage += 1; age = 0 }
    }
    mutating func jump(_ i: Int) { stage = i; age = 9 }
}

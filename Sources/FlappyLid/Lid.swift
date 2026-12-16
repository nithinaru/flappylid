import SwiftUI
import AppKit

// sensor thread + keys. the screen grabs a snapshot every frame
final class Lid: ObservableObject {
    @Published private(set) var sensorOK: Bool?
    private(set) var readout = true
    var world = World()
    var film: Film?

    private let lock = Lock()
    private var _angle = 0.0
    private var _flap = FlapDetector()
    private var kicks: [FlapDetector.Kick] = []
    private var sensor: LidSensor?
    private var keys: Any?
    private var awake: NSObjectProtocol?
    private let sounds = Sounds()

    // plain copies for drawing
    private(set) var angle = 0.0, flap = FlapDetector()

    func boot() {
        guard keys == nil else { return }
        let d = UserDefaults.standard
        world.best = d.integer(forKey: "best")
        if d.object(forKey: "trigger") != nil { _flap.threshold = min(max(d.double(forKey: "trigger"), 40), 150) }
        // nobody's touching the keyboard, so without this the display dims mid-game
        awake = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled], reason: "playing with the lid")
        keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard let self, e.modifierFlags.intersection([.command, .control]).isEmpty else { return e }
            return self.key(Int(e.keyCode), again: e.isARepeat) ? nil : e
        }
        sounds.start()
        find()
    }

    func frame(_ dt: Double) {
        let k = lock.with { () -> [FlapDetector.Kick] in
            angle = _angle; flap = _flap
            defer { kicks.removeAll() }
            return kicks
        }
        guard sensorOK == true else { return }
        let best = world.best
        for e in world.step(dt, k) { sounds.play(e) }
        if world.best != best { UserDefaults.standard.set(world.best, forKey: "best") }
        film?.step(dt, angle: angle, world)
    }

    private func find() {
        guard sensor == nil else { return }
        sensor = LidSensor.open()
        sensorOK = sensor != nil
        guard let s = sensor else { return }
        let t = Thread { [weak self] in self?.loop(s) }
        t.qualityOfService = .userInteractive
        t.name = "lid-sensor"
        t.start()
    }

    // ~120 Hz
    private func loop(_ s: LidSensor) {
        func now() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1e9 }
        var last = now()
        while true {
            let t0 = now()
            if let a = s.read() {
                let dt = max(t0 - last, 0.001)
                last = t0
                lock.with {
                    _angle = Double(a)
                    if let k = _flap.step(angle: Double(a), dt: dt) { kicks.append(k) }
                }
            } else if t0 - last > 1 {   // sensor went away
                DispatchQueue.main.async { self.sensor = nil; self.sensorOK = false }
                return
            }
            let left = 1.0 / 120 - (now() - t0)
            if left > 0 { Thread.sleep(forTimeInterval: left) }
        }
    }

    private func nudge(_ by: Double) {
        let t = lock.with { () -> Double in
            _flap.threshold = min(max(_flap.threshold + by, 40), 150)
            return _flap.threshold
        }
        UserDefaults.standard.set(t, forKey: "trigger")
    }

    // none of these fly the bird. only the lid does
    private func key(_ code: Int, again: Bool) -> Bool {
        if again { return true }
        switch code {
        case 122:                       // f1, always a fresh take
            let best = world.best
            world = World(); world.best = best
            film = film == nil ? Film(flaps: 0) : nil
        case 50: readout.toggle()       // `
        case 27: nudge(10)              // -
        case 24: nudge(-10)             // =
        case 36: if sensorOK == false { find() }
        case 53: if let w = NSApp.keyWindow, w.styleMask.contains(.fullScreen) { w.toggleFullScreen(nil) }
        default: return false
        }
        NSCursor.setHiddenUntilMouseMoves(true)
        return true
    }

    // for --shot
    func pose(angle: Double, sensor: Bool = true) { self.angle = angle; sensorOK = sensor }
}

import SwiftUI
import AppKit

// sensor thread + keys. the screen grabs a snapshot every frame
final class Lid: ObservableObject {
    struct Snap {
        var angle = 0.0
        var flap = FlapDetector()
        var altitude = Altitude()
        var cal = Calibration()
        var lost = false
    }

    @Published private(set) var sensorOK: Bool?
    private(set) var mode = Mode.flap
    private(set) var readout = true
    var course = Course()

    private let lock = Lock()
    private var snap = Snap()
    private var kicks: [FlapDetector.Kick] = []
    private var sensor: LidSensor?
    private var keys: Any?
    private var awake: NSObjectProtocol?

    func boot() {
        guard keys == nil else { return }
        // nobody's touching the keyboard, so without this the display dims mid-game
        awake = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled], reason: "playing with the lid")
        keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard let self, e.modifierFlags.intersection([.command, .control]).isEmpty else { return e }
            return self.key(Int(e.keyCode), again: e.isARepeat) ? nil : e
        }
        find()
    }

    // what happened since last frame
    func take() -> (Snap, [FlapDetector.Kick]) {
        lock.with { let k = kicks; kicks.removeAll(); return (snap, k) }
    }

    private func find() {
        guard sensor == nil else { return }
        sensor = LidSensor.open()
        sensorOK = sensor != nil
        guard let s = sensor else { return }
        lock.with { snap = Snap() }
        let t = Thread { [weak self] in self?.loop(s) }
        t.qualityOfService = .userInteractive
        t.name = "lid-sensor"
        t.start()
    }

    private func loop(_ s: LidSensor) {
        func now() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1e9 }
        var last = now()
        while true {
            let t0 = now()
            if let a = s.read() {
                let dt = max(t0 - last, 0.001)
                last = t0
                feed(Double(a), dt)
            } else if t0 - last > 1 {   // sensor went away
                DispatchQueue.main.async { self.sensor = nil; self.sensorOK = false }
                return
            }
            let left = 1.0 / 120 - (now() - t0)
            if left > 0 { Thread.sleep(forTimeInterval: left) }
        }
    }

    private func feed(_ a: Double, _ dt: Double) {
        lock.with {
            snap.angle = a
            let k = snap.flap.step(angle: a, dt: dt)
            if snap.cal.phase != .done {
                snap.cal.step(angle: a, dt: dt)
                if snap.cal.phase == .done { apply() }
            } else if let k { kicks.append(k) }
            snap.altitude.step(angle: a, dt: dt)
        }
    }

    private func apply() {
        snap.altitude.low = snap.cal.low; snap.altitude.high = snap.cal.high
        UserDefaults.standard.set([snap.cal.low, snap.cal.high], forKey: "range")
    }

    private func key(_ code: Int, again: Bool) -> Bool {
        if again { return true }
        switch code {
        case 48: mode = mode == .flap ? .altitude : .flap; course.reset()      // tab
        case 50: readout.toggle()                                              // `
        case 15: lock.with { snap.cal = Calibration() }; course.reset()        // r
        case 27: lock.with { snap.flap.threshold = min(snap.flap.threshold + 10, 150) }   // -
        case 24: lock.with { snap.flap.threshold = max(snap.flap.threshold - 10, 40) }    // =
        case 36:                                                               // return
            if sensorOK == false { find(); break }
            lock.with {
                guard snap.cal.phase != .done else { return }
                let r = UserDefaults.standard.array(forKey: "range") as? [Double] ?? [55, 125]
                snap.cal.skip(low: r[0], high: r[1]); apply()
            }
        case 53: if let w = NSApp.keyWindow, w.styleMask.contains(.fullScreen) { w.toggleFullScreen(nil) }
        default: return false
        }
        NSCursor.setHiddenUntilMouseMoves(true)
        return true
    }

    // for --shot: replay a fake lid, no hardware needed
    func fake(_ m: Mode, calibrated: Bool, sensor ok: Bool = true, seconds: Double, _ lid: (Double) -> Double) {
        mode = m; sensorOK = ok
        if calibrated { snap.cal.skip(low: 55, high: 125) }
        for i in 0..<Int(seconds * 120) {
            feed(lid(Double(i) / 120).rounded(), 1.0 / 120)
            let k = kicks; kicks.removeAll()
            if snap.cal.phase == .done { course.step(1.0 / 120, mode: m, kicks: k, altitude: snap.altitude.value) }
        }
    }
}

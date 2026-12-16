import SwiftUI
import AppKit

// plain prototype look: boxes and a dot. real art comes after the controls are picked
final class Clock {
    private var last: Date?
    private let log = ProcessInfo.processInfo.environment["FLAPPYLID_FPS"] != nil
    private var gaps: [Double] = []
    func tick(_ d: Date) -> Double {
        let gap = last.map { d.timeIntervalSince($0) } ?? 0
        last = d
        if log, gap > 0 {
            gaps.append(gap)
            let sum = gaps.reduce(0, +)
            if sum > 2 {
                print(String(format: "fps %.0f  slowest frame %.1f ms", Double(gaps.count) / sum, gaps.max()! * 1000)); fflush(stdout)
                gaps.removeAll()
            }
        }
        return min(max(gap, 0), 0.05)
    }
}

struct Screen: View {
    @ObservedObject var lid: Lid
    let clock: Clock
    var body: some View {
        TimelineView(.animation) { tl in
            Canvas(opaque: true) { ctx, size in
                let dt = clock.tick(tl.date), (s, kicks) = lid.take()
                if lid.sensorOK == true, s.cal.phase == .done {
                    lid.course.step(dt, mode: lid.mode, kicks: kicks, altitude: s.altitude.value)
                }
                Painter(lid: lid, s: s).draw(&ctx, size)
            }
        }
        .ignoresSafeArea()
    }
}

struct Painter {
    let lid: Lid, s: Lid.Snap
    private let ink = Color.black, paper = Color.white, hot = Color(red: 1, green: 0.3, blue: 0.1)

    private func text(_ c: GraphicsContext, _ t: String, _ x: Double, _ y: Double, _ size: Double, _ col: Color, _ anchor: UnitPoint = .center) {
        c.draw(Text(t).font(.system(size: size, weight: .heavy).monospacedDigit()).foregroundStyle(col), at: CGPoint(x: x, y: y), anchor: anchor)
    }

    func draw(_ ctx: inout GraphicsContext, _ size: CGSize) {
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(paper))
        let k = min(size.width / Course.w, size.height / 982)
        ctx.translateBy(x: (size.width - Course.w * k) / 2, y: (size.height - 982 * k) / 2)
        ctx.scaleBy(x: k, y: k)
        let cx = Course.w / 2, cy = 491.0

        if lid.sensorOK == false {
            text(ctx, "No lid sensor found", cx, cy - 70, 84, ink)
            text(ctx, "This game needs a MacBook that can read its lid angle.", cx, cy + 20, 34, ink)
            text(ctx, "Press return to look again", cx, cy + 80, 34, hot)
            return
        }
        if s.cal.phase != .done { calibrate(ctx, cx, cy); return }

        let c = lid.course
        for g in c.gates {
            let col = g.hit ? hot : Color(white: 0.2), x = g.x - Course.gateW / 2
            let a = g.mid - Course.gap / 2, b = g.mid + Course.gap / 2
            ctx.fill(Path(CGRect(x: x, y: -60, width: Course.gateW, height: a + 60)), with: .color(col))
            ctx.fill(Path(CGRect(x: x, y: b, width: Course.gateW, height: Course.h - b)), with: .color(col))
        }
        ctx.fill(Path(CGRect(x: -400, y: Course.h, width: Course.w + 800, height: 8)), with: .color(ink))
        if !c.started { text(ctx, "Flap the lid to start", cx, 300, 72, ink) }

        // score + mode sit on white so the gates can't hide them
        panel(ctx, cx - 330, 24, 660, 96)
        text(ctx, "\(lid.mode.rawValue)   \(c.clean) clean   \(c.hits) hit", cx, 72, 44, ink)
        ctx.fill(Path(ellipseIn: CGRect(x: Course.x - Course.r, y: c.y - Course.r, width: Course.r * 2, height: Course.r * 2)),
                 with: .color(c.flash > 0 ? hot : Color(red: 0, green: 0.45, blue: 1)))
        if s.angle < Calibration.floor { panel(ctx, cx - 330, 140, 660, 80, hot); text(ctx, "Open up a bit", cx, 180, 48, paper) }
        if lid.readout {
            panel(ctx, cx - 560, 820, 1120, 146)
            text(ctx, "\(Int(s.angle))°", cx - 410, 893, 98, ink)
            text(ctx, "\(Int(s.flap.velocity))°/s", cx - 120, 868, 52, ink)
            text(ctx, "lid speed", cx - 120, 924, 28, ink)
            text(ctx, s.flap.count == 0 ? "–" : "\(Int(s.flap.strength * 100))%", cx + 150, 868, 52, ink)
            text(ctx, "last flap size", cx + 150, 924, 28, ink)
            text(ctx, "\(Int(s.flap.threshold))°/s", cx + 410, 868, 52, ink)
            text(ctx, "flap trigger  ( -  = )", cx + 410, 924, 28, ink)
        }
    }

    private func panel(_ c: GraphicsContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ fill: Color? = nil) {
        let p = Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: 20)
        c.fill(p, with: .color(fill ?? paper)); c.stroke(p, with: .color(ink), lineWidth: 5)
    }

    private func calibrate(_ c: GraphicsContext, _ cx: Double, _ cy: Double) {
        let open = s.cal.phase == .open
        text(c, open ? "Open the lid wide and hold" : "Now tilt it down low and hold", cx, 230, 76, ink)
        text(c, open ? "As far as feels comfy" : "Stop at \(Int(Calibration.floor))°, any lower can turn the screen off", cx, 310, 36, ink)
        text(c, "\(Int(s.angle))°", cx, cy + 20, 260, !open && s.angle < Calibration.floor ? hot : ink)
        let w = 700.0, r = CGRect(x: cx - w / 2, y: 690, width: w, height: 44)
        c.fill(Path(roundedRect: r, cornerRadius: 22), with: .color(Color(white: 0.85)))
        if s.cal.hold > 0.02 { c.fill(Path(roundedRect: CGRect(x: r.minX, y: r.minY, width: max(w * s.cal.hold, 44), height: 44), cornerRadius: 22), with: .color(hot)) }
        text(c, "Return = use last time's range", cx, 800, 32, ink)
    }
}

enum Shot {
    @MainActor static func run(_ path: String, _ pose: String) -> Bool {
        let l = Lid()
        let dips: (Double) -> Double = { t in 110 - 16 * pow(max(0, sin(t * 2 * .pi / 0.85)), 2) }
        switch pose {
        case "altitude": l.fake(.altitude, calibrated: true, seconds: 5) { 90 + 25 * sin($0) }
        case "open": l.fake(.flap, calibrated: false, seconds: 2.2) { _ in 130 }
        case "low": l.fake(.flap, calibrated: false, seconds: 5) { $0 < 3.5 ? 130 : 58 }
        case "start": l.fake(.flap, calibrated: true, seconds: 1) { _ in 110 }
        case "nosensor": l.fake(.flap, calibrated: false, sensor: false, seconds: 0) { _ in 0 }
        default: l.fake(.flap, calibrated: true, seconds: 5, dips)
        }
        let s = l.take().0
        let r = ImageRenderer(content: Canvas { c, z in Painter(lid: l, s: s).draw(&c, z) }.frame(width: 1512, height: 982))
        guard let cg = r.cgImage, let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else { return false }
        return (try? png.write(to: URL(fileURLWithPath: path))) != nil
    }
}

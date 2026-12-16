import SwiftUI
import AppKit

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
                lid.frame(clock.tick(tl.date))
                Painter(lid: lid).draw(&ctx, size)
            }
        }
        .ignoresSafeArea()
    }
}

private extension Color {
    init(hex: UInt32) { self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
}

private enum Ink {
    static let sky = Color(hex: 0x62C8F5), cloud = Color(hex: 0xE9F9FF), far = Color(hex: 0x8FDDB4), near = Color(hex: 0x55BF6A)
    static let line = Color(hex: 0x2A1B2E), white = Color.white, yellow = Color(hex: 0xFFD22E), red = Color(hex: 0xF0402F)
    static let pipe = Color(hex: 0x3FAE3A), pipeLit = Color(hex: 0x9BE564), pipeDark = Color(hex: 0x23752F)
    static let grass = Color(hex: 0x7ED348), grassDark = Color(hex: 0x4FA52E), dirt = Color(hex: 0xC98B4B), dirtDark = Color(hex: 0xA96E35)
    static let metal = Color(hex: 0xDDE3EA), metalDark = Color(hex: 0x9AA5B4), screen = Color(hex: 0x1D2A4A), glow = Color(hex: 0x7BE7FF)
    static let bird: [Character: Color] = ["K": line, "R": red, "D": Color(hex: 0xB8242A), "C": Color(hex: 0xFFE3B8), "E": white, "P": line,
                                           "Y": yellow, "O": Color(hex: 0xF29A1F)]
}

struct Painter {
    let lid: Lid
    private static let left = -300.0, right = World.w + 300, cx = World.w / 2   // paint past the edges for other screen shapes

    private func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Path { Path(CGRect(x: x, y: y, width: w, height: h)) }
    private func say(_ c: GraphicsContext, _ s: String, _ x: Double, _ y: Double, _ px: Double, _ col: Color = Ink.white) {
        let o = max(px * 0.6, 4)
        var t = c; t.translateBy(x: x, y: y)
        var sh = t; sh.translateBy(x: 0, y: o)
        sh.fill(Pixels.text(s, px, grow: o), with: .color(Ink.line), style: FillStyle(eoFill: false))
        t.fill(Pixels.text(s, px, grow: o), with: .color(Ink.line))
        t.fill(Pixels.text(s, px), with: .color(col))
    }

    func draw(_ ctx: inout GraphicsContext, _ size: CGSize) {
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Ink.sky))
        let k = min(size.width / World.w, size.height / 982)
        ctx.translateBy(x: (size.width - World.w * k) / 2, y: (size.height - 982 * k) / 2)
        ctx.scaleBy(x: k, y: k)
        let w = lid.world, cx = Painter.cx

        backdrop(ctx, w.scroll)
        for p in w.pipes { pipe(ctx, p) }
        ground(ctx, w.scroll)

        if lid.sensorOK == false {
            say(ctx, "NO LID SENSOR", cx, 270, 14)
            say(ctx, "THIS GAME NEEDS A MACBOOK", cx, 430, 6)
            say(ctx, "THAT CAN READ ITS LID ANGLE", cx, 500, 6)
            say(ctx, "PRESS RETURN TO LOOK AGAIN", cx, 620, 6, Ink.yellow)
            return
        }
        bird(ctx, w)
        if w.flash > 0 { ctx.fill(box(Painter.left, -200, 2200, 1400), with: .color(.white.opacity(w.flash * 0.8))) }

        if let f = lid.film { film(ctx, f, w) } else {
            switch w.phase {
            case .ready:
                say(ctx, "FLAPPY LID", cx, 150, 18, Ink.yellow)
                say(ctx, "FLAP THE LID TO START", cx, 620, 8)
            case .playing: say(ctx, "\(w.score)", cx, 110, 18)
            case .dead: over(ctx, w, 250)
            }
            if lid.readout {
                say(ctx, "\(Int(lid.angle))°", cx, 896, 13)
                say(ctx, "\(Int(lid.flap.velocity))°/S", cx - 400, 896, 6)
                say(ctx, "TRIGGER \(Int(lid.flap.threshold))", cx + 400, 896, 6)
            }
        }
        if w.phase != .dead, lid.angle < 50 { say(ctx, "OPEN UP A BIT", cx, 720, 9, Ink.yellow) }   // any lower can turn the screen off
    }

    private func over(_ c: GraphicsContext, _ w: World, _ y: Double) {
        let cx = Painter.cx, new = w.score > 0 && w.score == w.best
        say(c, new ? "NEW BEST" : "BONK", cx, y, 16, new ? Ink.yellow : Ink.white)
        c.fill(box(cx - 330, y + 100, 660, 190), with: .color(Ink.line))
        c.fill(box(cx - 320, y + 110, 640, 170), with: .color(Color(hex: 0xFFF0CF)))
        for (s, v, x) in [("SCORE", w.score, cx - 160), ("BEST", w.best, cx + 160)] {
            c.fill(Pixels.text(s, 5).offsetBy(dx: x, dy: y + 145), with: .color(Ink.dirtDark))
            c.fill(Pixels.text("\(v)", 12).offsetBy(dx: x, dy: y + 220), with: .color(Ink.line))
        }
        if w.deadFor > 0.7 || lid.film == nil { say(c, "FLAP TO TRY AGAIN", cx, y + 370, 7) }
    }

    private func film(_ c: GraphicsContext, _ f: Film, _ w: World) {
        let cx = Painter.cx, s = Film.stages[f.stage], n = "0\(f.stage + 1)/0\(Film.stages.count)"
        let nw = Pixels.width(n) * 8, tw = Pixels.width(s.title) * 14, x0 = cx - (nw + 60 + tw) / 2
        var t = c
        let pop = 1 + 0.14 * exp(-f.age / 0.07)
        t.translateBy(x: cx, y: 92); t.scaleBy(x: pop, y: pop); t.translateBy(x: -cx, y: 0)
        say(t, n, x0 + nw / 2, 0, 8); say(t, s.title, x0 + nw + 60 + tw / 2, 0, 14, Ink.yellow)
        if !s.line.isEmpty { say(c, s.line, cx, 200, 6) }
        if w.phase == .dead { over(c, w, 320) }

        // one dark slab so it reads from across the room
        c.fill(box(cx - 480, 812, 960, 112), with: .color(Ink.line))
        c.fill(Pixels.text("LID", 6).offsetBy(dx: cx - 400, dy: 868), with: .color(Ink.white))
        c.fill(Pixels.text("\(Int(lid.angle))°", 12, grow: 2).offsetBy(dx: cx - 160, dy: 868), with: .color(Ink.yellow))
        c.fill(Pixels.text("SCORE", 6).offsetBy(dx: cx + 170, dy: 868), with: .color(Ink.white))
        c.fill(Pixels.text("\(w.score)", 12, grow: 2).offsetBy(dx: cx + 360, dy: 868), with: .color(Ink.yellow))
        let bw = Pixels.width(Film.badge) * 4 + 40
        c.fill(box(cx - 480, 932, bw, 44), with: .color(Ink.white))
        c.fill(Pixels.text(Film.badge, 4).offsetBy(dx: cx - 480 + bw / 2, dy: 954), with: .color(Ink.line))
    }

    // MARK: world

    private func backdrop(_ c: GraphicsContext, _ scroll: Double) {
        var cl = Path()
        let span = 2400.0
        for (x, y, s) in [(100.0, 150.0, 1.3), (700, 260, 0.9), (1150, 110, 1.0), (1700, 220, 1.4), (2150, 330, 0.8)] {
            var q = (x - scroll * 0.08).truncatingRemainder(dividingBy: span)
            if q < 0 { q += span }
            q -= 400
            let u = 12.0 * s
            for (dx, dy, ww, hh) in [(0.0, 3.0, 16.0, 3.0), (2, 1, 11, 3), (4, -1, 5, 3)] { cl.addRect(CGRect(x: q + dx * u, y: y + dy * u, width: ww * u, height: hh * u)) }
        }
        c.fill(cl, with: .color(Ink.cloud), style: FillStyle(eoFill: false))
        hills(c, scroll * 0.18, 640, 70, Ink.far, 0.0052, 0.0117)
        hills(c, scroll * 0.35, 730, 45, Ink.near, 0.0079, 0.0171)
    }
    // stepped on purpose, so they look like pixels
    private func hills(_ c: GraphicsContext, _ off: Double, _ y: Double, _ amp: Double, _ col: Color, _ a: Double, _ b: Double) {
        let u = 24.0, i0 = (off / u).rounded(.down)
        var p = Path()
        for i in 0...90 {
            let n = i0 + Double(i), wx = n * u
            let h = ((sin(wx * a) + 0.5 * sin(wx * b + 1)) * amp / 12).rounded() * 12
            p.addRect(CGRect(x: Painter.left + wx - off, y: y - h, width: u + 0.5, height: World.floor - y + h))
        }
        c.fill(p, with: .color(col))
    }

    private func pipe(_ c: GraphicsContext, _ p: World.Pipe) {
        let x = p.x - World.pipeW / 2, w = World.pipeW, a = p.mid - p.gap / 2, b = p.mid + p.gap / 2, lip = 54.0
        func part(_ x: Double, _ y: Double, _ w: Double, _ h: Double) {
            c.fill(box(x, y, w, h), with: .color(Ink.line))
            c.fill(box(x + 6, y + 6, w - 12, h - 12), with: .color(Ink.pipe))
            c.fill(box(x + 18, y + 6, 18, h - 12), with: .color(Ink.pipeLit))
            c.fill(box(x + w - 30, y + 6, 24, h - 12), with: .color(Ink.pipeDark))
        }
        part(x + 8, -220, w - 16, a + 220 - lip + 6); part(x, a - lip, w, lip)
        part(x + 8, b + lip - 6, w - 16, World.floor - b - lip + 20); part(x, b, w, lip)
    }

    private func ground(_ c: GraphicsContext, _ scroll: Double) {
        let y = World.floor, l = Painter.left
        c.fill(box(l, y, 2200, 500), with: .color(Ink.dirt))
        c.fill(box(l, y, 2200, 36), with: .color(Ink.grass))
        var tuft = Path(), bits = Path()
        let u = 48.0, off = scroll.truncatingRemainder(dividingBy: u * 4)
        for i in 0..<48 {
            let x = l + Double(i) * u - off
            if i % 2 == 0 { tuft.addRect(CGRect(x: x, y: y + 24, width: u, height: 24)) }
            if i % 4 == 1 { bits.addRect(CGRect(x: x, y: y + 72, width: 36, height: 12)) }
            if i % 4 == 3 { bits.addRect(CGRect(x: x, y: y + 126, width: 24, height: 12)) }
        }
        c.fill(bits, with: .color(Ink.dirtDark))
        c.fill(box(l, y + 36, 2200, 8), with: .color(Ink.dirtDark))
        c.fill(tuft, with: .color(Ink.grassDark))
        c.fill(box(l, y, 2200, 6), with: .color(Ink.line))
    }

    // the wing's a tiny laptop, open exactly as far as the real one
    private func bird(_ ctx: GraphicsContext, _ w: World) {
        var c = ctx
        c.translateBy(x: World.x, y: w.y); c.rotate(by: .degrees(w.tilt)); c.scaleBy(x: 1.4, y: 1.4)
        for (ch, p) in w.phase == .dead ? Pixels.deadPaths : Pixels.birdPaths { c.fill(p, with: .color(Ink.bird[ch]!)) }
        Painter.wing(c, lid.angle)
    }
    static func wing(_ ctx: GraphicsContext, _ angle: Double) {
        var c = ctx
        c.translateBy(x: -10, y: 12)
        func slab(_ c: GraphicsContext, _ h: Double, _ col: Color) {
            c.fill(Path(CGRect(x: -46, y: -h / 2 - 5, width: 52, height: h + 10)), with: .color(Ink.line))
            c.fill(Path(CGRect(x: -41, y: -h / 2, width: 42, height: h)), with: .color(col))
        }
        var lidC = c
        lidC.rotate(by: .degrees(min(max(angle, 0), 180)))
        slab(lidC, 9, Ink.metal)
        lidC.fill(Path(CGRect(x: -37, y: -4.5, width: 32, height: 4)), with: .color(Ink.glow))
        slab(c, 9, Ink.metalDark)
    }
}

enum Shot {
    @MainActor static func make(_ pose: String) -> Lid {
        let l = Lid()
        l.pose(angle: 112)
        let pipes = [World.Pipe(x: 260, mid: 430, gap: 400, passed: true), .init(x: 880, mid: 330, gap: 390), .init(x: 1500, mid: 480, gap: 390)]
        switch pose {
        case "play": l.world.pose(score: 7, y: 380, tilt: -18, pipes: pipes); l.pose(angle: 84)
        case "dead": l.world.pose(score: 12, y: 769, tilt: 80, pipes: pipes, dead: true, best: 19)
        case "best": l.world.pose(score: 21, y: 769, tilt: 80, pipes: pipes, dead: true, best: 21)
        case "film1": l.film = Film(flaps: 0); l.film!.jump(0)
        case "film3": l.world.pose(score: 2, y: 420, tilt: -15, pipes: pipes); l.film = Film(flaps: 0); l.film!.jump(2); l.pose(angle: 96)
        case "film4": l.world.pose(score: 34, y: 300, tilt: 20, pipes: pipes); l.film = Film(flaps: 0); l.film!.jump(3); l.pose(angle: 124)
        case "nosensor": l.pose(angle: 0, sensor: false)
        default: break
        }
        return l
    }
    @MainActor static func run(_ path: String, _ pose: String) -> Bool {
        let l = make(pose)
        if pose == "ready" { _ = l.world.step(0.1, []) }
        let r = ImageRenderer(content: Canvas { c, z in Painter(lid: l).draw(&c, z) }.frame(width: 1512, height: 949))
        if pose == "play" {   // cpu render, so the real thing's only faster
            let t = Date(); for _ in 0..<100 {
                l.world.pose(score: 7, y: 380, tilt: .random(in: -20...20), pipes: l.world.pipes)
                r.content = Canvas { c, z in Painter(lid: l).draw(&c, z) }.frame(width: 1512, height: 949)
                _ = r.cgImage
            }
            print(String(format: "full frame %.2f ms", Date().timeIntervalSince(t) * 10))
        }
        guard let cg = r.cgImage, let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else { return false }
        return (try? png.write(to: URL(fileURLWithPath: path))) != nil
    }
}

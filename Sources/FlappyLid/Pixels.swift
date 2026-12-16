import SwiftUI

// our own sprites + letters, drawn as little squares and cached
enum Pixels {
    private static var cache: [String: Path] = [:]

    // chunky 5x7 letters, one number per row
    private static let font: [Character: [UInt8]] = [
        "A": [14,17,17,31,17,17,17], "B": [30,17,17,30,17,17,30], "C": [14,17,16,16,16,17,14], "D": [30,17,17,17,17,17,30],
        "E": [31,16,16,30,16,16,31], "F": [31,16,16,30,16,16,16], "G": [14,17,16,23,17,17,14], "H": [17,17,17,31,17,17,17],
        "I": [14,4,4,4,4,4,14], "J": [7,2,2,2,2,18,12], "K": [17,18,20,24,20,18,17], "L": [16,16,16,16,16,16,31],
        "M": [17,27,21,21,17,17,17], "N": [17,25,21,19,17,17,17], "O": [14,17,17,17,17,17,14], "P": [30,17,17,30,16,16,16],
        "Q": [14,17,17,17,21,18,13], "R": [30,17,17,30,20,18,17], "S": [15,16,16,14,1,1,30], "T": [31,4,4,4,4,4,4],
        "U": [17,17,17,17,17,17,14], "V": [17,17,17,17,17,10,4], "W": [17,17,17,21,21,27,17], "X": [17,17,10,4,10,17,17],
        "Y": [17,17,10,4,4,4,4], "Z": [31,1,2,4,8,16,31], "0": [14,17,17,17,17,17,14], "1": [4,12,4,4,4,4,14],
        "2": [14,17,1,6,8,16,31], "3": [30,1,1,14,1,1,30], "4": [2,6,10,18,31,2,2], "5": [31,16,30,1,1,17,14],
        "6": [6,8,16,30,17,17,14], "7": [31,1,2,4,8,8,8], "8": [14,17,17,14,17,17,14], "9": [14,17,17,15,1,2,12],
        ".": [0,0,0,0,0,12,12], "/": [1,1,2,4,8,16,16], "-": [0,0,0,31,0,0,0], "=": [0,0,31,0,31,0,0], "°": [12,18,18,12,0,0,0],
    ]
    static func width(_ s: String) -> Double { Double(s.count * 6 - 1) }

    // centered on 0,0. grow = how fat the outline is
    static func text(_ s: String, _ px: Double, grow: Double = 0) -> Path {
        let key = "\(s)|\(px)|\(grow)"
        if let p = cache[key] { return p }
        var p = Path()
        let x0 = -width(s) * px / 2, y0 = -3.5 * px
        for (i, ch) in s.enumerated() { for (r, bits) in (font[ch] ?? []).enumerated() { for b in 0..<5 where bits & (16 >> b) != 0 {
            p.addRect(CGRect(x: x0 + Double(i * 6 + b) * px - grow, y: y0 + Double(r) * px - grow, width: px + grow * 2, height: px + grow * 2))
        } } }
        if cache.count > 600 { cache.removeAll() }
        cache[key] = p
        return p
    }

    static let bird = [
        "....KKK..........",
        "...KRRKKKKKK.....",
        "....KKRRRRREEK...",
        "....KRRRRREEEEK..",
        "...KRRRRRREEPPK..",
        "KK.KRRRRRREEPPK..",
        "KRKRRRRRRRREEKKK.",
        "KRRRRRRRRRRRKYYYK",
        ".KDRRRRRRRRCKKKKK",
        "..KDRRRRRCCCKOOK.",
        "...KDDRRCCCCKKK..",
        "....KKDDCCKK.....",
        "......KKKK.......",
    ]
    // one path per colour
    static func sprite(_ rows: [String], _ px: Double) -> [(Character, Path)] {
        var out: [Character: Path] = [:]
        let w = Double(rows[0].count), h = Double(rows.count)
        for (y, row) in rows.enumerated() { for (x, c) in row.enumerated() where c != "." {
            // tiny overlap so there's no hairline gaps when it tilts
            out[c, default: Path()].addRect(CGRect(x: (Double(x) - w / 2) * px, y: (Double(y) - h / 2) * px, width: px + 0.4, height: px + 0.4))
        } }
        return out.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }
    static let birdPaths = sprite(bird, 6)
    static let deadPaths = sprite(bird.enumerated().map { i, r in   // eye squeezed shut
        i == 4 ? "...KRRRRRRKKKKK.." : i == 5 ? "KK.KRRRRRREEEEK.." : r }, 6)
}

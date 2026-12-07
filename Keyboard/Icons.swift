import UIKit

// MARK: - Icon SVG
// Icon vẽ từ path SVG (viewBox 24x24, nét 2, bo tròn đầu) rồi render thành UIImage dạng template
// → đổi màu bằng tintColor, nét sắc ở mọi độ phân giải, không cần asset hay SF Symbols.

enum IconName: String {
    case menu, keyboard, globe, shift, shiftFill, capsLock, backspace, enter
    case clipboard, star, copy, checkCircle, alertCircle
    case smile, omega, kaomoji, sticker, fontAa, translate, palette, sliders
    case close, swap, chevronDown, insert, append, clearCircle, recent, circle
    case send, sparkle, gif, image, search, pencil, refresh, trash, undo, chevronLeft, paste
}

enum Icon {
    private struct Spec {
        let paths: [String]
        var fill = false
    }

    private static var cache: [String: UIImage] = [:]

    /// Icon dạng template (tô màu bằng tintColor).
    static func image(_ name: IconName, size: CGFloat = 22) -> UIImage {
        let key = "\(name.rawValue)@\(size)"
        if let img = cache[key] { return img }
        guard let spec = specs[name] else { return UIImage() }

        let fmt = UIGraphicsImageRendererFormat.preferred()
        fmt.opaque = false
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: fmt)
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            let s = size / 24
            cg.scaleBy(x: s, y: s)
            cg.setStrokeColor(UIColor.black.cgColor)
            cg.setFillColor(UIColor.black.cgColor)
            cg.setLineWidth(2)
            cg.setLineCap(.round)
            cg.setLineJoin(.round)
            for d in spec.paths {
                cg.addPath(SVGPath.parse(d).cgPath)
                cg.drawPath(using: spec.fill ? .fillStroke : .stroke)
            }
        }.withRenderingMode(.alwaysTemplate)
        cache[key] = img
        return img
    }

    // MARK: Hàm dựng path
    private static func circle(_ cx: Double, _ cy: Double, _ r: Double) -> String {
        let k = r * 0.5523
        let xr = cx + r, xl = cx - r, yb = cy + r, yt = cy - r
        let kxr = cx + k, kxl = cx - k, kyb = cy + k, kyt = cy - k
        var d = "M \(xr) \(cy) "
        d += "C \(xr) \(kyb) \(kxr) \(yb) \(cx) \(yb) "
        d += "C \(kxl) \(yb) \(xl) \(kyb) \(xl) \(cy) "
        d += "C \(xl) \(kyt) \(kxl) \(yt) \(cx) \(yt) "
        d += "C \(kxr) \(yt) \(xr) \(kyt) \(xr) \(cy) Z"
        return d
    }

    private static func rrect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) -> String {
        let k = r * 0.4477
        let x1 = x + r, x2 = x + w - r, x3 = x + w, x2k = x + w - k, x1k = x + k
        let y1 = y + r, y2 = y + h - r, y3 = y + h, y2k = y + h - k, y1k = y + k
        var d = "M \(x1) \(y) H \(x2) "
        d += "C \(x2k) \(y) \(x3) \(y1k) \(x3) \(y1) "
        d += "V \(y2) C \(x3) \(y2k) \(x2k) \(y3) \(x2) \(y3) "
        d += "H \(x1) C \(x1k) \(y3) \(x) \(y2k) \(x) \(y2) "
        d += "V \(y1) C \(x) \(y1k) \(x1k) \(y) \(x1) \(y) Z"
        return d
    }

    private static func dot(_ x: Double, _ y: Double) -> String { "M \(x) \(y) H \(x + 0.1)" }

    // MARK: Bộ icon
    private static let specs: [IconName: Spec] = [
        .menu: Spec(paths: ["M 4 7 H 20", "M 4 12 H 20", "M 4 17 H 20"]),
        .keyboard: Spec(paths: [
            rrect(2.5, 5.5, 19, 13, 2.5),
            dot(6.5, 9.5), dot(10, 9.5), dot(13.5, 9.5), dot(17, 9.5),
            "M 8 14.5 H 16"
        ]),
        .globe: Spec(paths: [
            circle(12, 12, 9), "M 3 12 H 21",
            "M 12 3 C 8.5 7 8.5 17 12 21", "M 12 3 C 15.5 7 15.5 17 12 21"
        ]),
        .shift: Spec(paths: ["M 12 4 L 4.5 12 H 9 V 19 H 15 V 12 H 19.5 Z"]),
        .shiftFill: Spec(paths: ["M 12 4 L 4.5 12 H 9 V 19 H 15 V 12 H 19.5 Z"], fill: true),
        .capsLock: Spec(paths: ["M 12 3 L 4.5 11 H 9 V 16 H 15 V 11 H 19.5 Z", "M 9 20.5 H 15"], fill: true),
        .backspace: Spec(paths: [
            "M 9 5.5 H 19.5 C 20.6 5.5 21.5 6.4 21.5 7.5 V 16.5 C 21.5 17.6 20.6 18.5 19.5 18.5 H 9 L 2.5 12 Z",
            "M 12.5 9.5 L 17.5 14.5", "M 17.5 9.5 L 12.5 14.5"
        ]),
        .enter: Spec(paths: [
            "M 20 5 V 10.5 C 20 11.6 19.1 12.5 18 12.5 H 5",
            "M 9.5 8 L 5 12.5 L 9.5 17"
        ]),
        .clipboard: Spec(paths: [
            "M 8.5 5.5 H 7 C 5.9 5.5 5 6.4 5 7.5 V 19 C 5 20.1 5.9 21 7 21 H 17 C 18.1 21 19 20.1 19 19 V 7.5 C 19 6.4 18.1 5.5 17 5.5 H 15.5",
            rrect(8.5, 3, 7, 4, 1.2), "M 9 12 H 15", "M 9 16 H 13"
        ]),
        .star: Spec(paths: [
            "M 12 3 L 14.6 9 L 21 9.6 L 16.2 13.9 L 17.6 20.3 L 12 17 L 6.4 20.3 L 7.8 13.9 L 3 9.6 L 9.4 9 Z"
        ], fill: true),
        .copy: Spec(paths: [
            rrect(9, 9, 11.5, 11.5, 2),
            "M 15 9 V 6.5 C 15 5.4 14.1 4.5 13 4.5 H 6.5 C 5.4 4.5 4.5 5.4 4.5 6.5 V 13 C 4.5 14.1 5.4 15 6.5 15 H 9"
        ]),
        .checkCircle: Spec(paths: [circle(12, 12, 9), "M 8 12.5 L 11 15.5 L 16.5 9"]),
        .alertCircle: Spec(paths: [circle(12, 12, 9), "M 12 7.5 V 12.5", dot(12, 16)]),
        .smile: Spec(paths: [
            circle(12, 12, 9), "M 8.5 14 C 9.5 16.2 14.5 16.2 15.5 14", dot(9, 9.5), dot(15, 9.5)
        ]),
        .omega: Spec(paths: [
            "M 4 19 H 9 C 6 17 4.5 14.5 4.5 11.5 C 4.5 7.5 7.5 4.5 12 4.5 C 16.5 4.5 19.5 7.5 19.5 11.5 C 19.5 14.5 18 17 15 19 H 20"
        ]),
        .kaomoji: Spec(paths: [
            circle(12, 12, 9), "M 7.8 11 L 9.6 9 L 11.4 11", "M 12.6 11 L 14.4 9 L 16.2 11",
            "M 9 15 C 10.5 16.8 13.5 16.8 15 15"
        ]),
        .sticker: Spec(paths: [
            rrect(3.5, 3.5, 17, 17, 3), circle(9, 9, 1.4),
            "M 3.5 16 L 8.5 12 L 13 16 L 16 13.5 L 20.5 17"
        ]),
        .fontAa: Spec(paths: [
            "M 2.5 19 L 8 5 L 13.5 19", "M 4.5 14 H 11.5", circle(17.5, 15.5, 3), "M 20.5 12.5 V 19"
        ]),
        .translate: Spec(paths: [
            "M 4 6 H 14", "M 9 4 V 6", "M 6.5 6 C 7 10 9.5 13 13 14.5", "M 12 6 C 11.5 10 9 13.5 4.5 15.5",
            "M 13 20 L 17 10 L 21 20", "M 14.5 16.5 H 19.5"
        ]),
        .palette: Spec(paths: [
            "M 12 3 C 7 3 3 7 3 12 C 3 17 7 21 11 21 C 13 21 13.5 19.8 13.5 19 C 13.5 17.5 12.5 17.2 12.5 16 C 12.5 14.8 13.5 14 15 14 H 17.5 C 19.5 14 21 12.8 21 11 C 21 6.5 17 3 12 3 Z",
            dot(7.5, 11), dot(10, 7.5), dot(14.5, 7.5), dot(17.5, 10.5)
        ]),
        .sliders: Spec(paths: [
            "M 4 7 H 8", "M 12 7 H 20", circle(10, 7, 2),
            "M 4 12 H 13", "M 17 12 H 20", circle(15, 12, 2),
            "M 4 17 H 6", "M 10 17 H 20", circle(8, 17, 2)
        ]),
        .close: Spec(paths: ["M 6 6 L 18 18", "M 18 6 L 6 18"]),
        .swap: Spec(paths: [
            "M 5 8 H 19", "M 15.5 4.5 L 19 8 L 15.5 11.5",
            "M 19 16 H 5", "M 8.5 12.5 L 5 16 L 8.5 19.5"
        ]),
        .chevronDown: Spec(paths: ["M 6 9 L 12 15 L 18 9"]),
        .insert: Spec(paths: ["M 12 4 V 15", "M 7 10.5 L 12 15.5 L 17 10.5", "M 5 20 H 19"]),
        .append: Spec(paths: ["M 4 6 H 20", "M 4 11 H 14", "M 17.5 13 V 21", "M 13.5 17 H 21.5"]),
        .clearCircle: Spec(paths: [circle(12, 12, 9), "M 9.5 9.5 L 14.5 14.5", "M 14.5 9.5 L 9.5 14.5"]),
        .recent: Spec(paths: [circle(12, 12, 9), "M 12 7 V 12 L 15.5 14"]),
        .circle: Spec(paths: [circle(12, 12, 9)]),
        // --- Icon cho khung sticker / GIF ---
        .send: Spec(paths: ["M 21 3 L 10 14", "M 21 3 L 14.5 21 L 10 14 L 3 9.5 Z"]),
        .sparkle: Spec(paths: [
            "M 11 3.5 C 11.8 9 14 11.2 19.5 12 C 14 12.8 11.8 15 11 20.5 C 10.2 15 8 12.8 2.5 12 C 8 11.2 10.2 9 11 3.5 Z",
            "M 19 3 V 7", "M 17 5 H 21"
        ]),
        .gif: Spec(paths: [rrect(2.5, 5.5, 19, 13, 3.5), "M 10 9 L 15.5 12 L 10 15 Z"]),
        .image: Spec(paths: [
            rrect(3.5, 3.5, 17, 17, 3), circle(9, 9, 1.4),
            "M 3.5 16 L 8.5 12 L 13 16 L 16 13.5 L 20.5 17"
        ]),
        .search: Spec(paths: [circle(10.5, 10.5, 6.5), "M 15.5 15.5 L 20.5 20.5"]),
        .pencil: Spec(paths: [
            "M 4 20 L 5 15.5 L 16.5 4 C 17.3 3.2 18.7 3.2 19.5 4 L 20 4.5 C 20.8 5.3 20.8 6.7 20 7.5 L 8.5 19 Z",
            "M 14.5 6 L 18 9.5"
        ]),
        .refresh: Spec(paths: [
            "M 20 12 C 20 7.6 16.4 4 12 4 C 9.2 4 6.8 5.4 5.4 7.5", "M 4 4 V 8 H 8",
            "M 4 12 C 4 16.4 7.6 20 12 20 C 14.8 20 17.2 18.6 18.6 16.5", "M 20 20 V 16 H 16"
        ]),
        .trash: Spec(paths: [
            "M 4 7 H 20", "M 9 7 V 4.5 H 15 V 7", "M 6.5 7 L 7.5 20 H 16.5 L 17.5 7",
            "M 10 11 V 16", "M 14 11 V 16"
        ]),
        .undo: Spec(paths: ["M 9 7.5 L 4.5 12 L 9 16.5", "M 4.5 12 H 14.5 C 17.5 12 20 14.3 20 17.5"]),
        .chevronLeft: Spec(paths: ["M 15 6 L 9 12 L 15 18"]),
        .paste: Spec(paths: [
            "M 8.5 5.5 H 7 C 5.9 5.5 5 6.4 5 7.5 V 19 C 5 20.1 5.9 21 7 21 H 17 C 18.1 21 19 20.1 19 19 V 7.5 C 19 6.4 18.1 5.5 17 5.5 H 15.5",
            rrect(8.5, 3, 7, 4, 1.2), "M 12 11 V 17", "M 9.5 14.5 L 12 17 L 14.5 14.5"
        ])
    ]
}

// MARK: - Bộ đọc path SVG (M L H V C S Q Z, hoa & thường)
enum SVGPath {
    static func parse(_ d: String) -> UIBezierPath {
        let path = UIBezierPath()
        let s = Array(d)
        var i = 0
        var cmd: Character = "M"
        var cur = CGPoint.zero
        var start = CGPoint.zero
        var lastC2: CGPoint?

        func skip() {
            while i < s.count, s[i] == " " || s[i] == "," || s[i] == "\n" { i += 1 }
        }

        func num() -> CGFloat? {
            skip()
            var t = ""
            var seenDot = false
            if i < s.count, s[i] == "-" || s[i] == "+" { t.append(s[i]); i += 1 }
            while i < s.count {
                let c = s[i]
                if c >= "0" && c <= "9" { t.append(c); i += 1 }
                else if c == "." && !seenDot { seenDot = true; t.append(c); i += 1 }
                else { break }
            }
            guard let v = Double(t) else { return nil }
            return CGFloat(v)
        }

        while true {
            skip()
            if i >= s.count { break }
            if s[i].isLetter { cmd = s[i]; i += 1 }
            let rel = cmd.isLowercase
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: rel ? cur.x + x : x, y: rel ? cur.y + y : y)
            }

            switch cmd {
            case "M", "m":
                guard let x = num(), let y = num() else { return path }
                let p = pt(x, y)
                path.move(to: p); cur = p; start = p
                cmd = rel ? "l" : "L"
                lastC2 = nil
            case "L", "l":
                guard let x = num(), let y = num() else { return path }
                let p = pt(x, y)
                path.addLine(to: p); cur = p
                lastC2 = nil
            case "H", "h":
                guard let x = num() else { return path }
                let p = CGPoint(x: rel ? cur.x + x : x, y: cur.y)
                path.addLine(to: p); cur = p
                lastC2 = nil
            case "V", "v":
                guard let y = num() else { return path }
                let p = CGPoint(x: cur.x, y: rel ? cur.y + y : y)
                path.addLine(to: p); cur = p
                lastC2 = nil
            case "C", "c":
                guard let x1 = num(), let y1 = num(), let x2 = num(), let y2 = num(),
                      let x = num(), let y = num() else { return path }
                let c1 = pt(x1, y1), c2 = pt(x2, y2), e = pt(x, y)
                path.addCurve(to: e, controlPoint1: c1, controlPoint2: c2)
                lastC2 = c2; cur = e
            case "S", "s":
                guard let x2 = num(), let y2 = num(), let x = num(), let y = num() else { return path }
                let c1 = lastC2.map { CGPoint(x: 2 * cur.x - $0.x, y: 2 * cur.y - $0.y) } ?? cur
                let c2 = pt(x2, y2), e = pt(x, y)
                path.addCurve(to: e, controlPoint1: c1, controlPoint2: c2)
                lastC2 = c2; cur = e
            case "Q", "q":
                guard let x1 = num(), let y1 = num(), let x = num(), let y = num() else { return path }
                let e = pt(x, y)
                path.addQuadCurve(to: e, controlPoint: pt(x1, y1))
                cur = e
                lastC2 = nil
            case "Z", "z":
                path.close(); cur = start
                cmd = "M"
                lastC2 = nil
            default:
                return path
            }
        }
        return path
    }
}

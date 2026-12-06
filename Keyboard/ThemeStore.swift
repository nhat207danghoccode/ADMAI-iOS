import UIKit

/// Giao diện tùy chỉnh của bàn phím (màu nền, phím, chữ, viền, ảnh nền...).
/// Màu lưu dạng [r, g, b] trong khoảng 0...1.
struct KBTheme: Codable, Equatable {
    var bg: [Double]
    var key: [Double]
    var fn: [Double]          // phím chức năng (shift, xóa, 123...)
    var text: [Double]
    var accent: [Double]      // phím return, nhấn
    var border: [Double]
    var borderWidth: Double   // 0...4
    var corner: Double        // bo góc phím 0...20
    var keyAlpha: Double      // độ đặc của phím 0.15...1
    var dim: Double           // làm tối ảnh nền 0...0.8
    var hasImage: Bool

    static func hex(_ s: String) -> [Double] {
        var v: UInt64 = 0
        Scanner(string: String(s.dropFirst())).scanHexInt64(&v)
        return [Double((v >> 16) & 255) / 255, Double((v >> 8) & 255) / 255, Double(v & 255) / 255]
    }

    static func color(_ a: [Double], alpha: CGFloat = 1) -> UIColor {
        guard a.count >= 3 else { return .gray }
        return UIColor(red: CGFloat(a[0]), green: CGFloat(a[1]), blue: CGFloat(a[2]), alpha: alpha)
    }

    static func blend(_ a: [Double], _ b: [Double], _ t: Double) -> [Double] {
        guard a.count >= 3, b.count >= 3 else { return a }
        return (0..<3).map { a[$0] * (1 - t) + b[$0] * t }
    }

    static func make(bg: String, key: String, fn: String, text: String, accent: String,
                     border: String, bw: Double = 0, corner: Double = 10) -> KBTheme {
        KBTheme(bg: hex(bg), key: hex(key), fn: hex(fn), text: hex(text), accent: hex(accent),
                border: hex(border), borderWidth: bw, corner: corner, keyAlpha: 1, dim: 0.25, hasImage: false)
    }

    /// Mẫu có sẵn
    static let presets: [(name: String, theme: KBTheme)] = [
        ("Sáng", make(bg: "#D6DBE8", key: "#FFFFFF", fn: "#AEB8CC", text: "#111111", accent: "#2B7BFA", border: "#FFFFFF")),
        ("Tối", make(bg: "#171A21", key: "#4A4F5E", fn: "#2E333F", text: "#FFFFFF", accent: "#2B7BFA", border: "#000000")),
        ("Biển", make(bg: "#CFE8F7", key: "#FFFFFF", fn: "#8EC5E8", text: "#0B3954", accent: "#1E88E5", border: "#8EC5E8", bw: 1, corner: 12)),
        ("Hồng", make(bg: "#FFE4EC", key: "#FFFFFF", fn: "#FFB3C7", text: "#5A1630", accent: "#FF5C8A", border: "#FF9DB9", bw: 1.5, corner: 16)),
        ("Tím", make(bg: "#E6DDFB", key: "#FBF8FF", fn: "#BBA6F0", text: "#2E1B5C", accent: "#7C4DFF", border: "#BBA6F0", bw: 1, corner: 14)),
        ("Matcha", make(bg: "#DDEBD3", key: "#FAFFF5", fn: "#A9CC95", text: "#1E3A14", accent: "#4CAF50", border: "#A9CC95", bw: 1, corner: 12)),
        ("Hoàng hôn", make(bg: "#FFD9B8", key: "#FFF5EC", fn: "#FFA66B", text: "#5A2400", accent: "#F4511E", border: "#FFA66B", bw: 1, corner: 14)),
        ("Đen vàng", make(bg: "#0D0D0D", key: "#1F1F1F", fn: "#2B2B2B", text: "#F5C84B", accent: "#F5C84B", border: "#F5C84B", bw: 1, corner: 8)),
        ("Neon", make(bg: "#0B0B1A", key: "#15152E", fn: "#1D1D40", text: "#7DF9FF", accent: "#FF2E9A", border: "#7DF9FF", bw: 1.5, corner: 10)),
        ("Cà phê", make(bg: "#3B2A20", key: "#6B4A37", fn: "#4E372A", text: "#FFF1E3", accent: "#D9A066", border: "#8A6347", bw: 1, corner: 10))
    ]

    static let light = presets[0].theme
}

enum ThemeStore {
    private static let key = "customTheme"

    static var current: KBTheme? = load()
    private static var cachedImage: UIImage?
    private static var imageLoaded = false

    private static func load() -> KBTheme? {
        guard let d = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(KBTheme.self, from: d)
    }

    /// nil = dùng giao diện mặc định (tự đổi sáng/tối theo hệ thống)
    static func save(_ t: KBTheme?) {
        current = t
        if let t = t, let d = try? JSONEncoder().encode(t) {
            UserDefaults.standard.set(d, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    // MARK: Ảnh nền (lưu trong sandbox của bàn phím)
    private static var imageURL: URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("keyboard-bg.jpg")
    }

    static var image: UIImage? {
        if !imageLoaded {
            imageLoaded = true
            if let u = imageURL, let d = try? Data(contentsOf: u) { cachedImage = UIImage(data: d) }
        }
        return cachedImage
    }

    /// Thu nhỏ ảnh (tối đa 1000px) rồi lưu JPEG.
    @discardableResult
    static func setImage(_ img: UIImage) -> Bool {
        let maxSide: CGFloat = 1000
        let scale = min(1, maxSide / max(img.size.width, img.size.height))
        let size = CGSize(width: img.size.width * scale, height: img.size.height * scale)
        let fmt = UIGraphicsImageRendererFormat.preferred()
        fmt.scale = 1
        let small = UIGraphicsImageRenderer(size: size, format: fmt).image { _ in
            img.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let u = imageURL, let d = small.jpegData(compressionQuality: 0.85) else { return false }
        do { try d.write(to: u, options: .atomic) } catch { return false }
        cachedImage = small
        imageLoaded = true
        return true
    }

    static func removeImage() {
        if let u = imageURL { try? FileManager.default.removeItem(at: u) }
        cachedImage = nil
        imageLoaded = true
    }
}

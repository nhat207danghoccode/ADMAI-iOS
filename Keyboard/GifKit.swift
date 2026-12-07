import UIKit
import ImageIO

// MARK: - Kiểu chuyển động của sticker GIF
enum StickerAnim: Int, CaseIterable {
    case still, bounce, shake, pulse, swing, wave, pop

    var title: String {
        switch self {
        case .still: return "Tĩnh"
        case .bounce: return "Nảy"
        case .shake: return "Lắc"
        case .pulse: return "Đập"
        case .swing: return "Đưa"
        case .wave: return "Lượn"
        case .pop: return "Bung"
        }
    }

    var isAnimated: Bool { self != .still }

    /// Tư thế tại thời điểm t ∈ [0, 1): dịch ngang/dọc (tỉ lệ theo cạnh), góc xoay (rad), tỉ lệ.
    func pose(_ t: Double) -> (dx: CGFloat, dy: CGFloat, rot: CGFloat, scale: CGFloat) {
        let tau = 2 * Double.pi
        switch self {
        case .still:
            return (0, 0, 0, 1)
        case .bounce:
            let h = abs(sin(Double.pi * t))
            return (0, CGFloat(-0.11 * h), 0, CGFloat(1 - 0.05 * (1 - h)))
        case .shake:
            let s = sin(tau * t * 3)
            return (CGFloat(0.02 * s), 0, CGFloat(0.17 * s), 1)
        case .pulse:
            return (0, 0, 0, CGFloat(1 + 0.12 * sin(tau * t)))
        case .swing:
            return (0, 0, CGFloat(0.22 * sin(tau * t)), 1)
        case .wave:
            return (CGFloat(0.04 * cos(tau * t)), CGFloat(0.05 * sin(tau * t)), CGFloat(0.07 * sin(tau * t)), 1)
        case .pop:
            return (0, 0, 0, CGFloat(0.86 + 0.2 * abs(sin(tau * t))))
        }
    }
}

// MARK: - Lựa chọn hiện tại (dùng chung cho Tạo / Ảnh / Vẽ)
enum StickerMedia {
    case png(UIImage)
    case gif(Data)
}

enum StickerOptions {
    static var anim: StickerAnim = .bounce
    static var bgIndex = 6

    /// nil = trong suốt (ảnh Tĩnh) / trắng (GIF, vì GIF dễ bị vệt khi nền trong suốt)
    static let backgrounds: [UIColor?] = [
        nil,
        UIColor(red: 1.00, green: 0.80, blue: 0.87, alpha: 1),    // hồng
        UIColor(red: 1.00, green: 0.92, blue: 0.60, alpha: 1),    // vàng
        UIColor(red: 0.74, green: 0.94, blue: 0.82, alpha: 1),    // bạc hà
        UIColor(red: 0.74, green: 0.88, blue: 1.00, alpha: 1),    // xanh trời
        UIColor(red: 0.85, green: 0.80, blue: 1.00, alpha: 1),    // tím nhạt
        UIColor.white,
        UIColor(red: 0.12, green: 0.14, blue: 0.20, alpha: 1)     // đen
    ]

    static var background: UIColor? {
        bgIndex >= 0 && bgIndex < backgrounds.count ? backgrounds[bgIndex] : nil
    }

    /// Ảnh xem trước (GIF nhỏ tự chạy, hoặc ảnh tĩnh).
    static func preview(base: UIImage) -> UIImage? {
        if anim == .still {
            let frames = GifKit.frames(base: base, anim: .still, bg: background, side: 300, count: 1)
            return frames.first
        }
        let frames = GifKit.frames(base: base, anim: anim, bg: background ?? UIColor.white, side: 150, count: 12)
        return UIImage.animatedImage(with: frames, duration: Double(frames.count) * GifKit.delay)
    }

    /// Thành phẩm để gửi: GIF động, hoặc PNG nếu chọn Tĩnh.
    static func media(from base: UIImage) -> StickerMedia? {
        if anim == .still {
            let frames = GifKit.frames(base: base, anim: .still, bg: background, side: 512, count: 1)
            guard let img = frames.first else { return nil }
            return .png(img)
        }
        let frames = GifKit.frames(base: base, anim: anim, bg: background ?? UIColor.white, side: 320, count: 16)
        guard let data = GifKit.encode(frames, delay: GifKit.delay) else { return nil }
        return .gif(data)
    }
}

// MARK: - Dựng khung hình + mã hóa GIF (ImageIO)
enum GifKit {
    static let delay: Double = 0.07

    /// Ảnh nền (hoặc trong suốt nếu bg = nil) + hình `base` chuyển động theo `anim`.
    static func frames(base: UIImage, anim: StickerAnim, bg: UIColor?, side: CGFloat, count: Int) -> [UIImage] {
        let n = anim.isAnimated ? max(count, 2) : 1
        let fmt = UIGraphicsImageRendererFormat.preferred()
        fmt.scale = 1
        fmt.opaque = (bg != nil)
        let size = CGSize(width: side, height: side)
        let renderer = UIGraphicsImageRenderer(size: size, format: fmt)

        let box = side * 0.84
        let aspect = base.size.width / max(base.size.height, 1)
        var w = box, h = box
        if aspect > 1 { h = box / aspect } else { w = box * aspect }

        var out: [UIImage] = []
        for i in 0..<n {
            let t = Double(i) / Double(n)
            let p = anim.pose(t)
            out.append(renderer.image { ctx in
                let cg = ctx.cgContext
                if let bg = bg {
                    bg.setFill()
                    cg.fill(CGRect(origin: .zero, size: size))
                }
                cg.translateBy(x: side / 2 + p.dx * side, y: side / 2 + p.dy * side)
                cg.rotate(by: p.rot)
                cg.scaleBy(x: p.scale, y: p.scale)
                base.draw(in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
            })
        }
        return out
    }

    static func encode(_ frames: [UIImage], delay: Double) -> Data? {
        guard !frames.isEmpty else { return nil }
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data as CFMutableData, "com.compuserve.gif" as CFString,
                                                          frames.count, nil) else { return nil }
        let fileProps: [String: Any] = [
            kCGImagePropertyGIFDictionary as String: [kCGImagePropertyGIFLoopCount as String: 0]
        ]
        CGImageDestinationSetProperties(dest, fileProps as CFDictionary)
        let frameProps: [String: Any] = [
            kCGImagePropertyGIFDictionary as String: [kCGImagePropertyGIFDelayTime as String: delay]
        ]
        var added = 0
        for f in frames {
            if let cg = f.cgImage {
                CGImageDestinationAddImage(dest, cg, frameProps as CFDictionary)
                added += 1
            }
        }
        guard added > 0, CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }
}

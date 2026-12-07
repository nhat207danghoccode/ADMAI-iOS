import UIKit
import ImageIO
import Photos

// MARK: - Vẽ sticker từ chữ + emoji (ảnh PNG 512×512, nền trong suốt)
enum StickerArt {
    struct Style {
        let name: String
        let fill: UIColor?      // nil = chữ có viền (kiểu meme), không có khung
        let text: UIColor
        let border: UIColor
    }

    private static let ink = UIColor(red: 0.12, green: 0.14, blue: 0.20, alpha: 1)

    static let styles: [Style] = [
        Style(name: "Trắng", fill: .white, text: ink, border: ink),
        Style(name: "Vàng", fill: UIColor(red: 1.0, green: 0.85, blue: 0.30, alpha: 1), text: ink, border: ink),
        Style(name: "Hồng", fill: UIColor(red: 1.0, green: 0.72, blue: 0.82, alpha: 1), text: ink, border: ink),
        Style(name: "Xanh", fill: UIColor(red: 0.62, green: 0.84, blue: 1.0, alpha: 1), text: ink, border: ink),
        Style(name: "Đen", fill: ink, text: .white, border: .white),
        Style(name: "Viền", fill: nil, text: .white, border: ink)
    ]

    static func render(text: String, emoji: String, style: Style) -> UIImage {
        let size = CGSize(width: 512, height: 512)
        let fmt = UIGraphicsImageRendererFormat.preferred()
        fmt.scale = 1
        fmt.opaque = false
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return UIGraphicsImageRenderer(size: size, format: fmt).image { _ in
            let hasText = !clean.isEmpty
            let hasEmoji = !emoji.isEmpty
            if hasEmoji {
                let font = UIFont.systemFont(ofSize: hasText ? 230 : 400)
                let es = NSAttributedString(string: emoji, attributes: [.font: font])
                let sz = es.size()
                let top: CGFloat = hasText ? 10 : (size.height - sz.height) / 2
                es.draw(at: CGPoint(x: (size.width - sz.width) / 2, y: top))
            }
            guard hasText else { return }
            let area = hasEmoji ? CGRect(x: 24, y: 292, width: 464, height: 196)
                                : CGRect(x: 24, y: 24, width: 464, height: 464)
            drawText(clean, in: area, style: style)
        }
    }

    private static func fitFont(_ text: String, in size: CGSize, maxSize: CGFloat) -> UIFont {
        let para = NSMutableParagraphStyle()
        para.alignment = .center
        var s = maxSize
        while s > 24 {
            let font = UIFont.systemFont(ofSize: s, weight: .heavy)
            let r = (text as NSString).boundingRect(
                with: CGSize(width: size.width, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: [.font: font, .paragraphStyle: para], context: nil)
            if ceil(r.height) <= size.height { return font }
            s -= 4
        }
        return UIFont.systemFont(ofSize: 24, weight: .heavy)
    }

    private static func drawText(_ text: String, in area: CGRect, style: Style) {
        let para = NSMutableParagraphStyle()
        para.alignment = .center
        let inner = area.insetBy(dx: 24, dy: 14)
        let font = fitFont(text, in: inner.size, maxSize: 110)
        var attrs: [NSAttributedString.Key: Any] = [
            .font: font, .paragraphStyle: para, .foregroundColor: style.text
        ]
        let bound = (text as NSString).boundingRect(
            with: inner.size, options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attrs, context: nil)
        let textH = ceil(bound.height)

        if let fill = style.fill {
            let w = min(area.width, ceil(bound.width) + 48)
            let h = min(area.height, textH + 28)
            let rect = CGRect(x: area.midX - w / 2, y: area.midY - h / 2, width: w, height: h)
            let path = UIBezierPath(roundedRect: rect, cornerRadius: min(44, h / 2))
            fill.setFill()
            path.fill()
            style.border.setStroke()
            path.lineWidth = 8
            path.stroke()
            let textRect = CGRect(x: rect.minX + 24, y: rect.midY - textH / 2, width: rect.width - 48, height: textH)
            (text as NSString).draw(in: textRect, withAttributes: attrs)
        } else {
            attrs[.strokeColor] = style.border
            attrs[.strokeWidth] = -10
            let textRect = CGRect(x: inner.minX, y: area.midY - textH / 2, width: inner.width, height: textH)
            (text as NSString).draw(in: textRect, withAttributes: attrs)
        }
    }
}
// MARK: - Ảnh thư viện → sticker (bo góc, viền trắng)
extension StickerArt {
    static func photoSticker(_ img: UIImage) -> UIImage {
        let side: CGFloat = 512
        let fmt = UIGraphicsImageRendererFormat.preferred()
        fmt.scale = 1
        fmt.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: fmt).image { ctx in
            let box = CGRect(x: 16, y: 16, width: side - 32, height: side - 32)
            let r = min(box.width / max(img.size.width, 1), box.height / max(img.size.height, 1))
            let w = img.size.width * r
            let h = img.size.height * r
            let rect = CGRect(x: box.midX - w / 2, y: box.midY - h / 2, width: w, height: h)
            let radius = min(48, min(w, h) / 4)
            UIColor.white.setFill()
            UIBezierPath(roundedRect: rect, cornerRadius: radius).fill()
            let inner = rect.insetBy(dx: 10, dy: 10)
            ctx.cgContext.saveGState()
            UIBezierPath(roundedRect: inner, cornerRadius: max(radius - 8, 4)).addClip()
            img.draw(in: inner)
            ctx.cgContext.restoreGState()
        }
    }
}

// MARK: - GIF sticker trên mạng (GIPHY, nhãn dán nền trong suốt)
final class GifNet {
    static let shared = GifNet()
    /// Khóa công khai của GIPHY. Nếu bị giới hạn: đăng ký khóa miễn phí tại developers.giphy.com rồi thay vào đây.
    static let apiKey = "dc6zaTOxFJmzC"

    struct Item {
        let thumb: URL
        let gif: URL
    }

    private let session: URLSession
    private let thumbCache = NSCache<NSString, UIImage>()

    private init() {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 12
        session = URLSession(configuration: cfg)
        thumbCache.countLimit = 120
    }

    func search(_ query: String?, _ done: @escaping ([Item]?) -> Void) {
        let q = (query ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        var comps = URLComponents(string: "https://api.giphy.com/v1/stickers/" + (q.isEmpty ? "trending" : "search"))
        var items = [
            URLQueryItem(name: "api_key", value: GifNet.apiKey),
            URLQueryItem(name: "limit", value: "36"),
            URLQueryItem(name: "rating", value: "g")
        ]
        if !q.isEmpty {
            items.append(URLQueryItem(name: "q", value: q))
            items.append(URLQueryItem(name: "lang", value: "vi"))
        }
        comps?.queryItems = items
        guard let url = comps?.url else { done(nil); return }
        session.dataTask(with: url) { data, resp, _ in
            var result: [Item]?
            if let data = data, (resp as? HTTPURLResponse)?.statusCode == 200,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let arr = json["data"] as? [[String: Any]] {
                result = arr.compactMap { GifNet.parse($0) }
            }
            let out = result
            DispatchQueue.main.async { done(out) }
        }.resume()
    }

    private static func parse(_ d: [String: Any]) -> Item? {
        guard let images = d["images"] as? [String: Any] else { return nil }
        func pick(_ keys: [String]) -> URL? {
            for k in keys {
                if let o = images[k] as? [String: Any], let s = o["url"] as? String, let u = URL(string: s) { return u }
            }
            return nil
        }
        guard let gif = pick(["downsized", "fixed_height", "fixed_width", "original"]),
              let thumb = pick(["fixed_width_small_still", "fixed_width_still", "fixed_width_small", "fixed_width"])
        else { return nil }
        return Item(thumb: thumb, gif: gif)
    }

    /// Ảnh nhỏ (khung đầu) cho ô lưới.
    func thumb(_ url: URL, _ done: @escaping (UIImage?) -> Void) {
        let key = url.absoluteString as NSString
        if let i = thumbCache.object(forKey: key) { done(i); return }
        session.dataTask(with: url) { [weak self] data, _, _ in
            var img: UIImage?
            if let d = data { img = GifNet.firstFrame(d, maxPixel: 160) }
            if let i = img { self?.thumbCache.setObject(i, forKey: key) }
            let out = img
            DispatchQueue.main.async { done(out) }
        }.resume()
    }

    /// Tải nguyên file GIF (giữ chuyển động + nền trong suốt của GIPHY).
    func gifData(_ url: URL, _ done: @escaping (Data?) -> Void) {
        session.dataTask(with: url) { data, resp, _ in
            var ok: Data?
            if let d = data, !d.isEmpty, (resp as? HTTPURLResponse)?.statusCode == 200,
               let src = CGImageSourceCreateWithData(d as CFData, nil), CGImageSourceGetCount(src) > 0 {
                ok = d
            }
            let out = ok
            DispatchQueue.main.async { done(out) }
        }.resume()
    }

    private static func firstFrame(_ data: Data, maxPixel: CGFloat) -> UIImage? {
        let srcOpts: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let src = CGImageSourceCreateWithData(data as CFData, srcOpts as CFDictionary) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }
}

// MARK: - Nút dùng chung
fileprivate final class StudioButton: UIButton {
    var accent = false { didSet { restyle() } }
    var selectedLook = false { didSet { restyle() } }

    init(title: String, icon: IconName? = nil, accent: Bool = false, size: CGFloat = 14) {
        super.init(frame: .zero)
        self.accent = accent
        setTitle(title, for: .normal)
        titleLabel?.font = .systemFont(ofSize: size, weight: .semibold)
        titleLabel?.adjustsFontSizeToFitWidth = true
        titleLabel?.minimumScaleFactor = 0.7
        if let icon = icon {
            setImage(Icon.image(icon, size: 18), for: .normal)
            imageEdgeInsets = UIEdgeInsets(top: 0, left: -3, bottom: 0, right: 3)
            titleEdgeInsets = UIEdgeInsets(top: 0, left: 3, bottom: 0, right: -3)
        }
        layer.cornerRadius = 10
        layer.cornerCurve = .continuous
        restyle()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func restyle() {
        setTitleColor(accent ? .white : Theme.text, for: .normal)
        tintColor = accent ? .white : Theme.text
        if accent {
            backgroundColor = Theme.accent
        } else {
            backgroundColor = selectedLook ? Theme.accent.withAlphaComponent(0.35) : Theme.chip
        }
        layer.borderWidth = (selectedLook && !accent) ? 1.5 : 0
        layer.borderColor = Theme.accent.cgColor
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.6 : 1 }
    }
}

fileprivate func restyleButtons(in v: UIView) {
    for s in v.subviews {
        if let b = s as? StudioButton { b.restyle() }
        restyleButtons(in: s)
    }
}

fileprivate func makeHScroll(_ stack: UIStackView, height: CGFloat) -> UIScrollView {
    let scroll = UIScrollView()
    scroll.showsHorizontalScrollIndicator = false
    scroll.alwaysBounceHorizontal = true
    stack.axis = .horizontal
    stack.spacing = 6
    stack.translatesAutoresizingMaskIntoConstraints = false
    scroll.addSubview(stack)
    NSLayoutConstraint.activate([
        stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
        stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
        stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
        stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
        stack.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor)
    ])
    scroll.heightAnchor.constraint(equalToConstant: height).isActive = true
    return scroll
}

// MARK: - Khung chính: Tạo GIF · GIF mạng · Ảnh · Vẽ
final class StickerStudio: UIView {
    enum Mode: Int { case make, net, photo, draw }

    var onBack: (() -> Void)?
    /// Nhận GIF/PNG đã làm xong, trả về thông báo hiển thị (đã copy / cần Full Access...)
    var onSend: ((StickerMedia) -> String)?
    /// Chữ để làm sticker (chữ bôi đen hoặc dòng đang gõ)
    var onNeedText: (() -> String)?
    var hasAccess: () -> Bool = { true }

    private(set) var mode: Mode = .make

    private let content = UIView()
    private let makeView = MakeStickerView()
    private let netView = NetGifView()
    private let photoView = PhotoStickerView()
    private let drawView = DrawStickerView()
    private let backButton = UIButton(type: .custom)
    private var tabButtons: [StudioButton] = []
    private let toast = UILabel()
    private var toastWork: DispatchWorkItem?

    override init(frame: CGRect) {
        super.init(frame: frame)
        build()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        build()
    }

    private func build() {
        let column = UIStackView()
        column.axis = .vertical
        column.spacing = 5
        column.translatesAutoresizingMaskIntoConstraints = false
        addSubview(column)
        NSLayoutConstraint.activate([
            column.topAnchor.constraint(equalTo: topAnchor),
            column.bottomAnchor.constraint(equalTo: bottomAnchor),
            column.leadingAnchor.constraint(equalTo: leadingAnchor),
            column.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        content.clipsToBounds = true
        content.setContentHuggingPriority(.defaultLow, for: .vertical)
        column.addArrangedSubview(content)
        let pages: [UIView] = [makeView, netView, photoView, drawView]
        for v in pages {
            v.translatesAutoresizingMaskIntoConstraints = false
            v.isHidden = true
            content.addSubview(v)
            NSLayoutConstraint.activate([
                v.topAnchor.constraint(equalTo: content.topAnchor),
                v.bottomAnchor.constraint(equalTo: content.bottomAnchor),
                v.leadingAnchor.constraint(equalTo: content.leadingAnchor),
                v.trailingAnchor.constraint(equalTo: content.trailingAnchor)
            ])
        }

        // Thanh dưới: về bàn phím | Tạo | GIF | Ảnh | Vẽ (icon SVG)
        let bottom = UIStackView()
        bottom.axis = .horizontal
        bottom.spacing = 4
        bottom.heightAnchor.constraint(equalToConstant: 40).isActive = true

        backButton.setImage(Icon.image(.keyboard, size: 22), for: .normal)
        backButton.tintColor = Theme.text
        backButton.backgroundColor = Theme.function
        backButton.layer.cornerRadius = 9
        backButton.layer.cornerCurve = .continuous
        backButton.widthAnchor.constraint(equalToConstant: 50).isActive = true
        backButton.addAction(UIAction { [weak self] _ in self?.onBack?() }, for: .touchUpInside)
        bottom.addArrangedSubview(backButton)

        let tabs: [(String, IconName)] = [("Tạo", .sparkle), ("GIF", .gif), ("Ảnh", .image), ("Vẽ", .pencil)]
        for (i, t) in tabs.enumerated() {
            let b = StudioButton(title: t.0, icon: t.1, size: 14)
            b.addAction(UIAction { [weak self] _ in
                if let m = Mode(rawValue: i) { self?.setMode(m) }
            }, for: .touchUpInside)
            tabButtons.append(b)
            bottom.addArrangedSubview(b)
        }
        column.addArrangedSubview(bottom)

        // Thông báo nổi
        toast.translatesAutoresizingMaskIntoConstraints = false
        toast.font = .systemFont(ofSize: 13, weight: .semibold)
        toast.textColor = .white
        toast.textAlignment = .center
        toast.numberOfLines = 2
        toast.backgroundColor = UIColor.black.withAlphaComponent(0.78)
        toast.layer.cornerRadius = 12
        toast.layer.masksToBounds = true
        toast.isHidden = true
        addSubview(toast)
        NSLayoutConstraint.activate([
            toast.centerXAnchor.constraint(equalTo: centerXAnchor),
            toast.bottomAnchor.constraint(equalTo: bottom.topAnchor, constant: -8),
            toast.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, constant: -24)
        ])

        // Nối sự kiện
        makeView.onSend = { [weak self] m in self?.deliver(m) }
        makeView.onFlash = { [weak self] s in self?.flash(s) }
        makeView.onNeedText = { [weak self] in self?.onNeedText?() ?? "" }
        netView.onSend = { [weak self] m in self?.deliver(m) }
        netView.onFlash = { [weak self] s in self?.flash(s) }
        netView.hasAccess = { [weak self] in self?.hasAccess() ?? false }
        netView.onNeedText = { [weak self] in self?.onNeedText?() ?? "" }
        photoView.onSend = { [weak self] m in self?.deliver(m) }
        photoView.onFlash = { [weak self] s in self?.flash(s) }
        photoView.hasAccess = { [weak self] in self?.hasAccess() ?? false }
        drawView.onSend = { [weak self] m in self?.deliver(m) }
        drawView.onFlash = { [weak self] s in self?.flash(s) }
    }

    func setMode(_ m: Mode) {
        mode = m
        makeView.isHidden = (m != .make)
        netView.isHidden = (m != .net)
        photoView.isHidden = (m != .photo)
        drawView.isHidden = (m != .draw)
        for (i, b) in tabButtons.enumerated() { b.selectedLook = (i == m.rawValue) }
        switch m {
        case .make: makeView.refreshText(); makeView.syncOptions()
        case .net: netView.activate()
        case .photo: photoView.activate()
        case .draw: drawView.syncOptions()
        }
    }

    func recolor() {
        backButton.backgroundColor = Theme.function
        backButton.tintColor = Theme.text
        restyleButtons(in: self)
        netView.reload()
        makeView.refreshPreview()
    }

    private func deliver(_ media: StickerMedia) {
        flash(onSend?(media) ?? "")
    }

    private func flash(_ text: String) {
        guard !text.isEmpty else { return }
        toast.text = "  " + text + "  "
        toast.isHidden = false
        toastWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.toast.isHidden = true }
        toastWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4, execute: w)
    }
}

// MARK: - Hàng chọn chuyển động + màu nền (dùng chung cho Tạo / Ảnh / Vẽ)
fileprivate final class StickerOptionsView: UIView {
    var onChange: (() -> Void)?
    private let showBackground: Bool
    private var animButtons: [StudioButton] = []
    private var bgButtons: [UIButton] = []

    init(showBackground: Bool) {
        self.showBackground = showBackground
        super.init(frame: .zero)
        build()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func build() {
        let column = UIStackView()
        column.axis = .vertical
        column.spacing = 5
        column.translatesAutoresizingMaskIntoConstraints = false
        addSubview(column)
        NSLayoutConstraint.activate([
            column.topAnchor.constraint(equalTo: topAnchor),
            column.bottomAnchor.constraint(equalTo: bottomAnchor),
            column.leadingAnchor.constraint(equalTo: leadingAnchor),
            column.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        let animStack = UIStackView()
        let animScroll = makeHScroll(animStack, height: 30)
        for a in StickerAnim.allCases {
            let b = StudioButton(title: a.title, size: 13)
            b.widthAnchor.constraint(equalToConstant: 56).isActive = true
            b.addAction(UIAction { [weak self] _ in
                StickerOptions.anim = a
                self?.sync()
                self?.onChange?()
            }, for: .touchUpInside)
            animButtons.append(b)
            animStack.addArrangedSubview(b)
        }
        column.addArrangedSubview(animScroll)

        if showBackground {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 5
            row.distribution = .fillEqually
            row.heightAnchor.constraint(equalToConstant: 26).isActive = true
            for (i, c) in StickerOptions.backgrounds.enumerated() {
                let b = UIButton(type: .custom)
                b.backgroundColor = c ?? UIColor(white: 0.55, alpha: 1)
                if c == nil {
                    b.setImage(Icon.image(.close, size: 14), for: .normal)
                    b.tintColor = .white
                }
                b.layer.cornerRadius = 9
                b.layer.cornerCurve = .continuous
                b.addAction(UIAction { [weak self] _ in
                    StickerOptions.bgIndex = i
                    self?.sync()
                    self?.onChange?()
                }, for: .touchUpInside)
                bgButtons.append(b)
                row.addArrangedSubview(b)
            }
            column.addArrangedSubview(row)
        }
        sync()
    }

    /// Cập nhật dấu chọn theo trạng thái dùng chung.
    func sync() {
        for (i, b) in animButtons.enumerated() { b.selectedLook = (i == StickerOptions.anim.rawValue) }
        for (i, b) in bgButtons.enumerated() {
            b.layer.borderWidth = (i == StickerOptions.bgIndex) ? 3 : 0
            b.layer.borderColor = Theme.accent.cgColor
        }
    }
}

// MARK: - Khung soạn sticker: xem trước (tự chạy) bên trái, tùy chọn + nút Gửi bên phải
fileprivate class EditorBase: UIView {
    var onSend: ((StickerMedia) -> Void)?
    var onFlash: ((String) -> Void)?

    let preview = UIImageView()
    let column = UIStackView()
    fileprivate let options = StickerOptionsView(showBackground: true)
    let sendButton = StudioButton(title: "Gửi GIF", icon: .send, accent: true, size: 16)

    override init(frame: CGRect) {
        super.init(frame: frame)
        buildBase()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        buildBase()
    }

    private func buildBase() {
        preview.translatesAutoresizingMaskIntoConstraints = false
        preview.contentMode = .scaleAspectFit
        preview.backgroundColor = UIColor.dyn(UIColor(white: 0.93, alpha: 1), UIColor(white: 0.22, alpha: 1))
        preview.layer.cornerRadius = 12
        preview.layer.cornerCurve = .continuous
        preview.clipsToBounds = true
        addSubview(preview)

        column.axis = .vertical
        column.spacing = 6
        column.translatesAutoresizingMaskIntoConstraints = false
        addSubview(column)

        NSLayoutConstraint.activate([
            preview.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            preview.centerYAnchor.constraint(equalTo: centerYAnchor),
            preview.widthAnchor.constraint(equalToConstant: 140),
            preview.heightAnchor.constraint(equalToConstant: 140),
            column.leadingAnchor.constraint(equalTo: preview.trailingAnchor, constant: 10),
            column.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            column.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])

        options.translatesAutoresizingMaskIntoConstraints = false
        options.onChange = { [weak self] in self?.refreshPreview() }
        column.addArrangedSubview(options)

        sendButton.heightAnchor.constraint(equalToConstant: 40).isActive = true
        sendButton.addAction(UIAction { [weak self] _ in self?.sendTapped() }, for: .touchUpInside)
        column.addArrangedSubview(sendButton)
    }

    /// Hình gốc (nền trong suốt) để cho chuyển động. Lớp con ghi đè.
    func baseImage() -> UIImage? { nil }
    var emptyMessage: String { "Chưa có gì để gửi" }

    func refreshPreview() {
        sendButton.setTitle(StickerOptions.anim == .still ? "Gửi ảnh PNG" : "Gửi GIF", for: .normal)
        if let b = baseImage() {
            preview.image = StickerOptions.preview(base: b)
        } else {
            preview.image = nil
        }
    }

    func syncOptions() {
        options.sync()
        refreshPreview()
    }

    private func sendTapped() {
        guard let b = baseImage() else { onFlash?(emptyMessage); return }
        guard let media = StickerOptions.media(from: b) else { onFlash?("Không tạo được GIF"); return }
        onSend?(media)
    }
}

// MARK: - Tab "Tạo": chữ + emoji + kiểu khung + chuyển động → GIF
fileprivate final class MakeStickerView: EditorBase {
    var onNeedText: (() -> String)?

    private var text = ""
    private var emoji = "🥰"
    private var styleIndex = 0

    private let textLabel = UILabel()
    private var emojiButtons: [StudioButton] = []
    private var styleButtons: [UIButton] = []
    private let emojiChoices = ["🥰", "🐱", "🐶", "🐰", "🐻", "🐼", "🐥", "😂", "😭", "😡",
                                "🥳", "🙏", "❤️", "🔥", "💯", "🎉", "☕", "🌧️"]

    override init(frame: CGRect) {
        super.init(frame: frame)
        buildExtras()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        buildExtras()
    }

    override var emptyMessage: String { "Chọn emoji hoặc lấy chữ trước nhé" }

    override func baseImage() -> UIImage? {
        if text.isEmpty && emoji.isEmpty { return nil }
        return StickerArt.render(text: text, emoji: emoji, style: StickerArt.styles[styleIndex])
    }

    private func buildExtras() {
        // Hàng 1: chữ lấy từ ô chat + nút lấy lại
        let textRow = UIStackView()
        textRow.axis = .horizontal
        textRow.spacing = 6
        textRow.heightAnchor.constraint(equalToConstant: 34).isActive = true
        textLabel.font = .systemFont(ofSize: 13, weight: .medium)
        textLabel.numberOfLines = 2
        textLabel.lineBreakMode = .byTruncatingTail
        textRow.addArrangedSubview(textLabel)
        let refresh = StudioButton(title: "", icon: .refresh, size: 18)
        refresh.widthAnchor.constraint(equalToConstant: 44).isActive = true
        refresh.addAction(UIAction { [weak self] _ in self?.refreshText() }, for: .touchUpInside)
        textRow.addArrangedSubview(refresh)
        column.insertArrangedSubview(textRow, at: 0)

        // Hàng 2: emoji
        let emojiStack = UIStackView()
        let emojiScroll = makeHScroll(emojiStack, height: 40)
        let noEmoji = StudioButton(title: "∅", size: 18)
        noEmoji.widthAnchor.constraint(equalToConstant: 40).isActive = true
        noEmoji.addAction(UIAction { [weak self] _ in self?.pickEmoji("") }, for: .touchUpInside)
        emojiButtons.append(noEmoji)
        emojiStack.addArrangedSubview(noEmoji)
        for e in emojiChoices {
            let b = StudioButton(title: e, size: 22)
            b.widthAnchor.constraint(equalToConstant: 40).isActive = true
            b.addAction(UIAction { [weak self] _ in self?.pickEmoji(e) }, for: .touchUpInside)
            emojiButtons.append(b)
            emojiStack.addArrangedSubview(b)
        }
        column.insertArrangedSubview(emojiScroll, at: 1)

        // Hàng 3: kiểu khung chữ
        let styleRow = UIStackView()
        styleRow.axis = .horizontal
        styleRow.spacing = 6
        styleRow.distribution = .fillEqually
        styleRow.heightAnchor.constraint(equalToConstant: 28).isActive = true
        for (i, st) in StickerArt.styles.enumerated() {
            let b = UIButton(type: .custom)
            b.setTitle("A", for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 15, weight: .heavy)
            b.setTitleColor(st.fill == nil ? .white : st.text, for: .normal)
            b.backgroundColor = st.fill ?? UIColor(white: 0.45, alpha: 1)
            b.layer.cornerRadius = 10
            b.layer.cornerCurve = .continuous
            b.addAction(UIAction { [weak self] _ in self?.pickStyle(i) }, for: .touchUpInside)
            styleButtons.append(b)
            styleRow.addArrangedSubview(b)
        }
        column.insertArrangedSubview(styleRow, at: 2)

        updateSelection()
        refreshPreview()
    }

    func refreshText() {
        text = String((onNeedText?() ?? "").prefix(80))
        refreshPreview()
    }

    private func pickEmoji(_ e: String) {
        emoji = e
        updateSelection()
        refreshPreview()
    }

    private func pickStyle(_ i: Int) {
        styleIndex = i
        updateSelection()
        refreshPreview()
    }

    private func updateSelection() {
        for (i, b) in emojiButtons.enumerated() {
            let e = i == 0 ? "" : emojiChoices[i - 1]
            b.selectedLook = (e == emoji)
        }
        for (i, b) in styleButtons.enumerated() {
            b.layer.borderWidth = (i == styleIndex) ? 3 : 0
            b.layer.borderColor = Theme.accent.cgColor
        }
    }

    override func refreshPreview() {
        if text.isEmpty {
            textLabel.text = "Gõ chữ vào ô chat (hoặc bôi đen) rồi bấm ↻"
            textLabel.textColor = Theme.secondaryText
        } else {
            textLabel.text = text
            textLabel.textColor = Theme.text
        }
        super.refreshPreview()
    }
}

// MARK: - Tab "GIF": sticker GIF động từ mạng, bấm là copy ngay
fileprivate final class ThumbCell: UICollectionViewCell {
    private let iv = UIImageView()
    var key = ""

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.cornerRadius = 8
        iv.contentMode = .scaleAspectFit
        contentView.addSubview(iv)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(key: String) {
        self.key = key
        iv.image = nil
    }

    func setImage(_ img: UIImage) { iv.image = img }

    override var isHighlighted: Bool {
        didSet { contentView.backgroundColor = isHighlighted ? Theme.keyPressed : .clear }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        iv.frame = contentView.bounds.insetBy(dx: 4, dy: 4)
    }
}

fileprivate final class NetGifView: UIView, UICollectionViewDataSource, UICollectionViewDelegate {
    var onSend: ((StickerMedia) -> Void)?
    var onFlash: ((String) -> Void)?
    var hasAccess: () -> Bool = { true }
    var onNeedText: (() -> String)?

    // (tên hiện, từ khóa tìm; nil = đang hot) — index 0 là "theo chữ đang gõ"
    private let queries: [(String, String?)] = [
        ("Chữ gõ", nil), ("Hot", nil), ("Dễ thương", "cute"), ("Mèo", "cat"), ("Yêu", "love"),
        ("Haha", "laugh"), ("Buồn", "sad"), ("Chào", "hello"), ("Cảm ơn", "thank you"),
        ("OK", "ok"), ("Tức", "angry"), ("Ngủ", "sleep"), ("Chúc mừng", "congrats")
    ]
    private var selected = 1
    private var items: [GifNet.Item] = []
    private var queryButtons: [StudioButton] = []
    private var collection: UICollectionView!
    private let flow = UICollectionViewFlowLayout()
    private let status = UILabel()
    private var activated = false
    private var lastWidth: CGFloat = 0
    private var requestID = 0
    private var sending = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        build()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        build()
    }

    private func build() {
        let column = UIStackView()
        column.axis = .vertical
        column.spacing = 4
        column.translatesAutoresizingMaskIntoConstraints = false
        addSubview(column)
        NSLayoutConstraint.activate([
            column.topAnchor.constraint(equalTo: topAnchor),
            column.bottomAnchor.constraint(equalTo: bottomAnchor),
            column.leadingAnchor.constraint(equalTo: leadingAnchor),
            column.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        let stack = UIStackView()
        let scroll = makeHScroll(stack, height: 32)
        for (i, q) in queries.enumerated() {
            let b = StudioButton(title: q.0, icon: i == 0 ? .search : nil, size: 13)
            b.widthAnchor.constraint(equalToConstant: i == 0 ? 92 : 78).isActive = true
            b.addAction(UIAction { [weak self] _ in self?.pick(i) }, for: .touchUpInside)
            queryButtons.append(b)
            stack.addArrangedSubview(b)
        }
        column.addArrangedSubview(scroll)

        flow.minimumInteritemSpacing = 0
        flow.minimumLineSpacing = 0
        collection = UICollectionView(frame: .zero, collectionViewLayout: flow)
        collection.backgroundColor = .clear
        collection.dataSource = self
        collection.delegate = self
        collection.register(ThumbCell.self, forCellWithReuseIdentifier: "g")
        collection.showsVerticalScrollIndicator = false
        collection.delaysContentTouches = false
        collection.isPrefetchingEnabled = false
        column.addArrangedSubview(collection)

        status.translatesAutoresizingMaskIntoConstraints = false
        status.font = .systemFont(ofSize: 14, weight: .medium)
        status.textAlignment = .center
        status.numberOfLines = 3
        status.isHidden = true
        addSubview(status)
        NSLayoutConstraint.activate([
            status.centerXAnchor.constraint(equalTo: centerXAnchor),
            status.centerYAnchor.constraint(equalTo: centerYAnchor, constant: 16),
            status.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, constant: -32)
        ])
        updateSelection()
    }

    /// Mở lần đầu mới tải (không tốn mạng khi chưa dùng).
    func activate() {
        guard !activated else { return }
        activated = true
        load()
    }

    func reload() {
        updateSelection()
        if activated { collection.reloadData() }
    }

    private func pick(_ i: Int) {
        selected = i
        updateSelection()
        load()
    }

    private func updateSelection() {
        for (i, b) in queryButtons.enumerated() { b.selectedLook = (i == selected) }
        status.textColor = Theme.secondaryText
    }

    private func load() {
        guard hasAccess() else {
            items = []
            collection.reloadData()
            show("Cần bật Allow Full Access để tải GIF")
            return
        }
        var query: String?
        if selected == 0 {
            query = (onNeedText?() ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if query?.isEmpty ?? true {
                items = []
                collection.reloadData()
                show("Gõ chữ vào ô chat rồi bấm \"Chữ gõ\" để tìm GIF theo chữ đó")
                return
            }
        } else {
            query = queries[selected].1
        }
        requestID += 1
        let id = requestID
        show("Đang tải GIF…")
        GifNet.shared.search(query) { [weak self] result in
            guard let self = self, id == self.requestID else { return }
            self.collection.setContentOffset(.zero, animated: false)
            if let r = result, !r.isEmpty {
                self.items = r
                self.status.isHidden = true
            } else {
                self.items = []
                self.show(result == nil ? "Không tải được GIF, kiểm tra mạng" : "Không có GIF nào")
            }
            self.collection.reloadData()
        }
    }

    private func show(_ s: String) {
        status.text = s
        status.isHidden = false
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = collection.bounds.width
        if w > 0, w != lastWidth {
            lastWidth = w
            flow.itemSize = CGSize(width: floor(w / 4), height: 76)
            flow.invalidateLayout()
        }
    }

    // MARK: UICollectionView
    func collectionView(_ cv: UICollectionView, numberOfItemsInSection section: Int) -> Int { items.count }

    func collectionView(_ cv: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = cv.dequeueReusableCell(withReuseIdentifier: "g", for: indexPath) as! ThumbCell
        let item = items[indexPath.item]
        let key = item.thumb.absoluteString
        cell.show(key: key)
        GifNet.shared.thumb(item.thumb) { [weak cell] img in
            guard let cell = cell, cell.key == key, let img = img else { return }
            cell.setImage(img)
        }
        return cell
    }

    func collectionView(_ cv: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard indexPath.item < items.count, !sending else { return }
        guard hasAccess() else { onFlash?("Cần bật Allow Full Access để tải GIF"); return }
        sending = true
        onFlash?("Đang tải GIF…")
        GifNet.shared.gifData(items[indexPath.item].gif) { [weak self] data in
            guard let self = self else { return }
            self.sending = false
            if let d = data {
                self.onSend?(.gif(d))
            } else {
                self.onFlash?("Không tải được GIF này, thử cái khác")
            }
        }
    }
}

// MARK: - Tab "Ảnh": chọn ảnh từ thư viện (hoặc dán) → sticker GIF
fileprivate final class PhotoCell: UICollectionViewCell {
    private let iv = UIImageView()
    var assetID = ""

    override init(frame: CGRect) {
        super.init(frame: frame)
        iv.contentMode = .scaleAspectFill
        iv.clipsToBounds = true
        iv.layer.cornerRadius = 6
        contentView.addSubview(iv)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(id: String) {
        assetID = id
        iv.image = nil
        iv.backgroundColor = Theme.chip
    }

    func setImage(_ img: UIImage) { iv.image = img }

    override var isHighlighted: Bool {
        didSet { iv.alpha = isHighlighted ? 0.6 : 1 }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        iv.frame = contentView.bounds.insetBy(dx: 2, dy: 2)
    }
}

fileprivate final class PhotoGridView: UIView, UICollectionViewDataSource, UICollectionViewDelegate {
    var onPick: ((UIImage) -> Void)?
    var onFlash: ((String) -> Void)?
    var hasAccess: () -> Bool = { true }

    private var assets: PHFetchResult<PHAsset>?
    private let manager = PHImageManager.default()
    private var collection: UICollectionView!
    private let flow = UICollectionViewFlowLayout()
    private let status = UILabel()
    private var lastWidth: CGFloat = 0
    private var asked = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        build()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        build()
    }

    private func build() {
        let column = UIStackView()
        column.axis = .vertical
        column.spacing = 4
        column.translatesAutoresizingMaskIntoConstraints = false
        addSubview(column)
        NSLayoutConstraint.activate([
            column.topAnchor.constraint(equalTo: topAnchor),
            column.bottomAnchor.constraint(equalTo: bottomAnchor),
            column.leadingAnchor.constraint(equalTo: leadingAnchor),
            column.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        let head = UIStackView()
        head.axis = .horizontal
        head.spacing = 6
        head.distribution = .fillEqually
        head.heightAnchor.constraint(equalToConstant: 34).isActive = true
        let paste = StudioButton(title: "Dán ảnh đã copy", icon: .paste, size: 13)
        paste.addAction(UIAction { [weak self] _ in self?.pasteTapped() }, for: .touchUpInside)
        let reload = StudioButton(title: "Tải lại thư viện", icon: .refresh, size: 13)
        reload.addAction(UIAction { [weak self] _ in self?.activate() }, for: .touchUpInside)
        head.addArrangedSubview(paste)
        head.addArrangedSubview(reload)
        column.addArrangedSubview(head)

        flow.minimumInteritemSpacing = 0
        flow.minimumLineSpacing = 0
        collection = UICollectionView(frame: .zero, collectionViewLayout: flow)
        collection.backgroundColor = .clear
        collection.dataSource = self
        collection.delegate = self
        collection.register(PhotoCell.self, forCellWithReuseIdentifier: "p")
        collection.showsVerticalScrollIndicator = false
        collection.delaysContentTouches = false
        collection.isPrefetchingEnabled = false
        column.addArrangedSubview(collection)

        status.translatesAutoresizingMaskIntoConstraints = false
        status.font = .systemFont(ofSize: 14, weight: .medium)
        status.textAlignment = .center
        status.numberOfLines = 4
        status.isHidden = true
        addSubview(status)
        NSLayoutConstraint.activate([
            status.centerXAnchor.constraint(equalTo: centerXAnchor),
            status.centerYAnchor.constraint(equalTo: centerYAnchor, constant: 16),
            status.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, constant: -32)
        ])
    }

    private func show(_ s: String) {
        status.text = s
        status.textColor = Theme.secondaryText
        status.isHidden = false
    }

    /// Nạp ảnh gần đây trong thư viện (cần quyền Ảnh: cấp một lần trong app VN Keyboard).
    func activate() {
        switch PHPhotoLibrary.authorizationStatus(for: .readWrite) {
        case .authorized, .limited:
            fetch()
        case .notDetermined:
            if asked {
                show("Chưa có quyền Ảnh. Mở app VN Keyboard → bấm \"Cấp quyền Ảnh\", hoặc bấm \"Dán ảnh đã copy\".")
                return
            }
            asked = true
            show("Đang xin quyền Ảnh…")
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] _ in
                DispatchQueue.main.async { self?.activate() }
            }
        default:
            show("Chưa có quyền Ảnh. Vào Cài đặt → VN Keyboard → Ảnh → Tất cả ảnh, hoặc bấm \"Dán ảnh đã copy\".")
        }
    }

    private func fetch() {
        let opts = PHFetchOptions()
        opts.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        opts.fetchLimit = 150
        let result = PHAsset.fetchAssets(with: .image, options: opts)
        assets = result
        if result.count == 0 {
            show("Thư viện chưa có ảnh nào được cho phép")
        } else {
            status.isHidden = true
        }
        collection.reloadData()
        collection.setContentOffset(.zero, animated: false)
    }

    private func pasteTapped() {
        guard hasAccess() else { onFlash?("Cần bật Allow Full Access để dán ảnh"); return }
        guard let img = UIPasteboard.general.image else {
            onFlash?("Chưa có ảnh trong clipboard: hãy copy ảnh trước")
            return
        }
        onPick?(img)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = collection.bounds.width
        if w > 0, w != lastWidth {
            lastWidth = w
            let side = floor(w / 5)
            flow.itemSize = CGSize(width: side, height: side)
            flow.invalidateLayout()
        }
    }

    // MARK: UICollectionView
    func collectionView(_ cv: UICollectionView, numberOfItemsInSection section: Int) -> Int { assets?.count ?? 0 }

    func collectionView(_ cv: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = cv.dequeueReusableCell(withReuseIdentifier: "p", for: indexPath) as! PhotoCell
        guard let asset = assets?.object(at: indexPath.item) else { return cell }
        let id = asset.localIdentifier
        cell.show(id: id)
        let opt = PHImageRequestOptions()
        opt.deliveryMode = .opportunistic
        opt.resizeMode = .fast
        manager.requestImage(for: asset, targetSize: CGSize(width: 150, height: 150),
                             contentMode: .aspectFill, options: opt) { [weak cell] img, _ in
            guard let cell = cell, cell.assetID == id, let img = img else { return }
            cell.setImage(img)
        }
        return cell
    }

    func collectionView(_ cv: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard let asset = assets?.object(at: indexPath.item) else { return }
        let opt = PHImageRequestOptions()
        opt.deliveryMode = .highQualityFormat
        opt.resizeMode = .exact
        opt.isNetworkAccessAllowed = true
        onFlash?("Đang mở ảnh…")
        manager.requestImage(for: asset, targetSize: CGSize(width: 640, height: 640),
                             contentMode: .aspectFit, options: opt) { [weak self] img, _ in
            DispatchQueue.main.async {
                if let img = img {
                    self?.onPick?(img)
                } else {
                    self?.onFlash?("Không mở được ảnh này")
                }
            }
        }
    }
}

fileprivate final class PhotoEditor: EditorBase {
    var onBack: (() -> Void)?
    private var base: UIImage?

    var photo: UIImage? {
        didSet {
            base = photo.map { StickerArt.photoSticker($0) }
            refreshPreview()
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        buildExtras()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        buildExtras()
    }

    override var emptyMessage: String { "Chọn một ảnh trước nhé" }
    override func baseImage() -> UIImage? { base }

    private func buildExtras() {
        let back = StudioButton(title: "Chọn ảnh khác", icon: .chevronLeft, size: 13)
        back.heightAnchor.constraint(equalToConstant: 34).isActive = true
        back.addAction(UIAction { [weak self] _ in self?.onBack?() }, for: .touchUpInside)
        column.insertArrangedSubview(back, at: 0)
    }
}

fileprivate final class PhotoStickerView: UIView {
    var onSend: ((StickerMedia) -> Void)? { didSet { editor.onSend = onSend } }
    var onFlash: ((String) -> Void)? {
        didSet {
            editor.onFlash = onFlash
            grid.onFlash = onFlash
        }
    }
    var hasAccess: () -> Bool {
        get { grid.hasAccess }
        set { grid.hasAccess = newValue }
    }

    private let grid = PhotoGridView()
    private let editor = PhotoEditor()

    override init(frame: CGRect) {
        super.init(frame: frame)
        build()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        build()
    }

    private func build() {
        for v in [grid, editor] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
            NSLayoutConstraint.activate([
                v.topAnchor.constraint(equalTo: topAnchor),
                v.bottomAnchor.constraint(equalTo: bottomAnchor),
                v.leadingAnchor.constraint(equalTo: leadingAnchor),
                v.trailingAnchor.constraint(equalTo: trailingAnchor)
            ])
        }
        editor.isHidden = true
        grid.onPick = { [weak self] img in self?.showEditor(img) }
        editor.onBack = { [weak self] in self?.showGrid() }
    }

    private func showEditor(_ img: UIImage) {
        editor.photo = img
        grid.isHidden = true
        editor.isHidden = false
        editor.syncOptions()
    }

    private func showGrid() {
        editor.isHidden = true
        grid.isHidden = false
    }

    func activate() {
        if editor.isHidden {
            grid.activate()
        } else {
            editor.syncOptions()
        }
    }
}


// MARK: - Tab "Vẽ": vẽ bằng ngón tay, viền trắng kiểu sticker, gửi ảnh nền trong suốt
fileprivate final class CanvasView: UIView {
    struct Stroke {
        var points: [CGPoint]
        var color: UIColor
        var width: CGFloat
    }

    private(set) var strokes: [Stroke] = []
    var color: UIColor = .black
    var width: CGFloat = 8

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor.dyn(UIColor(white: 0.93, alpha: 1), UIColor(white: 0.22, alpha: 1))
        layer.cornerRadius = 12
        layer.cornerCurve = .continuous
        clipsToBounds = true
        isMultipleTouchEnabled = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func undo() {
        guard !strokes.isEmpty else { return }
        strokes.removeLast()
        setNeedsDisplay()
    }

    func clear() {
        strokes = []
        setNeedsDisplay()
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first else { return }
        strokes.append(Stroke(points: [t.location(in: self)], color: color, width: width))
        setNeedsDisplay()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first, !strokes.isEmpty else { return }
        let all = event?.coalescedTouches(for: t) ?? [t]
        strokes[strokes.count - 1].points.append(contentsOf: all.map { $0.location(in: self) })
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext() else { return }
        drawStrokes(in: cg)
    }

    func drawStrokes(in cg: CGContext) {
        cg.setLineCap(.round)
        cg.setLineJoin(.round)
        for pass in 0..<2 {                         // lượt 1: viền trắng, lượt 2: nét màu
            for s in strokes {
                guard let first = s.points.first else { continue }
                if pass == 0 {
                    cg.setStrokeColor(UIColor.white.cgColor)
                    cg.setLineWidth(s.width + 12)
                } else {
                    cg.setStrokeColor(s.color.cgColor)
                    cg.setLineWidth(s.width)
                }
                cg.beginPath()
                cg.move(to: first)
                if s.points.count == 1 { cg.addLine(to: first) }
                for p in s.points.dropFirst() { cg.addLine(to: p) }
                cg.strokePath()
            }
        }
    }

    /// Xuất 512×512, nền trong suốt, hình vẽ nằm giữa.
    func exportImage() -> UIImage? {
        var minX = CGFloat.greatestFiniteMagnitude, minY = CGFloat.greatestFiniteMagnitude
        var maxX = -CGFloat.greatestFiniteMagnitude, maxY = -CGFloat.greatestFiniteMagnitude
        var widest: CGFloat = 0
        for s in strokes {
            widest = max(widest, s.width)
            for p in s.points {
                minX = min(minX, p.x); maxX = max(maxX, p.x)
                minY = min(minY, p.y); maxY = max(maxY, p.y)
            }
        }
        guard minX <= maxX, minY <= maxY else { return nil }
        let pad = widest / 2 + 10
        let box = CGRect(x: minX - pad, y: minY - pad,
                         width: max(maxX - minX + 2 * pad, 1), height: max(maxY - minY + 2 * pad, 1))
        let side: CGFloat = 512
        let margin: CGFloat = 16
        let scale = min((side - 2 * margin) / box.width, (side - 2 * margin) / box.height, 3)
        let w = box.width * scale
        let h = box.height * scale
        let fmt = UIGraphicsImageRendererFormat.preferred()
        fmt.scale = 1
        fmt.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: fmt).image { ctx in
            let cg = ctx.cgContext
            cg.translateBy(x: (side - w) / 2, y: (side - h) / 2)
            cg.scaleBy(x: scale, y: scale)
            cg.translateBy(x: -box.minX, y: -box.minY)
            self.drawStrokes(in: cg)
        }
    }
}

fileprivate final class DrawStickerView: UIView {
    var onSend: ((StickerMedia) -> Void)?
    var onFlash: ((String) -> Void)?

    private let canvas = CanvasView()
    fileprivate let options = StickerOptionsView(showBackground: false)
    private var colorButtons: [UIButton] = []
    private var colorIndex = 0
    private var sizeIndex = 1
    private let sizes: [CGFloat] = [4, 8, 16]
    private let sizeTitles = ["·", "•", "●"]
    private let sizeButton = StudioButton(title: "•", size: 22)
    private let palette: [UIColor] = [
        UIColor(white: 0.08, alpha: 1),
        UIColor(red: 0.95, green: 0.26, blue: 0.21, alpha: 1),
        UIColor(red: 1.0, green: 0.60, blue: 0.0, alpha: 1),
        UIColor(red: 0.13, green: 0.50, blue: 1.0, alpha: 1),
        UIColor(red: 0.20, green: 0.75, blue: 0.35, alpha: 1),
        UIColor(red: 0.62, green: 0.30, blue: 0.90, alpha: 1)
    ]

    override init(frame: CGRect) {
        super.init(frame: frame)
        build()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        build()
    }

    private func build() {
        let column = UIStackView()
        column.axis = .vertical
        column.spacing = 5
        column.translatesAutoresizingMaskIntoConstraints = false
        addSubview(column)
        NSLayoutConstraint.activate([
            column.topAnchor.constraint(equalTo: topAnchor),
            column.bottomAnchor.constraint(equalTo: bottomAnchor),
            column.leadingAnchor.constraint(equalTo: leadingAnchor),
            column.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        // Hàng màu + cỡ nét
        let top = UIStackView()
        top.axis = .horizontal
        top.spacing = 6
        top.distribution = .fillEqually
        top.heightAnchor.constraint(equalToConstant: 32).isActive = true
        for (i, c) in palette.enumerated() {
            let b = UIButton(type: .custom)
            b.backgroundColor = c
            b.layer.cornerRadius = 12
            b.layer.cornerCurve = .continuous
            b.addAction(UIAction { [weak self] _ in self?.pickColor(i) }, for: .touchUpInside)
            colorButtons.append(b)
            top.addArrangedSubview(b)
        }
        sizeButton.addAction(UIAction { [weak self] _ in self?.cycleSize() }, for: .touchUpInside)
        top.addArrangedSubview(sizeButton)
        column.addArrangedSubview(top)

        // Vùng vẽ
        canvas.setContentHuggingPriority(.defaultLow, for: .vertical)
        column.addArrangedSubview(canvas)

        // Chuyển động của GIF
        options.translatesAutoresizingMaskIntoConstraints = false
        column.addArrangedSubview(options)

        // Hàng nút
        let actions = UIStackView()
        actions.axis = .horizontal
        actions.spacing = 6
        actions.distribution = .fillEqually
        actions.heightAnchor.constraint(equalToConstant: 38).isActive = true
        let undo = StudioButton(title: "Hoàn tác", icon: .undo, size: 14)
        undo.addAction(UIAction { [weak self] _ in self?.canvas.undo() }, for: .touchUpInside)
        let clear = StudioButton(title: "Xóa hết", icon: .trash, size: 14)
        clear.addAction(UIAction { [weak self] _ in self?.canvas.clear() }, for: .touchUpInside)
        let send = StudioButton(title: "Gửi", icon: .send, accent: true, size: 16)
        send.addAction(UIAction { [weak self] _ in self?.send() }, for: .touchUpInside)
        for b in [undo, clear, send] { actions.addArrangedSubview(b) }
        column.addArrangedSubview(actions)

        updateSelection()
    }

    func syncOptions() { options.sync() }

    private func pickColor(_ i: Int) {
        colorIndex = i
        canvas.color = palette[i]
        updateSelection()
    }

    private func cycleSize() {
        sizeIndex = (sizeIndex + 1) % sizes.count
        canvas.width = sizes[sizeIndex]
        sizeButton.setTitle(sizeTitles[sizeIndex], for: .normal)
    }

    private func updateSelection() {
        for (i, b) in colorButtons.enumerated() {
            b.layer.borderWidth = (i == colorIndex) ? 3 : 0
            b.layer.borderColor = Theme.accent.cgColor
        }
        canvas.color = palette[colorIndex]
        canvas.width = sizes[sizeIndex]
    }

    private func send() {
        guard let img = canvas.exportImage() else {
            onFlash?("Vẽ gì đó trước đã nhé")
            return
        }
        guard let media = StickerOptions.media(from: img) else {
            onFlash?("Không tạo được GIF")
            return
        }
        onSend?(media)
    }
}

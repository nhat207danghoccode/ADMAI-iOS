import UIKit
import ImageIO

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

// MARK: - Nguồn sticker trên mạng (không cần API key)
enum StickerSource: Int, CaseIterable {
    case noto, twemoji, openmoji, facebook

    var title: String {
        switch self {
        case .noto: return "Google"
        case .twemoji: return "Twitter"
        case .openmoji: return "OpenMoji"
        case .facebook: return "Facebook"
        }
    }

    /// Các địa chỉ ảnh có thể có (thử lần lượt cho tới khi tải được).
    func urls(for emoji: String) -> [URL] {
        let scalars = emoji.unicodeScalars.map { $0.value }
        let hasZWJ = scalars.contains(0x200D)
        let full = scalars.map { String($0, radix: 16) }
        let noVS = scalars.filter { $0 != 0xFE0F }.map { String($0, radix: 16) }
        var list: [String] = []

        switch self {
        case .noto:
            let a = full.joined(separator: "_")
            let b = noVS.joined(separator: "_")
            list = [
                "https://fonts.gstatic.com/s/e/notoemoji/latest/" + a + "/512.png",
                "https://fonts.gstatic.com/s/e/notoemoji/latest/" + b + "/512.png"
            ]
        case .twemoji:
            let name = (hasZWJ ? full : noVS).joined(separator: "-")
            list = [
                "https://cdn.jsdelivr.net/gh/jdecked/twemoji@latest/assets/72x72/" + name + ".png",
                "https://cdn.jsdelivr.net/gh/twitter/twemoji@latest/assets/72x72/" + name + ".png"
            ]
        case .openmoji:
            let a = full.map { $0.uppercased() }.joined(separator: "-")
            let b = noVS.map { $0.uppercased() }.joined(separator: "-")
            list = [
                "https://cdn.jsdelivr.net/gh/hfg-gmuend/openmoji@latest/color/618x618/" + a + ".png",
                "https://cdn.jsdelivr.net/gh/hfg-gmuend/openmoji@latest/color/618x618/" + b + ".png"
            ]
        case .facebook:
            if let enc = emoji.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) {
                list = ["https://emojicdn.elk.sh/" + enc + "?style=facebook"]
            }
        }
        var seen = Set<String>()
        return list.filter { seen.insert($0).inserted }.compactMap { URL(string: $0) }
    }
}

final class StickerNet {
    static let shared = StickerNet()
    private let session: URLSession
    private let cache = NSCache<NSString, UIImage>()

    private init() {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 10
        session = URLSession(configuration: cfg)
        cache.countLimit = 160
    }

    /// Tải ảnh đầu tiên trong danh sách địa chỉ mà server trả về ảnh hợp lệ.
    private func fetch(_ urls: [URL], _ done: @escaping (Data?) -> Void) {
        guard let url = urls.first else { done(nil); return }
        let rest = Array(urls.dropFirst())
        session.dataTask(with: url) { [weak self] data, resp, _ in
            let okStatus = (resp as? HTTPURLResponse)?.statusCode == 200
            if okStatus, let d = data, !d.isEmpty,
               let src = CGImageSourceCreateWithData(d as CFData, nil), CGImageSourceGetCount(src) > 0 {
                done(d)
            } else if let self = self {
                self.fetch(rest, done)
            } else {
                done(nil)
            }
        }.resume()
    }

    /// Ảnh nhỏ cho ô lưới (thu nhỏ ngay khi giải mã để tiết kiệm RAM của bàn phím).
    func thumb(_ source: StickerSource, _ emoji: String, _ done: @escaping (UIImage?) -> Void) {
        let key = NSString(string: String(source.rawValue) + "|" + emoji)
        if let img = cache.object(forKey: key) { done(img); return }
        fetch(source.urls(for: emoji)) { [weak self] data in
            var made: UIImage?
            if let d = data { made = StickerNet.downsample(d, maxPixel: 110) }
            if let i = made { self?.cache.setObject(i, forKey: key) }
            let result = made
            DispatchQueue.main.async { done(result) }
        }
    }

    /// Sticker đầy đủ 512×512 nền trong suốt.
    func sticker(_ source: StickerSource, _ emoji: String, _ done: @escaping (UIImage?) -> Void) {
        fetch(source.urls(for: emoji)) { data in
            var made: UIImage?
            if let d = data, let img = UIImage(data: d), img.size.width > 0, img.size.height > 0 {
                made = StickerNet.compose(img)
            }
            let result = made
            DispatchQueue.main.async { done(result) }
        }
    }

    private static func downsample(_ data: Data, maxPixel: CGFloat) -> UIImage? {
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

    private static func compose(_ img: UIImage) -> UIImage {
        let side: CGFloat = 512
        let fmt = UIGraphicsImageRendererFormat.preferred()
        fmt.scale = 1
        fmt.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: fmt).image { _ in
            let m: CGFloat = 20
            let box = CGRect(x: m, y: m, width: side - 2 * m, height: side - 2 * m)
            let r = min(box.width / img.size.width, box.height / img.size.height)
            let w = img.size.width * r
            let h = img.size.height * r
            img.draw(in: CGRect(x: box.midX - w / 2, y: box.midY - h / 2, width: w, height: h))
        }
    }
}

// MARK: - Nút dùng chung
fileprivate final class StudioButton: UIButton {
    var accent = false { didSet { restyle() } }
    var selectedLook = false { didSet { restyle() } }

    init(title: String, accent: Bool = false, size: CGFloat = 14) {
        super.init(frame: .zero)
        self.accent = accent
        setTitle(title, for: .normal)
        titleLabel?.font = .systemFont(ofSize: size, weight: .semibold)
        titleLabel?.adjustsFontSizeToFitWidth = true
        titleLabel?.minimumScaleFactor = 0.7
        layer.cornerRadius = 10
        layer.cornerCurve = .continuous
        restyle()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func restyle() {
        setTitleColor(accent ? .white : Theme.text, for: .normal)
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

// MARK: - Khung chính: Tạo · Mạng · Vẽ
final class StickerStudio: UIView {
    enum Mode: Int { case make, net, draw }

    var onBack: (() -> Void)?
    /// Nhận ảnh sticker, trả về thông báo hiển thị (đã copy / cần Full Access...)
    var onSend: ((UIImage) -> String)?
    /// Chữ để làm sticker (chữ bôi đen hoặc dòng đang gõ)
    var onNeedText: (() -> String)?
    var hasAccess: () -> Bool = { true }

    private(set) var mode: Mode = .make

    private let content = UIView()
    private let makeView = MakeStickerView()
    private let netView = NetStickerView()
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
        let pages: [UIView] = [makeView, netView, drawView]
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

        // Thanh dưới: về bàn phím | Tạo | Mạng | Vẽ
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

        let titles = ["✨ Tạo sticker", "🌐 Sticker mạng", "✏️ Vẽ"]
        for (i, t) in titles.enumerated() {
            let b = StudioButton(title: t, size: 14)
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
        makeView.onSend = { [weak self] img in self?.deliver(img) }
        makeView.onFlash = { [weak self] s in self?.flash(s) }
        makeView.onNeedText = { [weak self] in self?.onNeedText?() ?? "" }
        netView.onSend = { [weak self] img in self?.deliver(img) }
        netView.onFlash = { [weak self] s in self?.flash(s) }
        netView.hasAccess = { [weak self] in self?.hasAccess() ?? false }
        drawView.onSend = { [weak self] img in self?.deliver(img) }
        drawView.onFlash = { [weak self] s in self?.flash(s) }
    }

    func setMode(_ m: Mode) {
        mode = m
        makeView.isHidden = (m != .make)
        netView.isHidden = (m != .net)
        drawView.isHidden = (m != .draw)
        for (i, b) in tabButtons.enumerated() { b.selectedLook = (i == m.rawValue) }
        if m == .make { makeView.refreshText() }
        if m == .net { netView.activate() }
    }

    func recolor() {
        backButton.backgroundColor = Theme.function
        backButton.tintColor = Theme.text
        restyleButtons(in: self)
        netView.reload()
        makeView.refreshPreview()
    }

    private func deliver(_ image: UIImage) {
        flash(onSend?(image) ?? "")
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

// MARK: - Tab "Tạo sticker": chữ + emoji + màu
fileprivate final class MakeStickerView: UIView {
    var onSend: ((UIImage) -> Void)?
    var onFlash: ((String) -> Void)?
    var onNeedText: (() -> String)?

    private var text = ""
    private var emoji = "😀"
    private var styleIndex = 0

    private let preview = UIImageView()
    private let textLabel = UILabel()
    private var emojiButtons: [StudioButton] = []
    private var styleButtons: [UIButton] = []
    private let emojiChoices = ["😀", "😂", "🥰", "😎", "😭", "😡", "🤔", "🥳", "👍", "🙏",
                                "❤️", "🔥", "💯", "🎉", "😴", "🤝", "☕", "🌧️"]

    override init(frame: CGRect) {
        super.init(frame: frame)
        build()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        build()
    }

    private func build() {
        preview.translatesAutoresizingMaskIntoConstraints = false
        preview.contentMode = .scaleAspectFit
        preview.backgroundColor = UIColor.dyn(UIColor(white: 0.93, alpha: 1), UIColor(white: 0.22, alpha: 1))
        preview.layer.cornerRadius = 12
        preview.layer.cornerCurve = .continuous
        preview.clipsToBounds = true
        addSubview(preview)

        let column = UIStackView()
        column.axis = .vertical
        column.spacing = 6
        column.translatesAutoresizingMaskIntoConstraints = false
        addSubview(column)

        NSLayoutConstraint.activate([
            preview.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            preview.centerYAnchor.constraint(equalTo: centerYAnchor),
            preview.widthAnchor.constraint(equalToConstant: 150),
            preview.heightAnchor.constraint(equalToConstant: 150),
            column.leadingAnchor.constraint(equalTo: preview.trailingAnchor, constant: 10),
            column.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            column.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])

        // Hàng 1: chữ lấy từ ô chat + nút lấy lại
        let textRow = UIStackView()
        textRow.axis = .horizontal
        textRow.spacing = 6
        textRow.heightAnchor.constraint(equalToConstant: 34).isActive = true
        textLabel.font = .systemFont(ofSize: 13, weight: .medium)
        textLabel.numberOfLines = 2
        textLabel.lineBreakMode = .byTruncatingTail
        textRow.addArrangedSubview(textLabel)
        let refresh = StudioButton(title: "↻", size: 18)
        refresh.widthAnchor.constraint(equalToConstant: 44).isActive = true
        refresh.addAction(UIAction { [weak self] _ in self?.refreshText() }, for: .touchUpInside)
        textRow.addArrangedSubview(refresh)
        column.addArrangedSubview(textRow)

        // Hàng 2: emoji
        let emojiStack = UIStackView()
        let emojiScroll = makeHScroll(emojiStack, height: 40)
        let noEmoji = StudioButton(title: "∅", size: 18)
        noEmoji.widthAnchor.constraint(equalToConstant: 40).isActive = true
        noEmoji.addAction(UIAction { [weak self] _ in self?.pickEmoji("", at: 0) }, for: .touchUpInside)
        emojiButtons.append(noEmoji)
        emojiStack.addArrangedSubview(noEmoji)
        for (i, e) in emojiChoices.enumerated() {
            let b = StudioButton(title: e, size: 22)
            b.widthAnchor.constraint(equalToConstant: 40).isActive = true
            b.addAction(UIAction { [weak self] _ in self?.pickEmoji(e, at: i + 1) }, for: .touchUpInside)
            emojiButtons.append(b)
            emojiStack.addArrangedSubview(b)
        }
        column.addArrangedSubview(emojiScroll)

        // Hàng 3: màu / kiểu khung
        let styleRow = UIStackView()
        styleRow.axis = .horizontal
        styleRow.spacing = 6
        styleRow.distribution = .fillEqually
        styleRow.heightAnchor.constraint(equalToConstant: 30).isActive = true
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
        column.addArrangedSubview(styleRow)

        // Hàng 4: gửi
        let send = StudioButton(title: "📤 Gửi sticker", accent: true, size: 16)
        send.heightAnchor.constraint(equalToConstant: 40).isActive = true
        send.addAction(UIAction { [weak self] _ in self?.send() }, for: .touchUpInside)
        column.addArrangedSubview(send)

        updateSelection()
        refreshPreview()
    }

    func refreshText() {
        text = String((onNeedText?() ?? "").prefix(80))
        refreshPreview()
    }

    private func pickEmoji(_ e: String, at index: Int) {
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

    func refreshPreview() {
        if text.isEmpty {
            textLabel.text = "Gõ chữ vào ô chat (hoặc bôi đen) rồi bấm ↻"
            textLabel.textColor = Theme.secondaryText
        } else {
            textLabel.text = text
            textLabel.textColor = Theme.text
        }
        if text.isEmpty && emoji.isEmpty {
            preview.image = nil
        } else {
            preview.image = StickerArt.render(text: text, emoji: emoji, style: StickerArt.styles[styleIndex])
        }
    }

    private func send() {
        guard !(text.isEmpty && emoji.isEmpty) else {
            onFlash?("Chọn emoji hoặc lấy chữ trước nhé")
            return
        }
        onSend?(StickerArt.render(text: text, emoji: emoji, style: StickerArt.styles[styleIndex]))
    }
}

// MARK: - Tab "Sticker mạng": nhiều nguồn, tải về rồi copy
fileprivate final class ThumbCell: UICollectionViewCell {
    private let label = UILabel()
    private let iv = UIImageView()
    var key = ""

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.cornerRadius = 8
        label.textAlignment = .center
        label.font = .systemFont(ofSize: 28)
        iv.contentMode = .scaleAspectFit
        iv.isHidden = true
        contentView.addSubview(label)
        contentView.addSubview(iv)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(emoji: String, key: String) {
        self.key = key
        label.text = emoji
        label.isHidden = false
        iv.image = nil
        iv.isHidden = true
    }

    func setImage(_ img: UIImage) {
        iv.image = img
        iv.isHidden = false
        label.isHidden = true
    }

    override var isHighlighted: Bool {
        didSet { contentView.backgroundColor = isHighlighted ? Theme.keyPressed : .clear }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let b = contentView.bounds
        label.frame = b
        iv.frame = b.insetBy(dx: 4, dy: 4)
    }
}

fileprivate final class NetStickerView: UIView, UICollectionViewDataSource, UICollectionViewDelegate {
    var onSend: ((UIImage) -> Void)?
    var onFlash: ((String) -> Void)?
    var hasAccess: () -> Bool = { true }

    private var source = StickerSource.noto
    private var category = 0
    private var items: [String] = []
    private var sourceButtons: [StudioButton] = []
    private var catButtons: [UIButton] = []
    private var collection: UICollectionView!
    private let flow = UICollectionViewFlowLayout()
    private var activated = false
    private var lastWidth: CGFloat = 0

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

        // Hàng nguồn
        let sourceStack = UIStackView()
        let sourceScroll = makeHScroll(sourceStack, height: 30)
        for s in StickerSource.allCases {
            let b = StudioButton(title: s.title, size: 13)
            b.widthAnchor.constraint(equalToConstant: 84).isActive = true
            b.addAction(UIAction { [weak self] _ in self?.pickSource(s) }, for: .touchUpInside)
            sourceButtons.append(b)
            sourceStack.addArrangedSubview(b)
        }
        column.addArrangedSubview(sourceScroll)

        // Hàng nhóm emoji
        let catStack = UIStackView()
        let catScroll = makeHScroll(catStack, height: 32)
        catStack.spacing = 2
        for (i, c) in Library.emoji.enumerated() {
            let b = UIButton(type: .custom)
            b.setTitle(c.icon, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 20)
            b.layer.cornerRadius = 8
            b.widthAnchor.constraint(equalToConstant: 42).isActive = true
            b.addAction(UIAction { [weak self] _ in self?.pickCategory(i) }, for: .touchUpInside)
            catButtons.append(b)
            catStack.addArrangedSubview(b)
        }
        column.addArrangedSubview(catScroll)

        // Lưới
        flow.minimumInteritemSpacing = 0
        flow.minimumLineSpacing = 0
        collection = UICollectionView(frame: .zero, collectionViewLayout: flow)
        collection.backgroundColor = .clear
        collection.dataSource = self
        collection.delegate = self
        collection.register(ThumbCell.self, forCellWithReuseIdentifier: "t")
        collection.showsVerticalScrollIndicator = false
        collection.delaysContentTouches = false
        collection.isPrefetchingEnabled = false
        column.addArrangedSubview(collection)

        updateSelection()
    }

    /// Mở lần đầu mới nạp lưới (không tốn gì khi chưa dùng).
    func activate() {
        if !activated {
            activated = true
            items = Library.emoji.first?.items ?? []
            collection.reloadData()
        }
    }

    func reload() {
        updateSelection()
        if activated { collection.reloadData() }
    }

    private func pickSource(_ s: StickerSource) {
        guard s != source else { return }
        source = s
        updateSelection()
        collection.reloadData()
    }

    private func pickCategory(_ i: Int) {
        guard i < Library.emoji.count else { return }
        category = i
        items = Library.emoji[i].items
        updateSelection()
        collection.reloadData()
        collection.setContentOffset(.zero, animated: false)
    }

    private func updateSelection() {
        for (i, b) in sourceButtons.enumerated() {
            b.selectedLook = (StickerSource(rawValue: i) == source)
        }
        for (i, b) in catButtons.enumerated() {
            b.backgroundColor = (i == category) ? Theme.chip : .clear
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = collection.bounds.width
        if w > 0, w != lastWidth {
            lastWidth = w
            flow.itemSize = CGSize(width: floor(w / 6), height: 52)
            flow.invalidateLayout()
        }
    }

    // MARK: UICollectionView
    func collectionView(_ cv: UICollectionView, numberOfItemsInSection section: Int) -> Int { items.count }

    func collectionView(_ cv: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = cv.dequeueReusableCell(withReuseIdentifier: "t", for: indexPath) as! ThumbCell
        let e = items[indexPath.item]
        let src = source
        let key = String(src.rawValue) + "|" + e
        cell.show(emoji: e, key: key)
        if hasAccess() {
            StickerNet.shared.thumb(src, e) { [weak cell] img in
                guard let cell = cell, cell.key == key, let img = img else { return }
                cell.setImage(img)
            }
        }
        return cell
    }

    func collectionView(_ cv: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard indexPath.item < items.count else { return }
        guard hasAccess() else {
            onFlash?("Cần bật Allow Full Access để tải sticker")
            return
        }
        let e = items[indexPath.item]
        onFlash?("Đang tải…")
        StickerNet.shared.sticker(source, e) { [weak self] img in
            guard let self = self else { return }
            if let img = img {
                self.onSend?(img)
            } else {
                self.onFlash?("Không tải được, thử nguồn khác hoặc kiểm tra mạng")
            }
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
    var onSend: ((UIImage) -> Void)?
    var onFlash: ((String) -> Void)?

    private let canvas = CanvasView()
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
        top.heightAnchor.constraint(equalToConstant: 34).isActive = true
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

        // Hàng nút
        let actions = UIStackView()
        actions.axis = .horizontal
        actions.spacing = 6
        actions.distribution = .fillEqually
        actions.heightAnchor.constraint(equalToConstant: 38).isActive = true
        let undo = StudioButton(title: "↶ Hoàn tác", size: 14)
        undo.addAction(UIAction { [weak self] _ in self?.canvas.undo() }, for: .touchUpInside)
        let clear = StudioButton(title: "🗑 Xóa hết", size: 14)
        clear.addAction(UIAction { [weak self] _ in self?.canvas.clear() }, for: .touchUpInside)
        let send = StudioButton(title: "📤 Gửi", accent: true, size: 16)
        send.addAction(UIAction { [weak self] _ in self?.send() }, for: .touchUpInside)
        for b in [undo, clear, send] { actions.addArrangedSubview(b) }
        column.addArrangedSubview(actions)

        updateSelection()
    }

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
        onSend?(img)
    }
}

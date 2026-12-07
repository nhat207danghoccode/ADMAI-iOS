import UIKit

// MARK: - Theme
extension UIColor {
    static func dyn(_ light: UIColor, _ dark: UIColor) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? dark : light }
    }
}

/// Màu/kiểu của bàn phím. Mặc định tự đổi sáng/tối; nếu người dùng chỉnh (ThemeStore.current) thì dùng màu tùy chỉnh.
enum Theme {
    private static var c: KBTheme? { ThemeStore.current }
    private static func rgb(_ a: [Double], _ alpha: CGFloat = 1) -> UIColor { KBTheme.color(a, alpha: alpha) }
    private static var alpha: CGFloat { CGFloat(c?.keyAlpha ?? 1) }

    static var hasImage: Bool { (c?.hasImage ?? false) && ThemeStore.image != nil }
    static var dim: CGFloat { CGFloat(c?.dim ?? 0) }
    static var corner: CGFloat { CGFloat(c?.corner ?? 10) }
    static var borderWidth: CGFloat { CGFloat(c?.borderWidth ?? 0) }
    static var border: UIColor { c.map { rgb($0.border) } ?? .clear }

    static var background: UIColor {
        if let c = c { return rgb(c.bg) }
        return UIColor.dyn(UIColor(red: 0.84, green: 0.86, blue: 0.91, alpha: 1),
                           UIColor(red: 0.09, green: 0.10, blue: 0.13, alpha: 1))
    }
    static var key: UIColor {
        if let c = c { return rgb(c.key, alpha) }
        return UIColor.dyn(.white, UIColor(red: 0.29, green: 0.31, blue: 0.37, alpha: 1))
    }
    static var keyPressed: UIColor {
        if let c = c { return rgb(KBTheme.blend(c.key, c.text, 0.25), max(alpha, 0.85)) }
        return UIColor.dyn(UIColor(red: 0.80, green: 0.83, blue: 0.90, alpha: 1),
                           UIColor(red: 0.42, green: 0.45, blue: 0.53, alpha: 1))
    }
    static var function: UIColor {
        if let c = c { return rgb(c.fn, alpha) }
        return UIColor.dyn(UIColor(red: 0.68, green: 0.72, blue: 0.80, alpha: 1),
                           UIColor(red: 0.18, green: 0.20, blue: 0.25, alpha: 1))
    }
    static var functionPressed: UIColor {
        if let c = c { return rgb(KBTheme.blend(c.fn, c.text, 0.25), max(alpha, 0.85)) }
        return UIColor.dyn(UIColor(red: 0.58, green: 0.62, blue: 0.71, alpha: 1),
                           UIColor(red: 0.30, green: 0.33, blue: 0.40, alpha: 1))
    }
    static var accent: UIColor {
        if let c = c { return rgb(c.accent) }
        return UIColor(red: 0.17, green: 0.48, blue: 0.98, alpha: 1)
    }
    static var accentPressed: UIColor {
        if let c = c { return rgb(KBTheme.blend(c.accent, [0, 0, 0], 0.25)) }
        return UIColor(red: 0.10, green: 0.36, blue: 0.80, alpha: 1)
    }
    static var chip: UIColor {
        if let c = c { return rgb(c.key, min(1, alpha + 0.1)) }
        return UIColor.dyn(UIColor(white: 1, alpha: 0.85), UIColor(white: 1, alpha: 0.14))
    }
    static var text: UIColor { c.map { rgb($0.text) } ?? .label }
    static var secondaryText: UIColor { c.map { rgb($0.text, 0.65) } ?? .secondaryLabel }
    static let gold = UIColor(red: 1.0, green: 0.78, blue: 0.20, alpha: 1)
}

final class KeyboardViewController: UIInputViewController, UIGestureRecognizerDelegate {

    private struct Suggestion {
        var label: String
        var text: String
        var addSpace: Bool
        var icon: IconName?
        var onDelete: (() -> Void)?
        var action: (() -> Void)? = nil      // nếu có: chạm là chạy hành động này thay vì chèn chữ
    }

    private let normalHeight: CGFloat = 276
    private let translateHeight: CGFloat = 352     // ô dịch thay thanh gợi ý nên cao hơn
    private let studioHeight: CGFloat = 376        // khung tạo GIF / GIF mạng / ảnh / vẽ cần chỗ rộng hơn

    // MARK: State
    private var raw = ""          // phím thô đang gõ (Telex)
    private var displayed = ""    // chữ đang hiển thị trong ô nhập
    private var shift = false
    private var capsLock = false          // bấm shift 2 lần = Caps Lock
    private var numbers = false
    private var symbolPage = false        // trang ký hiệu thứ 2 (#+=)
    private var toast: (text: String, icon: IconName)?
    private var showingToast = false
    private var lastRawEmpty = true
    private var lastEdit = Date.distantPast
    private var lastShiftTap = Date.distantPast
    private var lastSpaceTap = Date.distantPast
    private var spaceStreak = 0           // số lần bấm cách liên tiếp (để gõ 2 lần = dấu chấm)
    private var shownShift: (Bool, Bool)? // trạng thái shift đang hiển thị trên phím
    private var translateActive = false   // đang gõ vào ô dịch thay vì ô chat
    private let haptic = UIImpactFeedbackGenerator(style: .light)

    // MARK: UI
    private let root = UIStackView()
    private let keysContainer = UIView()
    private let strip = SuggestionStrip()
    private var barView: UIView?                 // khung cắt của thanh trên cùng (2 trang, vuốt ngang để đổi)
    private let barTrack = UIView()              // dải 2 trang trượt bên trong barView
    private let strip2 = SuggestionStrip()       // trang 2: tính năng sticker / vẽ
    private var barPage = 0
    private var barDragging = false
    private var barSwitching = false          // cú vuốt hiện tại có đang đổi trang không
    private var barStartX: CGFloat = 0
    private var barStripOffset: CGFloat = 0
    private var barLockedStrip: SuggestionStrip?
    private var barPan: UIPanGestureRecognizer?
    private var langChip: ChipButton?
    private var clipChip: ChipButton?
    private var starChip: ChipButton?
    private var translateChip: ChipButton?
    private var toolsBackChip: ChipButton?
    private let bgImageView = UIImageView()
    private let dimView = UIView()
    private var heightConstraint: NSLayoutConstraint!
    private var panAccum: CGFloat = 0

    // Ba trang phím dựng lười (chỉ dựng khi cần), đổi trang chỉ ẩn/hiện
    private var pages: [KeysPage?] = [nil, nil, nil]
    private var letterKeys: [KeyButton] = []
    private var letterChars: [String] = []
    private var shiftKey: KeyButton?
    private var spaceKeys: [KeyButton] = []

    // Bảng emoji/phông/giao diện và ô dịch: chỉ tạo lần đầu mở → bàn phím hiện nhanh hơn
    private var panelCreated = false
    private var panelVisible = false
    private lazy var panel: PickerPanel = {
        panelCreated = true
        let p = PickerPanel()
        p.isHidden = true
        p.onInsert = { [weak self] text in self?.typeOther(text) }
        p.onPick = { [weak self] text in
            self?.typeOther(text)
            self?.hidePanel()
        }
        p.onSticker = { [weak self] sticker in self?.copySticker(sticker) }
        p.onFont = { [weak self] style in self?.applyFont(style) }
        p.onSettingChanged = { [weak self] _ in self?.settingsChanged() }
        p.onBack = { [weak self] in self?.hidePanel() }
        p.onTranslate = { [weak self] in self?.openTranslate() }
        p.onDeleteDown = { [weak self] in self?.deleteDown() }
        p.onDeleteUp = { [weak self] in self?.deleteUp() }
        p.themeView.onChange = { [weak self] t in
            ThemeStore.save(t)
            self?.applyTheme()
        }
        p.themeView.onPasteImage = { [weak self] in self?.pasteBackgroundImage() }
        p.themeView.onRemoveImage = { ThemeStore.removeImage() }
        root.addArrangedSubview(p)
        return p
    }()

    private var translateCreated = false
    private lazy var translateView: TranslateView = {
        translateCreated = true
        let t = TranslateView()
        t.isHidden = true
        t.heightAnchor.constraint(equalToConstant: 116).isActive = true
        t.onClose = { [weak self] in self?.closeTranslate() }
        t.onInsert = { [weak self] result, prefill in
            guard let self = self else { return }
            self.lastEdit = Date()
            if let p = prefill, p.kind == .line {
                for _ in p.text { self.textDocumentProxy.deleteBackward() }
            }
            self.textDocumentProxy.insertText(result)      // chữ bôi đen sẽ bị thay bằng bản dịch
            self.closeTranslate()
        }
        t.onAppend = { [weak self] original, result, prefill in
            guard let self = self else { return }
            self.lastEdit = Date()
            if let p = prefill, p.kind == .line {
                self.textDocumentProxy.insertText("\n" + result)
            } else {
                self.textDocumentProxy.insertText(original + "\n" + result)
            }
            self.closeTranslate()
        }
        t.onCopy = { [weak self] result in self?.copyText(result) }
        t.onPaste = { [weak self] in
            guard let self = self else { return nil }
            guard self.hasFullAccess else {
                self.notify("Cần bật Allow Full Access để dán", .alertCircle)
                return nil
            }
            return UIPasteboard.general.string
        }
        root.insertArrangedSubview(t, at: 1)      // ngay dưới vị trí thanh gợi ý
        return t
    }()

    // Khung tạo sticker / sticker mạng / vẽ: chỉ tạo lần đầu mở
    private var studioCreated = false
    private var studioVisible = false
    private lazy var studio: StickerStudio = {
        studioCreated = true
        let s = StickerStudio()
        s.isHidden = true
        s.onBack = { [weak self] in self?.hideStudio() }
        s.onSend = { [weak self] media in self?.copyStickerMedia(media) ?? "" }
        s.onNeedText = { [weak self] in self?.studioText() ?? "" }
        s.hasAccess = { [weak self] in self?.hasFullAccess ?? false }
        root.addArrangedSubview(s)
        return s
    }()

    private let letterRows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    private let numberRows = ["1234567890", "-/:;()₫&@\"", ".,?!'%+"]
    private let symbolRows = ["[]{}#%^*+=", "_\\|~<>€£¥•", ".,?!'…°"]

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.background

        // Ảnh nền + lớp làm tối nằm dưới cùng
        for v in [dimView, bgImageView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            v.isUserInteractionEnabled = false
            view.insertSubview(v, at: 0)
            NSLayoutConstraint.activate([
                v.topAnchor.constraint(equalTo: view.topAnchor),
                v.bottomAnchor.constraint(equalTo: view.bottomAnchor),
                v.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                v.trailingAnchor.constraint(equalTo: view.trailingAnchor)
            ])
        }
        bgImageView.contentMode = .scaleAspectFill
        bgImageView.clipsToBounds = true

        root.axis = .vertical
        root.spacing = 7
        root.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(root)
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: view.topAnchor, constant: 7),
            root.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -7),
            root.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
            root.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4)
        ])
        heightConstraint = view.heightAnchor.constraint(equalToConstant: normalHeight)
        heightConstraint.priority = UILayoutPriority(999)
        heightConstraint.isActive = true

        buildSuggestionBar()
        keysContainer.setContentHuggingPriority(.defaultLow, for: .vertical)
        root.addArrangedSubview(keysContainer)

        haptic.prepare()
        NotificationCenter.default.addObserver(self, selector: #selector(pasteboardChanged),
                                               name: UIPasteboard.changedNotification, object: nil)
        applyTheme()
        showPage()
        updateAutoShift()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        autoSaveClipboard()
        guard !translateActive else { return }
        // Bỏ qua thông báo do chính mình vừa chèn chữ (ngữ cảnh có thể chưa cập nhật kịp)
        if raw.isEmpty, Date().timeIntervalSince(lastEdit) > 0.4 { updateAutoShift() }
        guard Date().timeIntervalSince(lastEdit) > 0.4, !raw.isEmpty else { return }
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        if !before.hasSuffix(displayed) {
            // Ô chat (vd app web/React Native) có thể cập nhật ngữ cảnh trễ: nếu phần cuối ngữ cảnh chỉ là
            // phần đầu của chữ đang gõ thì coi như đang trễ, đừng bỏ bộ đệm (nếu bỏ sẽ ra "dêpsêk"...).
            let lagging = Date().timeIntervalSince(lastEdit) < 1.5 && displayed.count > 1 &&
                (1..<displayed.count).contains { before.hasSuffix(String(displayed.prefix($0))) }
            if lagging { return }
            raw = ""; displayed = ""
            updateSuggestions()
        }
    }

    // MARK: - Đầu ra: ô chat hoặc ô dịch
    private var ctxBefore: String {
        translateActive ? translateView.text : (textDocumentProxy.documentContextBeforeInput ?? "")
    }

    private func outInsert(_ s: String) {
        if translateActive { translateView.insert(s) } else { textDocumentProxy.insertText(s) }
    }

    private func outDelete() {
        if translateActive { translateView.deleteBackward() } else { textDocumentProxy.deleteBackward() }
    }

    /// Xóa `n` ký tự rồi chèn `s` (một lần cập nhật cho ô dịch).
    private func outEdit(delete n: Int, insert s: String) {
        if translateActive {
            translateView.edit(delete: n, insert: s)
            return
        }
        for _ in 0..<max(n, 0) { textDocumentProxy.deleteBackward() }
        if !s.isEmpty { textDocumentProxy.insertText(s) }
    }

    // MARK: - Thanh gợi ý
    private func buildSuggestionBar() {
        // Trang 1: 4 nút cố định + thanh gợi ý
        let bar = UIStackView()
        bar.axis = .horizontal
        bar.spacing = 6

        let lang = ChipButton()
        lang.onTap = { [weak self] in self?.toggleTelex() }
        let clip = ChipButton()
        clip.onTap = { [weak self] in self?.togglePanel(.clips) }
        let star = ChipButton()
        star.onTap = { [weak self] in self?.starTapped() }
        let tr = ChipButton()
        tr.onTap = { [weak self] in self?.openTranslate() }
        langChip = lang; clipChip = clip; starChip = star; translateChip = tr
        for b in [lang, clip, star, tr] {
            b.widthAnchor.constraint(equalToConstant: 44).isActive = true
            bar.addArrangedSubview(b)
        }
        configureFixedChips()

        strip.alwaysBounceHorizontal = false      // gợi ý ngắn thì không chiếm cú vuốt, để vuốt đổi trang
        strip.onDeleted = { [weak self] in self?.updateSuggestions() }
        bar.addArrangedSubview(strip)

        // Trang 2: tạo sticker / sticker mạng / vẽ
        let tools = UIStackView()
        tools.axis = .horizontal
        tools.spacing = 6
        let back = ChipButton()
        toolsBackChip = back
        back.onTap = { [weak self] in self?.setBarPage(0, animated: true) }
        back.widthAnchor.constraint(equalToConstant: 64).isActive = true
        tools.addArrangedSubview(back)
        strip2.alwaysBounceHorizontal = false
        tools.addArrangedSubview(strip2)
        configureToolsStrip()

        // Khung cắt + dải 2 trang
        let clipView = UIView()
        clipView.clipsToBounds = true
        clipView.heightAnchor.constraint(equalToConstant: 40).isActive = true
        barTrack.translatesAutoresizingMaskIntoConstraints = false
        bar.translatesAutoresizingMaskIntoConstraints = false
        tools.translatesAutoresizingMaskIntoConstraints = false
        clipView.addSubview(barTrack)
        barTrack.addSubview(bar)
        barTrack.addSubview(tools)
        NSLayoutConstraint.activate([
            barTrack.topAnchor.constraint(equalTo: clipView.topAnchor),
            barTrack.bottomAnchor.constraint(equalTo: clipView.bottomAnchor),
            barTrack.leadingAnchor.constraint(equalTo: clipView.leadingAnchor),
            barTrack.widthAnchor.constraint(equalTo: clipView.widthAnchor, multiplier: 2),
            bar.topAnchor.constraint(equalTo: barTrack.topAnchor),
            bar.bottomAnchor.constraint(equalTo: barTrack.bottomAnchor),
            bar.leadingAnchor.constraint(equalTo: barTrack.leadingAnchor),
            bar.widthAnchor.constraint(equalTo: clipView.widthAnchor),
            tools.topAnchor.constraint(equalTo: barTrack.topAnchor),
            tools.bottomAnchor.constraint(equalTo: barTrack.bottomAnchor),
            tools.leadingAnchor.constraint(equalTo: bar.trailingAnchor),
            tools.widthAnchor.constraint(equalTo: clipView.widthAnchor)
        ])

        // Vuốt ngang trên thanh để đổi trang (kéo nhẹ ~22pt hoặc vuốt nhanh là đổi)
        let pan = UIPanGestureRecognizer(target: self, action: #selector(barPanned(_:)))
        pan.delegate = self
        clipView.addGestureRecognizer(pan)
        barPan = pan

        root.insertArrangedSubview(clipView, at: 0)
        barView = clipView
    }

    private func configureToolsStrip() {
        let items: [(String, IconName, StickerStudio.Mode)] = [
            ("Tạo GIF", .sparkle, .make), ("GIF mạng", .gif, .net), ("Ảnh", .image, .photo), ("Vẽ", .pencil, .draw)
        ]
        let entries = items.map { item in
            SuggestionStrip.Entry(title: item.0, icon: item.1, tint: Theme.accent,
                                  onTap: { [weak self] in self?.showStudio(item.2) },
                                  onDelete: nil)
        }
        strip2.setEntries(entries, resetScroll: false)
    }

    // MARK: Đổi trang thanh trên cùng
    private func setBarPage(_ page: Int, animated: Bool) {
        barPage = page
        let w = barView?.bounds.width ?? 0
        let t = CGAffineTransform(translationX: page == 0 ? 0 : -w, y: 0)
        if animated {
            UIView.animate(withDuration: 0.2, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
                self.barTrack.transform = t
            }
        } else {
            barTrack.transform = t
        }
    }

    @objc private func barPanned(_ g: UIPanGestureRecognizer) {
        guard let clipView = barView else { return }
        let w = max(clipView.bounds.width, 1)
        let base: CGFloat = barPage == 0 ? 0 : -w
        switch g.state {
        case .began:
            // Thanh gợi ý đang dài (cuộn được): nó tự cuộn trước, chỉ đổi trang khi đã tới mép
            // và vẫn kéo tiếp. Chạm ở bất kỳ đâu trong thanh đều kéo được.
            let active = barPage == 0 ? strip : strip2
            // Trang 1 lúc chưa gõ chỉ có chip thông báo: không cần cuộn, luôn dành cho đổi trang
            let scrollable = (barPage != 0 || !raw.isEmpty) && active.contentSize.width > active.bounds.width + 1
            let vx = g.velocity(in: clipView).x
            let maxX = max(0, active.contentSize.width - active.bounds.width)
            if scrollable {
                let atStart = active.contentOffset.x <= 1
                let atEnd = active.contentOffset.x >= maxX - 1
                barSwitching = (vx < 0 && atEnd) || (vx > 0 && atStart)
            } else {
                barSwitching = true
            }
            barDragging = barSwitching
            barStartX = g.translation(in: clipView).x
            if barSwitching {
                // Đang đổi trang thì thanh gợi ý đứng yên (không cuộn chồng lên)
                barStripOffset = active.contentOffset.x
                barLockedStrip = active
                active.isScrollEnabled = false
            }
        case .changed:
            guard barSwitching else { return }
            let x = min(0, max(-w, base + (g.translation(in: clipView).x - barStartX)))
            barTrack.transform = CGAffineTransform(translationX: x, y: 0)
        case .ended:
            unlockBarStrip()
            guard barSwitching else { barDragging = false; return }
            barDragging = false
            let dx = g.translation(in: clipView).x - barStartX
            let vx = g.velocity(in: clipView).x
            var target = barPage
            if dx < -22 || vx < -250 { target = 1 } else if dx > 22 || vx > 250 { target = 0 }
            if target != barPage { tick() }
            setBarPage(target, animated: true)
        case .cancelled, .failed:
            unlockBarStrip()
            barDragging = false
            if barSwitching { setBarPage(barPage, animated: true) }
        default:
            break
        }
    }

    private func unlockBarStrip() {
        guard let s = barLockedStrip else { return }
        s.isScrollEnabled = true
        s.setContentOffset(CGPoint(x: barStripOffset, y: 0), animated: false)
        barLockedStrip = nil
    }

    /// Nhận cú vuốt hơi nghiêng ngang ở BẤT KỲ vị trí nào trong thanh (kể cả trên nút, trên thanh gợi ý).
    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        guard let p = g as? UIPanGestureRecognizer, p === barPan, let clipView = barView else { return true }
        let v = p.velocity(in: clipView)
        return abs(v.x) > abs(v.y)
    }

    /// Cho phép cú vuốt của thanh chạy song song với cuộn của thanh gợi ý (ai trúng thì làm, xem barPanned).
    func gestureRecognizer(_ g: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        guard let p = g as? UIPanGestureRecognizer, p === barPan else { return false }
        return other === strip.panGestureRecognizer || other === strip2.panGestureRecognizer
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard !barDragging, let clipView = barView else { return }
        let tx: CGFloat = barPage == 0 ? 0 : -clipView.bounds.width
        if barTrack.transform.tx != tx { barTrack.transform = CGAffineTransform(translationX: tx, y: 0) }
    }

    private func configureFixedChips() {
        langChip?.configure(title: Store.shared.flag("telex") ? "VI" : "EN", icon: nil, tint: Theme.accent)
        clipChip?.configure(title: "", icon: .clipboard, tint: Theme.accent)
        starChip?.configure(title: "", icon: .star, tint: Theme.gold)
        translateChip?.configure(title: "", icon: .translate, tint: Theme.accent)
        toolsBackChip?.configure(title: "‹ Về", icon: nil, tint: Theme.accent)
    }

    private func updateSuggestions() {
        guard !translateActive else { return }
        var items: [Suggestion] = []

        let hadToast = toast != nil
        if let t = toast {
            items.append(Suggestion(label: t.text, text: "", addSpace: false, icon: t.icon, onDelete: nil))
            toast = nil
        }
        showingToast = hadToast

        let store = Store.shared
        if raw.isEmpty {
            // Kho copy & từ khóa nằm trong khung riêng (nút clipboard / ngôi sao), không hiện ở thanh gợi ý nữa
            if items.isEmpty {
                let msg = hasFullAccess ? "VN Keyboard · Nhat2007" : "Bật Allow Full Access để tự lưu copy"
                items.append(Suggestion(label: msg, text: "", addSpace: false, icon: .keyboard, onDelete: nil))
                items.append(Suggestion(label: "GIF · Ảnh · Vẽ ›", text: "", addSpace: false, icon: .sparkle, onDelete: nil,
                                        action: { [weak self] in self?.setBarPage(1, animated: true) }))
            }
        } else {
            let key = raw.lowercased(), word = displayed.lowercased()
            items.append(Suggestion(label: displayed, text: displayed, addSpace: true, icon: nil, onDelete: nil))
            for (k, v) in store.sortedWords {
                let kl = k.lowercased()
                if kl.hasPrefix(key) || kl.hasPrefix(word) || v.lowercased().hasPrefix(word) {
                    items.append(Suggestion(label: v, text: v, addSpace: true, icon: .star,
                                            onDelete: { store.removeWord(k) }))
                    if items.count >= 12 { break }
                }
            }
        }

        let entries = items.map { it in
            SuggestionStrip.Entry(
                title: it.label, icon: it.icon,
                tint: it.icon == .star ? Theme.gold : Theme.accent,
                onTap: { [weak self] in
                    if let a = it.action { a(); return }
                    guard !it.text.isEmpty else { return }
                    self?.pick(it.text, addSpace: it.addSpace)
                },
                onDelete: it.onDelete)
        }
        let empty = raw.isEmpty
        strip.setEntries(entries, resetScroll: empty != lastRawEmpty)
        lastRawEmpty = empty
    }

    private func pick(_ text: String, addSpace: Bool) {
        lastEdit = Date()
        outEdit(delete: displayed.count, insert: text + (addSpace ? " " : ""))
        raw = ""; displayed = ""
        updateSuggestions()
    }

    /// Báo ngắn: trên thanh gợi ý (hoặc trong ô dịch nếu đang mở).
    private func notify(_ text: String, _ icon: IconName) {
        if translateActive {
            translateView.flash(text)
        } else {
            if barPage != 0 { setBarPage(0, animated: true) }     // thông báo hiện ở trang 1 của thanh
            toast = (text, icon)
            updateSuggestions()
        }
    }

    // MARK: Tự lưu clipboard
    private var lastClipCheck = Date.distantPast

    /// Mỗi khi clipboard đổi (copy ở bất kỳ app nào) thì tự lưu vào kho copy. Bỏ qua ô mật khẩu.
    @objc private func pasteboardChanged() { autoSaveClipboard(force: true) }

    private func autoSaveClipboard(force: Bool = false) {
        guard hasFullAccess, Store.shared.flag("autoClip") else { return }
        let now = Date()
        if !force, now.timeIntervalSince(lastClipCheck) < 0.5 { return }
        lastClipCheck = now
        let pb = UIPasteboard.general
        let count = pb.changeCount
        guard count != Store.shared.lastPasteboardCount else { return }
        Store.shared.lastPasteboardCount = count
        guard textDocumentProxy.isSecureTextEntry != true, pb.hasStrings, let s = pb.string else { return }
        guard !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, s.count <= 5000 else { return }
        Store.shared.addClip(s)
        if panelCreated, panelVisible { panel.clipsChanged() }
    }

    /// Bấm nút clipboard / ngôi sao: mở khung; bấm lại để đóng.
    private func togglePanel(_ mode: PickerPanel.Mode) {
        if panelVisible, panel.mode == mode { hidePanel() } else { showPanel(mode) }
    }

    private func starTapped() {
        let selected = (textDocumentProxy.selectedText ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if selected.isEmpty { togglePanel(.words) } else { saveSelection() }
    }

    private func saveSelection() {
        let text = (textDocumentProxy.selectedText ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            notify("Bôi đen chữ rồi bấm ngôi sao", .alertCircle); return
        }
        let key = Store.shortcut(for: text)
        var w = Store.shared.words
        w[key] = text
        Store.shared.words = w
        notify("Đã lưu: \(key)", .checkCircle)
        if panelCreated, panelVisible, panel.mode == .words { panel.refresh() }
    }

    // MARK: - Phím
    private func makeKey(_ style: KeyButton.Style = .normal, title: String? = nil, icon: IconName? = nil,
                         fontSize: CGFloat = 22) -> KeyButton {
        let k = KeyButton(style: style)
        k.set(title: title, fontSize: fontSize)
        k.set(icon: icon)
        return k
    }

    /// Phím gõ chữ: chạm xuống là nhận ngay (không chờ nhấc tay) như bàn phím hệ thống.
    private func pressKey(_ k: KeyButton, _ f: @escaping () -> Void) {
        k.onDown { [weak self] in
            self?.tick()
            f()
        }
    }

    private func tapKey(_ k: KeyButton, _ f: @escaping () -> Void) {
        k.onTap { [weak self] in
            self?.tick()
            f()
        }
    }

    private func pageIndex() -> Int { numbers ? (symbolPage ? 2 : 1) : 0 }

    /// Hiện đúng trang phím; trang chưa có thì dựng một lần rồi giữ lại.
    private func showPage() {
        let idx = pageIndex()
        if pages[idx] == nil {
            let p = idx == 0 ? buildLetterPage() : buildSymbolPage(symbols: idx == 2)
            p.translatesAutoresizingMaskIntoConstraints = false
            keysContainer.addSubview(p)
            NSLayoutConstraint.activate([
                p.topAnchor.constraint(equalTo: keysContainer.topAnchor),
                p.bottomAnchor.constraint(equalTo: keysContainer.bottomAnchor),
                p.leadingAnchor.constraint(equalTo: keysContainer.leadingAnchor),
                p.trailingAnchor.constraint(equalTo: keysContainer.trailingAnchor)
            ])
            pages[idx] = p
        }
        for (i, p) in pages.enumerated() { p?.isHidden = (i != idx) }
        if idx == 0 { updateShiftUI(force: true) }
    }

    private func buildLetterPage() -> KeysPage {
        let page = KeysPage()
        letterKeys = []
        letterChars = []
        var rows: [KeysPage.Row] = []
        for (i, r) in letterRows.enumerated() {
            var items: [KeysPage.Item] = []
            if i == 2 {
                let sh = makeKey(.function, icon: .shift)
                pressKey(sh) { [weak self] in self?.shiftTapped() }
                shiftKey = sh
                items.append(KeysPage.Item(view: sh, fixed: 46))
            }
            for ch in r {
                let s = String(ch)
                let k = makeKey(title: s)
                pressKey(k) { [weak self] in
                    guard let self = self else { return }
                    self.tapChar(self.shift ? s.uppercased() : s)
                }
                letterKeys.append(k)
                letterChars.append(s)
                items.append(KeysPage.Item(view: k))
            }
            if i == 2 { items.append(KeysPage.Item(view: makeDeleteKey(), fixed: 46)) }
            rows.append(KeysPage.Row(items: items, inset: i == 1 ? 16 : 0))
        }
        rows.append(makeBottomRow(numbersMode: false))
        page.setRows(rows)
        return page
    }

    private func buildSymbolPage(symbols: Bool) -> KeysPage {
        let page = KeysPage()
        var rows: [KeysPage.Row] = []
        let src = symbols ? symbolRows : numberRows
        for (i, r) in src.enumerated() {
            var items: [KeysPage.Item] = []
            if i == 2 {
                // Chuyển qua lại giữa trang số (123) và trang ký hiệu (#+=)
                let pg = makeKey(.function, title: symbols ? "123" : "#+=", fontSize: 15)
                tapKey(pg) { [weak self] in
                    guard let self = self else { return }
                    self.symbolPage.toggle()
                    self.showPage()
                }
                items.append(KeysPage.Item(view: pg, fixed: 46))
            }
            for ch in r {
                let s = String(ch)
                let k = makeKey(title: s)
                pressKey(k) { [weak self] in self?.tapChar(s) }
                items.append(KeysPage.Item(view: k))
            }
            if i == 2 { items.append(KeysPage.Item(view: makeDeleteKey(), fixed: 46)) }
            rows.append(KeysPage.Row(items: items))
        }
        rows.append(makeBottomRow(numbersMode: true))
        page.setRows(rows)
        return page
    }

    private func makeDeleteKey() -> KeyButton {
        // Xóa 1 lần khi chạm xuống, giữ lâu thì xóa liên tục
        let del = makeKey(.function, icon: .backspace)
        del.onDown { [weak self] in self?.deleteDown() }
        del.onUp { [weak self] in self?.deleteUp() }
        return del
    }

    private func makeBottomRow(numbersMode: Bool) -> KeysPage.Row {
        let mode = makeKey(.function, title: numbersMode ? "ABC" : "123", fontSize: 16)
        tapKey(mode) { [weak self] in
            guard let self = self else { return }
            self.commit()
            self.numbers.toggle()
            self.symbolPage = false
            self.showPage()
        }

        // Nút ba gạch: mở bảng Emoji / ký tự / sticker / phông / dịch / giao diện / cài đặt
        let menu = makeKey(.function, icon: .menu)
        tapKey(menu) { [weak self] in self?.showPanel(.emoji) }

        let globe = makeKey(.function, icon: .globe)
        globe.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)

        let space = makeKey(title: Store.shared.flag("telex") ? "Tiếng Việt" : "English", fontSize: 15)
        tapKey(space) { [weak self] in self?.spaceTapped() }
        // Vuốt ngang trên phím cách để dời con trỏ
        space.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(spacePan(_:))))
        spaceKeys.append(space)

        let comma = makeKey(title: ",", fontSize: 24)
        pressKey(comma) { [weak self] in self?.typeOther(",") }
        let dot = makeKey(title: ".", fontSize: 24)
        pressKey(dot) { [weak self] in self?.typeOther(".") }
        let ret = makeKey(.accent, icon: .enter)
        pressKey(ret) { [weak self] in self?.typeOther("\n") }

        return KeysPage.Row(items: [
            KeysPage.Item(view: mode, fixed: 42),
            KeysPage.Item(view: menu, fixed: 38),
            KeysPage.Item(view: globe, fixed: 38),
            KeysPage.Item(view: comma, fixed: 30),
            KeysPage.Item(view: space),
            KeysPage.Item(view: dot, fixed: 30),
            KeysPage.Item(view: ret, fixed: 56)
        ])
    }

    /// Áp lại màu/kiểu cho các phím đã dựng (không dựng lại).
    private func restyleKeys() {
        for p in pages {
            guard let p = p else { continue }
            for row in p.rows {
                for it in row.items { (it.view as? KeyButton)?.restyle() }
            }
        }
    }

    // MARK: Shift / Caps Lock / tự viết hoa
    private func shiftTapped() {
        let now = Date()
        if capsLock {
            capsLock = false; shift = false
        } else if shift && now.timeIntervalSince(lastShiftTap) < 0.35 {
            capsLock = true; shift = true            // bấm 2 lần nhanh = Caps Lock
        } else {
            shift.toggle()
        }
        lastShiftTap = now
        updateShiftUI()
    }

    /// Chỉ đổi chữ trên các phím (không dựng lại bàn phím) và chỉ khi trạng thái shift thật sự đổi.
    private func updateShiftUI(force: Bool = false) {
        if !force, let s = shownShift, s == (shift, capsLock) { return }
        shownShift = (shift, capsLock)
        guard pages[0] != nil else { return }
        for (k, ch) in zip(letterKeys, letterChars) {
            k.set(title: shift ? ch.uppercased() : ch)
        }
        shiftKey?.set(icon: capsLock ? .capsLock : (shift ? .shiftFill : .shift))
    }

    /// Tự bật Shift ở đầu ô nhập, sau ". " "! " "? " và sau xuống dòng.
    private func updateAutoShift(context: String? = nil) {
        guard Store.shared.flag("autoCap"), !numbers, !capsLock, raw.isEmpty, !shift else { return }
        let ctx = context ?? ctxBefore
        var want = false
        if ctx.isEmpty || ctx.hasSuffix("\n") {
            want = true
        } else if ctx.hasSuffix(" ") {
            let trimmed = ctx.trimmingCharacters(in: CharacterSet(charactersIn: " "))
            if let last = trimmed.last, ".!?".contains(last) { want = true }
        }
        if want { shift = true; updateShiftUI() }
    }

    // MARK: Phím cách (gõ 2 lần = ". ")
    private func spaceTapped() {
        let now = Date()
        if Store.shared.flag("dotSpace"), spaceStreak == 1, now.timeIntervalSince(lastSpaceTap) < 0.5 {
            let ctx = ctxBefore
            if ctx.hasSuffix(" "), let prev = ctx.dropLast().last, prev.isLetter || prev.isNumber {
                lastEdit = Date()
                outEdit(delete: 1, insert: ". ")
                spaceStreak = 2
                lastSpaceTap = now
                updateAutoShift(context: String(ctx.dropLast()) + ". ")
                return
            }
        }
        typeOther(" ")
        spaceStreak = 1
        lastSpaceTap = now
    }

    // MARK: Telex bật/tắt (VI / EN)
    private func toggleTelex() {
        commit()
        Store.shared.setFlag("telex", !Store.shared.flag("telex"))
        settingsChanged()
    }

    private func settingsChanged() {
        configureFixedChips()
        let title = Store.shared.flag("telex") ? "Tiếng Việt" : "English"
        for k in spaceKeys { k.set(title: title, fontSize: 15) }
        if !Store.shared.flag("telex") { commit() }
    }

    // MARK: - Bảng emoji / ký tự / sticker / phông
    private func showPanel(_ mode: PickerPanel.Mode) {
        commit()
        if studioVisible { hideStudio() }
        panelVisible = true
        keysContainer.isHidden = true
        panel.isHidden = false
        panel.setMode(mode)
    }

    private func hidePanel() {
        panelVisible = false
        if panelCreated { panel.isHidden = true }
        keysContainer.isHidden = false
        updateAutoShift()
    }

    private func copySticker(_ sticker: Library.Sticker) {
        guard hasFullAccess else {
            notify("Cần bật Allow Full Access để copy sticker", .alertCircle); return
        }
        let image = Library.renderSticker(sticker)
        let frames = GifKit.frames(base: image, anim: StickerOptions.anim == .still ? .bounce : StickerOptions.anim,
                                   bg: StickerOptions.background ?? UIColor.white, side: 320, count: 16)
        if let data = GifKit.encode(frames, delay: GifKit.delay) {
            notify(copyStickerMedia(.gif(data)), .checkCircle)
        } else {
            notify("Không tạo được GIF", .alertCircle)
        }
    }

    // MARK: - Tạo sticker / sticker mạng / vẽ
    private func showStudio(_ mode: StickerStudio.Mode) {
        commit()
        if panelVisible { hidePanel() }
        studioVisible = true
        keysContainer.isHidden = true
        heightConstraint.constant = studioHeight
        studio.isHidden = false
        studio.setMode(mode)
    }

    private func hideStudio() {
        guard studioVisible else { return }
        studioVisible = false
        if studioCreated { studio.isHidden = true }
        keysContainer.isHidden = false
        heightConstraint.constant = normalHeight
        updateAutoShift()
    }

    /// Chữ để làm sticker: chữ đang bôi đen, nếu không thì dòng đang gõ.
    private func studioText() -> String {
        let selected = (textDocumentProxy.selectedText ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !selected.isEmpty { return String(selected.prefix(80)) }
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let line = (before.components(separatedBy: "\n").last ?? "").trimmingCharacters(in: .whitespaces)
        return String(line.suffix(80))
    }

    /// iOS không cho bàn phím tự bấm gửi/dán vào ô chat của app khác: bấm Gửi là copy sẵn GIF vào clipboard,
    /// người dùng chỉ cần chạm giữ ô chat → Dán (GIF vẫn động, không bị chuyển thành ảnh).
    private func copyStickerMedia(_ media: StickerMedia) -> String {
        guard hasFullAccess else { return "Cần bật Allow Full Access để copy sticker" }
        switch media {
        case .gif(let data):
            UIPasteboard.general.setItems([["com.compuserve.gif": data]])
            tick()
            return "Đã copy GIF! Giữ ô chat → Dán là gửi"
        case .png(let image):
            guard let data = image.pngData() else { return "Không tạo được sticker" }
            UIPasteboard.general.setData(data, forPasteboardType: "public.png")
            tick()
            return "Đã copy ảnh! Giữ ô chat → Dán là gửi"
        }
    }

    /// Đổi phông: chữ đang bôi đen, hoặc (nếu không bôi đen) dòng đang gõ trước con trỏ.
    private func applyFont(_ style: FancyText.Style) {
        commit()
        lastEdit = Date()
        let selected = textDocumentProxy.selectedText ?? ""
        if !selected.isEmpty {
            textDocumentProxy.insertText(FancyText.apply(style, to: selected))
            notify("Đã đổi phông chữ bôi đen", .checkCircle)
        } else {
            let before = textDocumentProxy.documentContextBeforeInput ?? ""
            let line = before.components(separatedBy: "\n").last ?? ""
            guard !line.isEmpty else {
                notify("Gõ hoặc bôi đen chữ rồi chọn phông", .alertCircle); return
            }
            let tail = String(line.suffix(300))
            for _ in tail { textDocumentProxy.deleteBackward() }
            textDocumentProxy.insertText(FancyText.apply(style, to: tail))
            notify("Đã đổi phông dòng đang gõ", .checkCircle)
        }
    }

    // MARK: - Ô dịch (kiểu Gboard)
    private func translatePrefill() -> TranslateView.Prefill? {
        let selected = textDocumentProxy.selectedText ?? ""
        if !selected.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return TranslateView.Prefill(text: selected, kind: .selection)
        }
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let line = before.components(separatedBy: "\n").last ?? ""
        if !line.trimmingCharacters(in: .whitespaces).isEmpty {
            return TranslateView.Prefill(text: String(line.suffix(500)), kind: .line)
        }
        return nil
    }

    private func openTranslate() {
        commit()
        if panelVisible { hidePanel() }
        if studioVisible { hideStudio() }
        let prefill = translatePrefill()          // lấy trước khi chuyển sang gõ vào ô dịch
        translateActive = true
        barView?.isHidden = true
        translateView.isHidden = false
        heightConstraint.constant = translateHeight
        translateView.start(prefill: prefill)
        numbers = false
        symbolPage = false
        showPage()
        updateAutoShift()
    }

    private func closeTranslate() {
        guard translateActive else { return }
        translateActive = false
        raw = ""; displayed = ""
        translateView.stop()
        translateView.reset()
        translateView.isHidden = true
        barView?.isHidden = false
        heightConstraint.constant = normalHeight
        updateSuggestions()
        updateAutoShift()
    }

    private func copyText(_ text: String) {
        guard hasFullAccess else {
            notify("Cần bật Allow Full Access để copy", .alertCircle); return
        }
        UIPasteboard.general.string = text
        notify("Đã copy bản dịch", .checkCircle)
    }

    // MARK: - Giao diện tùy chỉnh
    private func applyTheme() {
        view.backgroundColor = Theme.background
        if Theme.hasImage {
            bgImageView.image = ThemeStore.image
            bgImageView.isHidden = false
            dimView.isHidden = false
            dimView.backgroundColor = UIColor.black.withAlphaComponent(Theme.dim)
        } else {
            bgImageView.isHidden = true
            dimView.isHidden = true
        }
        configureFixedChips()
        restyleKeys()
        updateSuggestions()
        if panelCreated { panel.recolor() }
        if translateCreated { translateView.recolor() }
        if studioCreated { studio.recolor() }
        configureToolsStrip()
    }

    private func pasteBackgroundImage() {
        guard hasFullAccess else {
            notify("Cần bật Allow Full Access để dán ảnh", .alertCircle); return
        }
        guard let img = UIPasteboard.general.image else {
            notify("Chưa có ảnh trong clipboard: hãy copy ảnh trước", .alertCircle); return
        }
        if ThemeStore.setImage(img) {
            panel.themeView.imageDidChange(hasImage: true)
            notify("Đã đặt ảnh nền", .checkCircle)
        } else {
            notify("Không lưu được ảnh", .alertCircle)
        }
    }

    // MARK: - Vuốt phím cách để dời con trỏ
    @objc private func spacePan(_ g: UIPanGestureRecognizer) {
        guard !translateActive else { return }
        switch g.state {
        case .began:
            panAccum = 0
            commit()
        case .changed:
            let step: CGFloat = 9
            let x = g.translation(in: view).x
            let n = Int((x - panAccum) / step)
            if n != 0 {
                textDocumentProxy.adjustTextPosition(byCharacterOffset: n)
                panAccum += CGFloat(n) * step
                tick()
            }
        default:
            break
        }
    }

    private func tick() {
        if hasFullAccess, Store.shared.flag("haptic") {
            haptic.impactOccurred()
            haptic.prepare()
        }
    }

    // MARK: - Input handling
    private func tapChar(_ s: String) {
        guard let c = s.first else { return }
        spaceStreak = 0
        if c.isLetter && !numbers {
            let wasShift = shift && !capsLock
            if Store.shared.flag("telex") {
                raw += s
                if wasShift { shift = false; updateShiftUI() }
                render()
            } else {
                // Tắt Telex: gõ chữ thẳng như bàn phím tiếng Anh
                typeOther(s)
                if wasShift { shift = false; updateShiftUI() }
            }
        } else {
            typeOther(s)
        }
    }

    private func render() {
        lastEdit = Date()
        let new = Telex.convert(raw)
        let old = Array(displayed), nw = Array(new)
        var p = 0
        while p < old.count, p < nw.count, old[p] == nw[p] { p += 1 }   // giữ phần đầu không đổi
        outEdit(delete: old.count - p, insert: p < nw.count ? String(nw[p...]) : "")
        displayed = new
        updateSuggestions()
    }

    private func commit() {
        let had = !raw.isEmpty
        // Chốt từ: nếu không phải tiếng Việt hợp lệ (deep, text, keep...) thì trả về chữ gõ thô
        if had {
            let fin = Telex.finalize(raw)
            if fin != displayed {
                lastEdit = Date()
                outEdit(delete: displayed.count, insert: fin)
            }
        }
        raw = ""; displayed = ""
        if had || showingToast { updateSuggestions() }
    }

    private func typeOther(_ s: String) {
        commit()
        lastEdit = Date()
        spaceStreak = 0
        let before = ctxBefore
        outInsert(s)
        if s == " " || s == "\n" { updateAutoShift(context: before + s) }
    }

    // MARK: - Giữ để xóa liên tục
    private var deleteTimer: Timer?
    private var deleteTicks = 0

    @objc private func deleteDown() {
        tick()
        backspace()
        stopDeleting()
        deleteTicks = 0
        let t = Timer(timeInterval: 0.4, repeats: false) { [weak self] _ in
            self?.startRepeatDelete()
        }
        RunLoop.main.add(t, forMode: .common)
        deleteTimer = t
    }

    private func startRepeatDelete() {
        let t = Timer(timeInterval: 0.07, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.deleteTicks += 1
            self.backspace()
            if self.deleteTicks > 12 { self.backspace() }   // giữ lâu thì xóa nhanh hơn
        }
        RunLoop.main.add(t, forMode: .common)
        deleteTimer = t
    }

    @objc private func deleteUp() { stopDeleting() }

    private func stopDeleting() {
        deleteTimer?.invalidate()
        deleteTimer = nil
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        autoSaveClipboard(force: true)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopDeleting()
    }

    private func backspace() {
        lastEdit = Date()
        if !raw.isEmpty {
            raw.removeLast()
            render()
        } else {
            outDelete()
        }
    }
}

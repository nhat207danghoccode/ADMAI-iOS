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

final class KeyboardViewController: UIInputViewController {

    private struct Suggestion {
        var label: String
        var text: String
        var addSpace: Bool
        var symbol: String?
        var onDelete: (() -> Void)?
    }

    // MARK: State
    private var raw = ""          // phím thô đang gõ (Telex)
    private var displayed = ""    // chữ đang hiển thị trong ô nhập
    private var shift = false
    private var capsLock = false          // bấm shift 2 lần = Caps Lock
    private var numbers = false
    private var symbolPage = false        // trang ký hiệu thứ 2 (#+=)
    private var toast: (text: String, symbol: String)?
    private var lastEdit = Date.distantPast
    private var lastShiftTap = Date.distantPast
    private var lastSpaceTap = Date.distantPast
    private var spaceStreak = 0           // số lần bấm cách liên tiếp (để gõ 2 lần = dấu chấm)
    private let haptic = UIImpactFeedbackGenerator(style: .light)

    // MARK: UI
    private let root = UIStackView()
    private let suggestionStack = UIStackView()
    private let keysStack = UIStackView()
    private let panel = PickerPanel()
    private var langChip: UIButton?
    private var barView: UIView?
    private let bgImageView = UIImageView()
    private let dimView = UIView()
    private var panAccum: CGFloat = 0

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
        let h = view.heightAnchor.constraint(equalToConstant: 276)
        h.priority = UILayoutPriority(999)
        h.isActive = true

        buildSuggestionBar()
        keysStack.axis = .vertical
        keysStack.spacing = 8
        keysStack.distribution = .fillEqually
        root.addArrangedSubview(keysStack)

        // Bảng emoji / ký tự / sticker / phông / cài đặt (ẩn cho tới khi mở)
        panel.isHidden = true
        panel.onInsert = { [weak self] text in self?.typeOther(text) }
        panel.onSticker = { [weak self] sticker in self?.copySticker(sticker) }
        panel.onFont = { [weak self] style in self?.applyFont(style) }
        panel.onSettingChanged = { [weak self] _ in self?.settingsChanged() }
        panel.onBack = { [weak self] in self?.hidePanel() }
        panel.onDeleteDown = { [weak self] in self?.deleteDown() }
        panel.onDeleteUp = { [weak self] in self?.deleteUp() }

        // Dịch
        panel.translateView.provideSource = { [weak self] in self?.translateSource() }
        panel.translateView.onReplace = { [weak self] src, result in self?.translateReplace(src, result) }
        panel.translateView.onAppend = { [weak self] src, result in self?.translateAppend(src, result) }
        panel.translateView.onCopy = { [weak self] result in self?.copyText(result) }

        // Chỉnh giao diện
        panel.themeView.onChange = { [weak self] t in
            ThemeStore.save(t)
            self?.applyTheme()
        }
        panel.themeView.onPasteImage = { [weak self] in self?.pasteBackgroundImage() }
        panel.themeView.onRemoveImage = { ThemeStore.removeImage() }
        root.addArrangedSubview(panel)

        haptic.prepare()
        applyTheme()
        updateAutoShift()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        // Bỏ qua thông báo do chính mình vừa chèn chữ (ngữ cảnh có thể chưa cập nhật kịp)
        if raw.isEmpty, Date().timeIntervalSince(lastEdit) > 0.4 { updateAutoShift() }
        guard Date().timeIntervalSince(lastEdit) > 0.4, !raw.isEmpty else { return }
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        if !before.hasSuffix(displayed) {
            raw = ""; displayed = ""
            updateSuggestions()
        }
    }

    // MARK: Suggestion bar
    private func buildSuggestionBar() {
        barView?.removeFromSuperview()
        suggestionStack.removeFromSuperview()
        let bar = UIStackView()
        bar.axis = .horizontal
        bar.spacing = 6
        bar.heightAnchor.constraint(equalToConstant: 40).isActive = true

        let clip = chip("", symbol: "doc.on.clipboard", tint: Theme.accent, onDelete: nil) { [weak self] in
            self?.saveClipboard()
        }
        let star = chip("", symbol: "star.fill", tint: Theme.gold, onDelete: nil) { [weak self] in
            self?.saveSelection()
        }
        let lang = chip(Store.shared.flag("telex") ? "VI" : "EN", symbol: nil, tint: Theme.accent, onDelete: nil) { [weak self] in
            self?.toggleTelex()
        }
        langChip = lang
        for b in [lang, clip, star] {
            b.widthAnchor.constraint(equalToConstant: 46).isActive = true
            bar.addArrangedSubview(b)
        }

        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        suggestionStack.axis = .horizontal
        suggestionStack.spacing = 6
        suggestionStack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(suggestionStack)
        NSLayoutConstraint.activate([
            suggestionStack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            suggestionStack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            suggestionStack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            suggestionStack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            suggestionStack.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor)
        ])
        bar.addArrangedSubview(scroll)
        root.insertArrangedSubview(bar, at: 0)
        barView = bar
    }

    private func updateSuggestions() {
        suggestionStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        var items: [Suggestion] = []

        if let t = toast {
            items.append(Suggestion(label: t.text, text: "", addSpace: false, symbol: t.symbol, onDelete: nil))
            toast = nil
        }

        let store = Store.shared
        if raw.isEmpty {
            for c in store.clips.prefix(12) {
                let short = String(c.replacingOccurrences(of: "\n", with: " ").prefix(20))
                items.append(Suggestion(label: short, text: c, addSpace: false, symbol: "doc.on.doc",
                                        onDelete: { store.removeClip(c) }))
            }
            for (k, v) in store.words.sorted(by: { $0.key < $1.key }) {
                items.append(Suggestion(label: k, text: v, addSpace: true, symbol: "star.fill",
                                        onDelete: { store.removeWord(k) }))
            }
            if items.isEmpty {
                let msg = hasFullAccess ? "VN Keyboard · Nhaatj2007" : "Bật Allow Full Access để lưu copy"
                items.append(Suggestion(label: msg, text: "", addSpace: false, symbol: "keyboard", onDelete: nil))
            }
        } else {
            let key = raw.lowercased(), word = displayed.lowercased()
            items.append(Suggestion(label: displayed, text: displayed, addSpace: true, symbol: nil, onDelete: nil))
            for (k, v) in store.words.sorted(by: { $0.key < $1.key }) {
                let kl = k.lowercased()
                if kl.hasPrefix(key) || kl.hasPrefix(word) || v.lowercased().hasPrefix(word) {
                    items.append(Suggestion(label: v, text: v, addSpace: true, symbol: "star.fill",
                                            onDelete: { store.removeWord(k) }))
                }
            }
        }

        for it in items {
            let tint: UIColor = (it.symbol == "star.fill") ? Theme.gold : Theme.accent
            let b = chip(it.label, symbol: it.symbol, tint: tint, onDelete: it.onDelete) { [weak self] in
                guard !it.text.isEmpty else { return }
                self?.pick(it.text, addSpace: it.addSpace)
            }
            suggestionStack.addArrangedSubview(b)
        }
    }

    private func pick(_ text: String, addSpace: Bool) {
        lastEdit = Date()
        for _ in displayed { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(text + (addSpace ? " " : ""))
        raw = ""; displayed = ""
        updateSuggestions()
    }

    private func saveClipboard() {
        guard hasFullAccess else {
            toast = ("Cần bật Allow Full Access", "exclamationmark.circle")
            updateSuggestions(); return
        }
        if let s = UIPasteboard.general.string, !s.isEmpty {
            Store.shared.addClip(s)
            toast = ("Đã lưu copy", "checkmark.circle.fill")
        } else {
            toast = ("Clipboard trống", "exclamationmark.circle")
        }
        updateSuggestions()
    }

    private func saveSelection() {
        let text = (textDocumentProxy.selectedText ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            toast = ("Bôi đen chữ rồi bấm ngôi sao", "exclamationmark.circle")
            updateSuggestions(); return
        }
        let key = Store.shortcut(for: text)
        var w = Store.shared.words
        w[key] = text
        Store.shared.words = w
        toast = ("Đã lưu: \(key)", "checkmark.circle.fill")
        updateSuggestions()
    }

    // MARK: Keys
    private func rebuildKeys() {
        keysStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let rows = numbers ? (symbolPage ? symbolRows : numberRows) : letterRows

        for (i, r) in rows.enumerated() {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 6

            var letterButtons: [UIButton] = []
            if i == 2 {
                if numbers {
                    // Chuyển qua lại giữa trang số (123) và trang ký hiệu (#+=)
                    let pg = key(symbolPage ? "123" : "#+=", style: .function, fontSize: 15) { [weak self] in
                        guard let self = self else { return }
                        self.symbolPage.toggle(); self.rebuildKeys()
                    }
                    pg.widthAnchor.constraint(equalToConstant: 46).isActive = true
                    row.addArrangedSubview(pg)
                } else {
                    let icon = capsLock ? "capslock.fill" : (shift ? "shift.fill" : "shift")
                    let sh = key(symbol: icon, style: .function) { [weak self] in
                        self?.shiftTapped()
                    }
                    sh.widthAnchor.constraint(equalToConstant: 46).isActive = true
                    row.addArrangedSubview(sh)
                }
            } else if i == 1 && !numbers {
                row.layoutMargins = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
                row.isLayoutMarginsRelativeArrangement = true
            }

            for ch in r {
                let s = String(ch)
                let title = (!numbers && shift) ? s.uppercased() : s
                let b = key(title, style: .normal) { [weak self] in self?.tapChar(title) }
                letterButtons.append(b)
                row.addArrangedSubview(b)
            }
            for b in letterButtons.dropFirst() {
                b.widthAnchor.constraint(equalTo: letterButtons[0].widthAnchor).isActive = true
            }

            if i == 2 {
                // Xóa 1 lần khi chạm xuống, giữ lâu thì xóa liên tục (xử lý bằng touchDown/touchUp)
                let del = key(symbol: "delete.left", style: .function) {}
                del.addTarget(self, action: #selector(deleteDown), for: .touchDown)
                del.addTarget(self, action: #selector(deleteUp),
                              for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit])
                del.widthAnchor.constraint(equalToConstant: 46).isActive = true
                row.addArrangedSubview(del)
            }
            keysStack.addArrangedSubview(row)
        }

        let bottom = UIStackView()
        bottom.axis = .horizontal
        bottom.spacing = 6

        let mode = key(numbers ? "ABC" : "123", style: .function, fontSize: 16) { [weak self] in
            self?.commit(); self?.numbers.toggle(); self?.symbolPage = false; self?.rebuildKeys()
        }
        let emoji = key("😀", style: .function, fontSize: 20) { [weak self] in self?.showPanel(.emoji) }
        let globe = key(symbol: "globe", style: .function) {}
        globe.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        let spaceTitle = Store.shared.flag("telex") ? "Tiếng Việt" : "English"
        let space = key(spaceTitle, style: .normal, fontSize: 15) { [weak self] in self?.spaceTapped() }
        let ret = key(symbol: "return", style: .accent) { [weak self] in self?.typeOther("\n") }
        // Vuốt ngang trên phím cách để dời con trỏ
        space.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(spacePan(_:))))

        let comma = key(",", style: .normal, fontSize: 24) { [weak self] in self?.typeOther(",") }
        let dot = key(".", style: .normal, fontSize: 24) { [weak self] in self?.typeOther(".") }

        mode.widthAnchor.constraint(equalToConstant: 42).isActive = true
        emoji.widthAnchor.constraint(equalToConstant: 36).isActive = true
        globe.widthAnchor.constraint(equalToConstant: 36).isActive = true
        comma.widthAnchor.constraint(equalToConstant: 30).isActive = true
        dot.widthAnchor.constraint(equalToConstant: 30).isActive = true
        ret.widthAnchor.constraint(equalToConstant: 56).isActive = true
        for b in [mode, emoji, globe, comma, space, dot, ret] { bottom.addArrangedSubview(b) }
        keysStack.addArrangedSubview(bottom)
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
        rebuildKeys()
    }

    /// Tự bật Shift ở đầu ô nhập, sau ". " "! " "? " và sau xuống dòng.
    private func updateAutoShift(context: String? = nil) {
        guard Store.shared.flag("autoCap"), !numbers, !capsLock, raw.isEmpty, !shift else { return }
        let ctx = context ?? (textDocumentProxy.documentContextBeforeInput ?? "")
        var want = false
        if ctx.isEmpty || ctx.hasSuffix("\n") {
            want = true
        } else if ctx.hasSuffix(" ") {
            let trimmed = ctx.trimmingCharacters(in: CharacterSet(charactersIn: " "))
            if let last = trimmed.last, ".!?".contains(last) { want = true }
        }
        if want { shift = true; rebuildKeys() }
    }

    // MARK: Phím cách (gõ 2 lần = ". ")
    private func spaceTapped() {
        let now = Date()
        if Store.shared.flag("dotSpace"), spaceStreak == 1, now.timeIntervalSince(lastSpaceTap) < 0.5 {
            let ctx = textDocumentProxy.documentContextBeforeInput ?? ""
            if ctx.hasSuffix(" "), let prev = ctx.dropLast().last, prev.isLetter || prev.isNumber {
                lastEdit = Date()
                textDocumentProxy.deleteBackward()
                textDocumentProxy.insertText(". ")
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
        langChip?.configuration?.title = Store.shared.flag("telex") ? "VI" : "EN"
        if !Store.shared.flag("telex") { commit() }
        rebuildKeys()
    }

    // MARK: Bảng emoji / ký tự / sticker / phông
    private func showPanel(_ mode: PickerPanel.Mode) {
        commit()
        keysStack.isHidden = true
        panel.isHidden = false
        panel.setMode(mode)
    }

    private func hidePanel() {
        panel.isHidden = true
        keysStack.isHidden = false
        updateAutoShift()
    }

    private func copySticker(_ sticker: Library.Sticker) {
        guard hasFullAccess else {
            toast = ("Cần bật Allow Full Access để copy sticker", "exclamationmark.circle")
            updateSuggestions(); return
        }
        let image = Library.renderSticker(sticker)
        if let data = image.pngData() {
            UIPasteboard.general.setData(data, forPasteboardType: "public.png")
            toast = ("Đã copy sticker — giữ ô chat rồi bấm Dán", "checkmark.circle.fill")
        } else {
            toast = ("Không tạo được sticker", "exclamationmark.circle")
        }
        updateSuggestions()
    }

    /// Đổi phông: chữ đang bôi đen, hoặc (nếu không bôi đen) dòng đang gõ trước con trỏ.
    private func applyFont(_ style: FancyText.Style) {
        commit()
        lastEdit = Date()
        let selected = textDocumentProxy.selectedText ?? ""
        if !selected.isEmpty {
            textDocumentProxy.insertText(FancyText.apply(style, to: selected))
            toast = ("Đã đổi phông chữ bôi đen", "checkmark.circle.fill")
        } else {
            let before = textDocumentProxy.documentContextBeforeInput ?? ""
            let line = before.components(separatedBy: "\n").last ?? ""
            guard !line.isEmpty else {
                toast = ("Gõ hoặc bôi đen chữ rồi chọn phông", "exclamationmark.circle")
                updateSuggestions(); return
            }
            let tail = String(line.suffix(300))
            for _ in tail { textDocumentProxy.deleteBackward() }
            textDocumentProxy.insertText(FancyText.apply(style, to: tail))
            toast = ("Đã đổi phông dòng đang gõ", "checkmark.circle.fill")
        }
        updateSuggestions()
    }

    // MARK: Giao diện tùy chỉnh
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
        buildSuggestionBar()
        rebuildKeys()
        updateSuggestions()
        panel.recolor()
    }

    private func pasteBackgroundImage() {
        guard hasFullAccess else {
            toast = ("Cần bật Allow Full Access để dán ảnh", "exclamationmark.circle")
            updateSuggestions(); return
        }
        guard let img = UIPasteboard.general.image else {
            toast = ("Chưa có ảnh trong clipboard: hãy copy ảnh trước", "exclamationmark.circle")
            updateSuggestions(); return
        }
        if ThemeStore.setImage(img) {
            panel.themeView.imageDidChange(hasImage: true)
            toast = ("Đã đặt ảnh nền", "checkmark.circle.fill")
        } else {
            toast = ("Không lưu được ảnh", "exclamationmark.circle")
        }
        updateSuggestions()
    }

    // MARK: Vuốt phím cách để dời con trỏ
    @objc private func spacePan(_ g: UIPanGestureRecognizer) {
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

    // MARK: Dịch
    private func translateSource() -> TranslateView.Source? {
        let selected = textDocumentProxy.selectedText ?? ""
        if !selected.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return TranslateView.Source(text: selected, kind: .selection)
        }
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let line = before.components(separatedBy: "\n").last ?? ""
        if !line.trimmingCharacters(in: .whitespaces).isEmpty {
            return TranslateView.Source(text: String(line.suffix(500)), kind: .line)
        }
        if hasFullAccess, let s = UIPasteboard.general.string,
           !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return TranslateView.Source(text: s, kind: .clipboard)
        }
        return nil
    }

    private func translateReplace(_ src: TranslateView.Source, _ result: String) {
        lastEdit = Date()
        if src.kind == .line {
            for _ in src.text { textDocumentProxy.deleteBackward() }
        }
        textDocumentProxy.insertText(result)       // chữ bôi đen sẽ bị thay bằng bản dịch
    }

    private func translateAppend(_ src: TranslateView.Source, _ result: String) {
        lastEdit = Date()
        if src.kind == .selection { textDocumentProxy.insertText(src.text) }   // giữ nguyên bản gốc rồi chèn tiếp
        if src.kind != .clipboard { textDocumentProxy.insertText("\n") }
        textDocumentProxy.insertText(result)
    }

    private func copyText(_ text: String) {
        guard hasFullAccess else {
            toast = ("Cần bật Allow Full Access để copy", "exclamationmark.circle")
            updateSuggestions(); return
        }
        UIPasteboard.general.string = text
        toast = ("Đã copy bản dịch", "checkmark.circle.fill")
        updateSuggestions()
    }

    private func tick() {
        if hasFullAccess, Store.shared.flag("haptic") { haptic.impactOccurred() }
    }

    // MARK: Input handling
    private func tapChar(_ s: String) {
        guard let c = s.first else { return }
        spaceStreak = 0
        if c.isLetter && !numbers {
            let wasShift = shift && !capsLock
            if Store.shared.flag("telex") {
                raw += s
                if wasShift { shift = false; rebuildKeys() }
                render()
            } else {
                // Tắt Telex: gõ chữ thẳng như bàn phím tiếng Anh
                typeOther(s)
                if wasShift { shift = false; rebuildKeys() }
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
        for _ in 0..<(old.count - p) { textDocumentProxy.deleteBackward() }
        if p < nw.count { textDocumentProxy.insertText(String(nw[p...])) }
        displayed = new
        updateSuggestions()
    }

    private func commit() {
        raw = ""; displayed = ""
        updateSuggestions()
    }

    private func typeOther(_ s: String) {
        commit()
        lastEdit = Date()
        spaceStreak = 0
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        textDocumentProxy.insertText(s)
        if s == " " || s == "\n" { updateAutoShift(context: before + s) }
    }

    // MARK: Giữ để xóa liên tục
    private var deleteTimer: Timer?
    private var deleteTicks = 0

    @objc private func deleteDown() {
        tick()
        backspace()
        stopDeleting()
        deleteTicks = 0
        deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: false) { [weak self] _ in
            self?.startRepeatDelete()
        }
    }

    private func startRepeatDelete() {
        deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.07, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.deleteTicks += 1
            self.backspace()
            if self.deleteTicks > 12 { self.backspace() }   // giữ lâu thì xóa nhanh hơn
        }
    }

    @objc private func deleteUp() { stopDeleting() }

    private func stopDeleting() {
        deleteTimer?.invalidate()
        deleteTimer = nil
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
            textDocumentProxy.deleteBackward()
        }
    }

    // MARK: Components
    private enum KeyStyle { case normal, function, accent }

    private func key(_ title: String? = nil, symbol: String? = nil, style: KeyStyle,
                     fontSize: CGFloat = 22, action: @escaping () -> Void) -> UIButton {
        let bg: UIColor, pressed: UIColor, fg: UIColor
        switch style {
        case .normal:   bg = Theme.key;      pressed = Theme.keyPressed;      fg = Theme.text
        case .function: bg = Theme.function; pressed = Theme.functionPressed; fg = Theme.text
        case .accent:   bg = Theme.accent;   pressed = Theme.accentPressed;   fg = .white
        }

        var c = UIButton.Configuration.filled()
        c.title = title
        if let s = symbol {
            c.image = UIImage(systemName: s)
            c.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        }
        c.baseBackgroundColor = bg
        c.baseForegroundColor = fg
        c.cornerStyle = .fixed
        c.background.cornerRadius = Theme.corner
        c.background.strokeColor = Theme.border
        c.background.strokeWidth = Theme.borderWidth
        c.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 2, bottom: 0, trailing: 2)
        c.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var a = attrs
            a.font = UIFont.systemFont(ofSize: fontSize, weight: .regular)
            return a
        }

        let b = UIButton(configuration: c, primaryAction: UIAction { [weak self] _ in
            self?.tick()
            action()
        })
        b.layer.shadowColor = UIColor.black.cgColor
        b.layer.shadowOpacity = 0.25
        b.layer.shadowOffset = CGSize(width: 0, height: 1.2)
        b.layer.shadowRadius = 0.6
        b.configurationUpdateHandler = { btn in
            var cfg = btn.configuration
            cfg?.baseBackgroundColor = btn.isHighlighted ? pressed : bg
            btn.configuration = cfg
        }
        return b
    }

    private func chip(_ title: String, symbol: String?, tint: UIColor, onDelete: (() -> Void)?,
                      action: @escaping () -> Void) -> UIButton {
        var c = UIButton.Configuration.filled()
        if !title.isEmpty { c.title = title }
        if let s = symbol {
            c.image = UIImage(systemName: s)?.withTintColor(tint, renderingMode: .alwaysOriginal)
            c.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
            c.imagePadding = 6
        }
        c.baseBackgroundColor = Theme.chip
        c.baseForegroundColor = Theme.text
        c.cornerStyle = .capsule
        c.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 12, bottom: 0, trailing: 12)
        c.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var a = attrs
            a.font = UIFont.systemFont(ofSize: 15, weight: .medium)
            return a
        }
        let b = UIButton(configuration: c, primaryAction: UIAction { _ in action() })
        if let del = onDelete {
            // Giữ lâu để xóa
            b.menu = UIMenu(children: [
                UIAction(title: "Xóa", image: UIImage(systemName: "trash"), attributes: .destructive) { [weak self] _ in
                    del()
                    self?.updateSuggestions()
                }
            ])
        }
        return b
    }
}

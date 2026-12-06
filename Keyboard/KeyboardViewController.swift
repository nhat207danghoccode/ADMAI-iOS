import UIKit

// MARK: - Theme
private extension UIColor {
    static func dyn(_ light: UIColor, _ dark: UIColor) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? dark : light }
    }
}

private enum Theme {
    static let background = UIColor.dyn(UIColor(red: 0.84, green: 0.86, blue: 0.91, alpha: 1),
                                        UIColor(red: 0.09, green: 0.10, blue: 0.13, alpha: 1))
    static let key = UIColor.dyn(.white, UIColor(red: 0.29, green: 0.31, blue: 0.37, alpha: 1))
    static let keyPressed = UIColor.dyn(UIColor(red: 0.80, green: 0.83, blue: 0.90, alpha: 1),
                                        UIColor(red: 0.42, green: 0.45, blue: 0.53, alpha: 1))
    static let function = UIColor.dyn(UIColor(red: 0.68, green: 0.72, blue: 0.80, alpha: 1),
                                      UIColor(red: 0.18, green: 0.20, blue: 0.25, alpha: 1))
    static let functionPressed = UIColor.dyn(UIColor(red: 0.58, green: 0.62, blue: 0.71, alpha: 1),
                                             UIColor(red: 0.30, green: 0.33, blue: 0.40, alpha: 1))
    static let accent = UIColor(red: 0.17, green: 0.48, blue: 0.98, alpha: 1)
    static let accentPressed = UIColor(red: 0.10, green: 0.36, blue: 0.80, alpha: 1)
    static let chip = UIColor.dyn(UIColor(white: 1, alpha: 0.85), UIColor(white: 1, alpha: 0.14))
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
    private var numbers = false
    private var toast: (text: String, symbol: String)?
    private var lastEdit = Date.distantPast

    // MARK: UI
    private let root = UIStackView()
    private let suggestionStack = UIStackView()
    private let keysStack = UIStackView()

    private let letterRows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    private let numberRows = ["1234567890", "-/:;()₫&@\"", ".,?!'%+"]

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.background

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

        rebuildKeys()
        updateSuggestions()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        // Bỏ qua thông báo do chính mình vừa chèn chữ (ngữ cảnh có thể chưa cập nhật kịp)
        guard Date().timeIntervalSince(lastEdit) > 0.4, !raw.isEmpty else { return }
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        if !before.hasSuffix(displayed) {
            raw = ""; displayed = ""
            updateSuggestions()
        }
    }

    // MARK: Suggestion bar
    private func buildSuggestionBar() {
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
        for b in [clip, star] {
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
        root.addArrangedSubview(bar)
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
        let rows = numbers ? numberRows : letterRows

        for (i, r) in rows.enumerated() {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 6

            var letterButtons: [UIButton] = []
            if i == 2 {
                if numbers {
                    let spacer = UIView()           // giữ chỗ để hàng ký tự thẳng hàng
                    spacer.widthAnchor.constraint(equalToConstant: 46).isActive = true
                    row.addArrangedSubview(spacer)
                } else {
                    let sh = key(symbol: shift ? "shift.fill" : "shift", style: .function) { [weak self] in
                        guard let self = self else { return }
                        self.shift.toggle(); self.rebuildKeys()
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
            self?.commit(); self?.numbers.toggle(); self?.rebuildKeys()
        }
        let globe = key(symbol: "globe", style: .function) {}
        globe.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        let space = key("Tiếng Việt", style: .normal, fontSize: 15) { [weak self] in self?.typeOther(" ") }
        let ret = key(symbol: "return", style: .accent) { [weak self] in self?.typeOther("\n") }

        let comma = key(",", style: .normal, fontSize: 24) { [weak self] in self?.typeOther(",") }
        let dot = key(".", style: .normal, fontSize: 24) { [weak self] in self?.typeOther(".") }

        mode.widthAnchor.constraint(equalToConstant: 52).isActive = true
        globe.widthAnchor.constraint(equalToConstant: 44).isActive = true
        comma.widthAnchor.constraint(equalToConstant: 36).isActive = true
        dot.widthAnchor.constraint(equalToConstant: 36).isActive = true
        ret.widthAnchor.constraint(equalToConstant: 66).isActive = true
        for b in [mode, globe, comma, space, dot, ret] { bottom.addArrangedSubview(b) }
        keysStack.addArrangedSubview(bottom)
    }

    // MARK: Input handling
    private func tapChar(_ s: String) {
        guard let c = s.first else { return }
        if c.isLetter && !numbers {
            raw += s
            if shift { shift = false; rebuildKeys() }
            render()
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
        textDocumentProxy.insertText(s)
    }

    // MARK: Giữ để xóa liên tục
    private var deleteTimer: Timer?
    private var deleteTicks = 0

    @objc private func deleteDown() {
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
        case .normal:   bg = Theme.key;      pressed = Theme.keyPressed;      fg = .label
        case .function: bg = Theme.function; pressed = Theme.functionPressed; fg = .label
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
        c.background.cornerRadius = 10
        c.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 2, bottom: 0, trailing: 2)
        c.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var a = attrs
            a.font = UIFont.systemFont(ofSize: fontSize, weight: .regular)
            return a
        }

        let b = UIButton(configuration: c, primaryAction: UIAction { _ in action() })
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
        c.baseForegroundColor = .label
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

import UIKit

final class KeyboardViewController: UIInputViewController {

    private struct Suggestion {
        var label: String
        var text: String
        var addSpace: Bool
        var onDelete: (() -> Void)?
    }

    // MARK: State
    private var raw = ""          // phím thô đang gõ (Telex)
    private var displayed = ""    // chữ đang hiển thị trong ô nhập
    private var shift = false
    private var numbers = false
    private var toast: String?

    // MARK: UI
    private let root = UIStackView()
    private let suggestionStack = UIStackView()
    private let keysStack = UIStackView()

    private let letterRows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    private let numberRows = ["1234567890", "-/:;()₫&@\"", ".,?!'"]

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGray5

        root.axis = .vertical
        root.spacing = 6
        root.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(root)
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: view.topAnchor, constant: 6),
            root.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -6),
            root.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
            root.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4)
        ])
        let h = view.heightAnchor.constraint(equalToConstant: 270)
        h.priority = UILayoutPriority(999)
        h.isActive = true

        buildSuggestionBar()
        keysStack.axis = .vertical
        keysStack.spacing = 6
        keysStack.distribution = .fillEqually
        root.addArrangedSubview(keysStack)

        rebuildKeys()
        updateSuggestions()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        if !raw.isEmpty, !before.hasSuffix(displayed) {
            raw = ""; displayed = ""
            updateSuggestions()
        }
    }

    // MARK: Suggestion bar
    private func buildSuggestionBar() {
        let bar = UIStackView()
        bar.axis = .horizontal
        bar.spacing = 6
        bar.heightAnchor.constraint(equalToConstant: 38).isActive = true

        let clip = chip("📋", filled: true, onDelete: nil) { [weak self] in self?.saveClipboard() }
        let star = chip("⭐", filled: true, onDelete: nil) { [weak self] in self?.saveSelection() }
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
            items.append(Suggestion(label: t, text: "", addSpace: false, onDelete: nil))
            toast = nil
        }

        let store = Store.shared
        if raw.isEmpty {
            for c in store.clips.prefix(12) {
                let short = String(c.replacingOccurrences(of: "\n", with: " ").prefix(20))
                items.append(Suggestion(label: short, text: c, addSpace: false,
                                        onDelete: { store.removeClip(c) }))
            }
            for (k, v) in store.words.sorted(by: { $0.key < $1.key }) {
                items.append(Suggestion(label: "⭐ " + k, text: v, addSpace: true,
                                        onDelete: { store.removeWord(k) }))
            }
            if items.isEmpty {
                let msg = hasFullAccess ? "Bấm 📋 để lưu copy, bôi đen + ⭐ để lưu từ khóa"
                                        : "Bật Allow Full Access để lưu copy"
                items.append(Suggestion(label: msg, text: "", addSpace: false, onDelete: nil))
            }
        } else {
            let key = raw.lowercased(), word = displayed.lowercased()
            items.append(Suggestion(label: displayed, text: displayed, addSpace: true, onDelete: nil))
            for (k, v) in store.words.sorted(by: { $0.key < $1.key }) {
                let kl = k.lowercased()
                if kl.hasPrefix(key) || kl.hasPrefix(word) || v.lowercased().hasPrefix(word) {
                    items.append(Suggestion(label: v, text: v, addSpace: true,
                                            onDelete: { store.removeWord(k) }))
                }
            }
        }

        for it in items {
            let b = chip(it.label, filled: false, onDelete: it.onDelete) { [weak self] in
                guard !it.text.isEmpty else { return }
                self?.pick(it.text, addSpace: it.addSpace)
            }
            suggestionStack.addArrangedSubview(b)
        }
    }

    private func pick(_ text: String, addSpace: Bool) {
        for _ in displayed { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(text + (addSpace ? " " : ""))
        raw = ""; displayed = ""
        updateSuggestions()
    }

    private func saveClipboard() {
        guard hasFullAccess else {
            toast = "Cần bật Allow Full Access"
            updateSuggestions(); return
        }
        if let s = UIPasteboard.general.string, !s.isEmpty {
            Store.shared.addClip(s)
            toast = "Đã lưu copy"
        } else {
            toast = "Clipboard trống"
        }
        updateSuggestions()
    }

    private func saveSelection() {
        let text = (textDocumentProxy.selectedText ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            toast = "Bôi đen chữ rồi bấm ⭐"
            updateSuggestions(); return
        }
        let key = Store.shortcut(for: text)
        var w = Store.shared.words
        w[key] = text
        Store.shared.words = w
        toast = "Đã lưu: \(key)"
        updateSuggestions()
    }

    // MARK: Keys
    private func rebuildKeys() {
        keysStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let rows = numbers ? numberRows : letterRows

        for (i, r) in rows.enumerated() {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 5

            var letterButtons: [UIButton] = []
            if i == 2 {
                let sh = key(numbers ? "" : (shift ? "⬆︎" : "⇧"), bg: .systemGray3) { [weak self] in
                    guard let self = self, !self.numbers else { return }
                    self.shift.toggle(); self.rebuildKeys()
                }
                sh.widthAnchor.constraint(equalToConstant: 46).isActive = true
                row.addArrangedSubview(sh)
            } else if i == 1 && !numbers {
                row.layoutMargins = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
                row.isLayoutMarginsRelativeArrangement = true
            }

            for ch in r {
                let s = String(ch)
                let title = (!numbers && shift) ? s.uppercased() : s
                let b = key(title) { [weak self] in self?.tapChar(title) }
                letterButtons.append(b)
                row.addArrangedSubview(b)
            }
            for b in letterButtons.dropFirst() {
                b.widthAnchor.constraint(equalTo: letterButtons[0].widthAnchor).isActive = true
            }

            if i == 2 {
                let del = key("⌫", bg: .systemGray3) { [weak self] in self?.backspace() }
                del.widthAnchor.constraint(equalToConstant: 46).isActive = true
                row.addArrangedSubview(del)
            }
            keysStack.addArrangedSubview(row)
        }

        let bottom = UIStackView()
        bottom.axis = .horizontal
        bottom.spacing = 5

        let mode = key(numbers ? "ABC" : "123", bg: .systemGray3) { [weak self] in
            self?.commit(); self?.numbers.toggle(); self?.rebuildKeys()
        }
        let globe = key("🌐", bg: .systemGray3) {}
        globe.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        let space = key("dấu cách") { [weak self] in self?.typeOther(" ") }
        let ret = key("↵", bg: .systemGray3) { [weak self] in self?.typeOther("\n") }

        for b in [mode, globe, ret] { b.widthAnchor.constraint(equalToConstant: 64).isActive = true }
        for b in [mode, globe, space, ret] { bottom.addArrangedSubview(b) }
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
        for _ in displayed { textDocumentProxy.deleteBackward() }
        let new = Telex.convert(raw)
        textDocumentProxy.insertText(new)
        displayed = new
        updateSuggestions()
    }

    private func commit() {
        raw = ""; displayed = ""
        updateSuggestions()
    }

    private func typeOther(_ s: String) {
        commit()
        textDocumentProxy.insertText(s)
    }

    private func backspace() {
        if !raw.isEmpty {
            raw.removeLast()
            if raw.isEmpty {
                for _ in displayed { textDocumentProxy.deleteBackward() }
                displayed = ""
                updateSuggestions()
            } else { render() }
        } else {
            textDocumentProxy.deleteBackward()
        }
    }

    // MARK: Helpers
    private func key(_ title: String, bg: UIColor = .systemBackground, action: @escaping () -> Void) -> UIButton {
        var c = UIButton.Configuration.filled()
        c.title = title
        c.baseBackgroundColor = bg
        c.baseForegroundColor = .label
        c.cornerStyle = .medium
        c.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 2, bottom: 0, trailing: 2)
        c.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var a = attrs
            a.font = UIFont.systemFont(ofSize: 20)
            return a
        }
        return UIButton(configuration: c, primaryAction: UIAction { _ in action() })
    }

    private func chip(_ title: String, filled: Bool, onDelete: (() -> Void)?,
                      action: @escaping () -> Void) -> UIButton {
        var c: UIButton.Configuration = filled ? .filled() : .gray()
        c.title = title
        c.cornerStyle = .capsule
        c.baseForegroundColor = .label
        c.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var a = attrs
            a.font = UIFont.systemFont(ofSize: 15)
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

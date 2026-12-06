import UIKit

/// Ô dịch kiểu Gboard nằm ngay trong bàn phím:
/// có ô nhập riêng (gõ bằng chính các phím bên dưới), dịch trực tiếp khi đang gõ,
/// chọn ngôn ngữ nguồn/đích, nút đảo chiều, copy / chèn / thêm dưới.
final class TranslateView: UIView {

    struct Prefill {
        enum Kind { case selection, line }
        var text: String
        var kind: Kind
    }

    // Bàn phím chính nhận sự kiện
    var onClose: (() -> Void)?
    var onInsert: ((_ result: String, _ prefill: Prefill?) -> Void)?
    var onAppend: ((_ original: String, _ result: String, _ prefill: Prefill?) -> Void)?
    var onCopy: ((String) -> Void)?
    var onPaste: (() -> String?)?

    // MARK: Trạng thái
    private let autoCode = "auto"
    private var sourceCode = Store.shared.translateSource
    private var targetCode = Store.shared.translateTarget
    private var buf = ""
    private var edited = false
    private var prefill: Prefill?
    private var result: String?
    private var detected: String?          // ngôn ngữ nguồn server phát hiện
    private var resolvedTarget: String?    // đích thực tế khi chọn "Tự động"
    private var requestID = 0
    private var task: URLSessionDataTask?
    private var pending: DispatchWorkItem?
    private var flashWork: DispatchWorkItem?

    var text: String { buf }

    // MARK: Giao diện
    private let closeBtn = TranslateView.iconButton(.close, 16)
    private let srcBtn = LangButton()
    private let tgtBtn = LangButton()
    private let swapBtn = TranslateView.iconButton(.swap, 18)

    private let inputBox = UIView()
    private let inputText = UITextView()
    private let placeholder = UILabel()
    private let caret = UIView()
    private let pasteBtn = TranslateView.iconButton(.clipboard, 18)
    private let clearBtn = TranslateView.iconButton(.clearCircle, 18)

    private let resultBox = UIView()
    private let resultText = UITextView()
    private let statusLabel = UILabel()
    private let copyBtn = TranslateView.iconButton(.copy, 18)
    private let appendBtn = TranslateView.iconButton(.append, 18)
    private let insertBtn = TranslateView.iconButton(.insert, 18)

    override init(frame: CGRect) {
        super.init(frame: frame)
        build()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        build()
    }

    private static func iconButton(_ name: IconName, _ size: CGFloat) -> UIButton {
        let b = UIButton(type: .custom)
        b.setImage(Icon.image(name, size: size), for: .normal)
        b.translatesAutoresizingMaskIntoConstraints = false
        b.widthAnchor.constraint(equalToConstant: 32).isActive = true
        return b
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

        // Hàng đầu: đóng | ngôn ngữ nguồn | đảo | ngôn ngữ đích
        let header = UIStackView()
        header.axis = .horizontal
        header.spacing = 4
        header.distribution = .fill
        header.heightAnchor.constraint(equalToConstant: 30).isActive = true
        header.addArrangedSubview(closeBtn)
        header.addArrangedSubview(srcBtn)
        header.addArrangedSubview(swapBtn)
        header.addArrangedSubview(tgtBtn)
        srcBtn.widthAnchor.constraint(equalTo: tgtBtn.widthAnchor).isActive = true
        closeBtn.addAction(UIAction { [weak self] _ in self?.stop(); self?.onClose?() }, for: .touchUpInside)
        swapBtn.addAction(UIAction { [weak self] _ in self?.swapLanguages() }, for: .touchUpInside)
        column.addArrangedSubview(header)

        // Ô nhập (giả lập: chữ do phím bên dưới gõ vào)
        inputBox.layer.cornerRadius = 10
        inputBox.heightAnchor.constraint(equalToConstant: 38).isActive = true
        inputText.isEditable = false
        inputText.isSelectable = false
        inputText.backgroundColor = .clear
        inputText.font = .systemFont(ofSize: 17)
        inputText.textContainerInset = UIEdgeInsets(top: 8, left: 6, bottom: 8, right: 36)
        inputText.showsVerticalScrollIndicator = false
        inputText.translatesAutoresizingMaskIntoConstraints = false
        inputBox.addSubview(inputText)
        placeholder.text = "Nhập văn bản…"
        placeholder.font = .systemFont(ofSize: 17)
        placeholder.isUserInteractionEnabled = false
        placeholder.translatesAutoresizingMaskIntoConstraints = false
        inputBox.addSubview(placeholder)
        caret.layer.cornerRadius = 1
        caret.isUserInteractionEnabled = false
        inputText.addSubview(caret)
        for b in [pasteBtn, clearBtn] {
            b.translatesAutoresizingMaskIntoConstraints = false
            inputBox.addSubview(b)
        }
        NSLayoutConstraint.activate([
            inputText.topAnchor.constraint(equalTo: inputBox.topAnchor),
            inputText.bottomAnchor.constraint(equalTo: inputBox.bottomAnchor),
            inputText.leadingAnchor.constraint(equalTo: inputBox.leadingAnchor),
            inputText.trailingAnchor.constraint(equalTo: inputBox.trailingAnchor),
            placeholder.leadingAnchor.constraint(equalTo: inputBox.leadingAnchor, constant: 13),
            placeholder.centerYAnchor.constraint(equalTo: inputBox.centerYAnchor),
            pasteBtn.trailingAnchor.constraint(equalTo: inputBox.trailingAnchor, constant: -2),
            pasteBtn.centerYAnchor.constraint(equalTo: inputBox.centerYAnchor),
            pasteBtn.heightAnchor.constraint(equalToConstant: 34),
            clearBtn.trailingAnchor.constraint(equalTo: inputBox.trailingAnchor, constant: -2),
            clearBtn.centerYAnchor.constraint(equalTo: inputBox.centerYAnchor),
            clearBtn.heightAnchor.constraint(equalToConstant: 34)
        ])
        pasteBtn.addAction(UIAction { [weak self] _ in self?.pasteTapped() }, for: .touchUpInside)
        clearBtn.addAction(UIAction { [weak self] _ in self?.clearTapped() }, for: .touchUpInside)
        column.addArrangedSubview(inputBox)

        // Ô kết quả + 3 nút (copy / thêm dưới / chèn)
        resultBox.layer.cornerRadius = 10
        resultBox.heightAnchor.constraint(equalToConstant: 40).isActive = true
        resultText.isEditable = false
        resultText.isSelectable = false
        resultText.backgroundColor = .clear
        resultText.font = .systemFont(ofSize: 17, weight: .medium)
        resultText.textContainerInset = UIEdgeInsets(top: 9, left: 6, bottom: 9, right: 100)
        resultText.showsVerticalScrollIndicator = false
        resultText.translatesAutoresizingMaskIntoConstraints = false
        resultBox.addSubview(resultText)
        statusLabel.font = .systemFont(ofSize: 14)
        statusLabel.numberOfLines = 1
        statusLabel.isUserInteractionEnabled = false
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        resultBox.addSubview(statusLabel)
        let actions = UIStackView(arrangedSubviews: [copyBtn, appendBtn, insertBtn])
        actions.axis = .horizontal
        actions.spacing = 0
        actions.translatesAutoresizingMaskIntoConstraints = false
        resultBox.addSubview(actions)
        NSLayoutConstraint.activate([
            resultText.topAnchor.constraint(equalTo: resultBox.topAnchor),
            resultText.bottomAnchor.constraint(equalTo: resultBox.bottomAnchor),
            resultText.leadingAnchor.constraint(equalTo: resultBox.leadingAnchor),
            resultText.trailingAnchor.constraint(equalTo: resultBox.trailingAnchor),
            statusLabel.leadingAnchor.constraint(equalTo: resultBox.leadingAnchor, constant: 13),
            statusLabel.trailingAnchor.constraint(equalTo: actions.leadingAnchor, constant: -4),
            statusLabel.centerYAnchor.constraint(equalTo: resultBox.centerYAnchor),
            actions.trailingAnchor.constraint(equalTo: resultBox.trailingAnchor, constant: -2),
            actions.centerYAnchor.constraint(equalTo: resultBox.centerYAnchor),
            actions.heightAnchor.constraint(equalToConstant: 34)
        ])
        copyBtn.addAction(UIAction { [weak self] _ in
            if let r = self?.result { self?.onCopy?(r) }
        }, for: .touchUpInside)
        appendBtn.addAction(UIAction { [weak self] _ in
            guard let self = self, let r = self.result else { return }
            self.onAppend?(self.buf, r, self.edited ? nil : self.prefill)
        }, for: .touchUpInside)
        insertBtn.addAction(UIAction { [weak self] _ in
            guard let self = self, let r = self.result else { return }
            self.onInsert?(r, self.edited ? nil : self.prefill)
        }, for: .touchUpInside)
        column.addArrangedSubview(resultBox)

        rebuildMenus()
        refreshTitles()
        updateInputUI()
        showStatus("Bản dịch hiện ở đây")
        recolor()
    }

    // MARK: Màu
    func recolor() {
        closeBtn.tintColor = Theme.text
        swapBtn.tintColor = Theme.text
        for b in [pasteBtn, clearBtn, copyBtn, appendBtn, insertBtn] { b.tintColor = Theme.secondaryText }
        insertBtn.tintColor = Theme.accent
        srcBtn.recolor(bg: Theme.chip, fg: Theme.text)
        tgtBtn.recolor(bg: Theme.accent, fg: .white)
        inputBox.backgroundColor = Theme.chip
        resultBox.backgroundColor = Theme.chip
        inputText.textColor = Theme.text
        resultText.textColor = Theme.text
        placeholder.textColor = Theme.secondaryText
        statusLabel.textColor = Theme.secondaryText
        caret.backgroundColor = Theme.accent
    }

    // MARK: Mở / đóng
    /// Gọi khi mở ô dịch. `prefill` = chữ bôi đen hoặc dòng đang gõ ở ô chat (nếu có).
    func start(prefill: Prefill?) {
        reset()
        self.prefill = prefill
        buf = prefill?.text ?? ""
        recolor()
        updateInputUI()
        startBlink()
        if !buf.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { translateNow() }
    }

    /// Xóa sạch ô nhập và kết quả.
    func reset() {
        pending?.cancel()
        task?.cancel()
        requestID += 1
        buf = ""
        edited = false
        prefill = nil
        result = nil
        detected = nil
        resolvedTarget = nil
        resultText.text = ""
        showStatus("Bản dịch hiện ở đây")
        refreshTitles()
        updateInputUI()
    }

    func stop() {
        pending?.cancel()
        task?.cancel()
        caret.layer.removeAllAnimations()
    }

    private func startBlink() {
        caret.layer.removeAllAnimations()
        let a = CABasicAnimation(keyPath: "opacity")
        a.fromValue = 1
        a.toValue = 0.1
        a.duration = 0.55
        a.autoreverses = true
        a.repeatCount = .infinity
        caret.layer.add(a, forKey: "blink")
    }

    // MARK: Nhận chữ từ phím bên dưới
    func insert(_ s: String) {
        buf += s
        edited = true
        textChanged()
    }

    /// Xóa `n` ký tự cuối rồi thêm `s` – một lần cập nhật (dùng khi Telex đổi dấu).
    func edit(delete n: Int, insert s: String) {
        if n > 0 { buf.removeLast(min(n, buf.count)) }
        buf += s
        edited = true
        textChanged()
    }

    func deleteBackward() {
        guard !buf.isEmpty else { return }
        buf.removeLast()
        edited = true
        textChanged()
    }

    /// Báo ngắn trong ô kết quả (thay cho thanh gợi ý đang ẩn).
    func flash(_ msg: String) {
        flashWork?.cancel()
        statusLabel.isHidden = false
        statusLabel.text = msg
        let w = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.statusLabel.isHidden = (self.result != nil)
            if self.result == nil { self.statusLabel.text = "Bản dịch hiện ở đây" }
        }
        flashWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: w)
    }

    private func pasteTapped() {
        guard let s = onPaste?(), !s.isEmpty else { return }
        buf += s
        edited = true
        textChanged()
    }

    private func clearTapped() {
        buf = ""
        edited = true
        textChanged()
    }

    // MARK: Cập nhật ô nhập
    private func updateInputUI() {
        inputText.text = buf
        placeholder.isHidden = !buf.isEmpty
        pasteBtn.isHidden = !buf.isEmpty
        clearBtn.isHidden = buf.isEmpty
        inputText.layoutIfNeeded()
        var r = inputText.caretRect(for: inputText.endOfDocument)
        if r.isNull || r.isInfinite || r.isEmpty { r = CGRect(x: 6, y: 9, width: 2, height: 20) }
        caret.frame = CGRect(x: r.minX, y: r.minY + 1, width: 2, height: max(r.height - 2, 18))
        inputText.scrollRectToVisible(caret.frame.insetBy(dx: 0, dy: -6), animated: false)
    }

    private func textChanged() {
        updateInputUI()
        pending?.cancel()
        if buf.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            requestID += 1
            task?.cancel()
            result = nil
            detected = nil
            resolvedTarget = nil
            resultText.text = ""
            showStatus("Bản dịch hiện ở đây")
            refreshTitles()
            return
        }
        // Dịch trực tiếp, chờ 0.35s sau phím cuối để không gọi mạng liên tục
        let w = DispatchWorkItem { [weak self] in self?.translateNow() }
        pending = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: w)
    }

    private func showStatus(_ s: String) {
        statusLabel.text = s
        statusLabel.isHidden = false
    }

    // MARK: Dịch
    private func translateNow(retried: Bool = false, forced: String? = nil) {
        let src = buf
        guard !src.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        var to = forced ?? targetCode
        if to == autoCode {
            // Tự động: Việt → Anh, ngôn ngữ khác → Việt
            let guess = sourceCode == autoCode ? Translator.detectOffline(src) : sourceCode
            to = Translator.isVietnamese(guess) ? "en" : "vi"
        }

        requestID += 1
        let id = requestID
        task?.cancel()
        if result == nil { showStatus("Đang dịch…") }

        task = Translator.translate(src, from: sourceCode, to: to) { [weak self] res in
            guard let self = self, id == self.requestID else { return }
            switch res {
            case .success(let r):
                // Máy đoán sai (vd tiếng Việt không dấu) thì dịch lại theo ngôn ngữ server phát hiện
                if self.targetCode == self.autoCode, self.sourceCode == self.autoCode, !retried, forced == nil {
                    let wanted = Translator.isVietnamese(r.detected) ? "en" : "vi"
                    if wanted != to { self.translateNow(retried: true, forced: wanted); return }
                }
                self.result = r.text
                self.detected = Translator.normalize(r.detected)
                self.resolvedTarget = to
                self.resultText.text = r.text
                self.statusLabel.isHidden = true
                self.refreshTitles()
            case .failure:
                self.result = nil
                self.resultText.text = ""
                self.showStatus("Không dịch được — kiểm tra mạng & Full Access")
            }
        }
    }

    // MARK: Ngôn ngữ
    private func refreshTitles() {
        var s = "Tự động"
        if sourceCode != autoCode { s = Translator.name(for: sourceCode) }
        else if let d = detected { s = Translator.name(for: d) + " · tự động" }
        srcBtn.set(title: s)

        var t = "Tự động"
        if targetCode != autoCode { t = Translator.name(for: targetCode) }
        else if let r = resolvedTarget { t = Translator.name(for: r) + " · tự động" }
        tgtBtn.set(title: t)
    }

    private func rebuildMenus() {
        var srcActions = [UIAction(title: "Tự động", state: sourceCode == autoCode ? .on : .off) { [weak self] _ in
            self?.setSource("auto")
        }]
        var tgtActions = [UIAction(title: "Tự động (Việt ↔ Anh)", state: targetCode == autoCode ? .on : .off) { [weak self] _ in
            self?.setTarget("auto")
        }]
        for l in Translator.languages {
            let code = l.code
            srcActions.append(UIAction(title: l.name, state: sourceCode == code ? .on : .off) { [weak self] _ in
                self?.setSource(code)
            })
            tgtActions.append(UIAction(title: l.name, state: targetCode == code ? .on : .off) { [weak self] _ in
                self?.setTarget(code)
            })
        }
        srcBtn.menu = UIMenu(children: srcActions)
        tgtBtn.menu = UIMenu(children: tgtActions)
    }

    private func setSource(_ code: String) {
        sourceCode = code
        Store.shared.translateSource = code
        detected = nil
        languagesChanged()
    }

    private func setTarget(_ code: String) {
        targetCode = code
        Store.shared.translateTarget = code
        resolvedTarget = nil
        languagesChanged()
    }

    private func languagesChanged() {
        rebuildMenus()
        refreshTitles()
        if !buf.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            result = nil
            resultText.text = ""
            translateNow()
        }
    }

    /// Đảo ngôn ngữ nguồn ↔ đích, và đưa bản dịch lên ô nhập.
    private func swapLanguages() {
        let oldSource = sourceCode == autoCode ? (detected ?? "vi") : sourceCode
        let oldTarget = targetCode == autoCode ? (resolvedTarget ?? "en") : targetCode
        sourceCode = oldTarget
        targetCode = oldSource
        Store.shared.translateSource = sourceCode
        Store.shared.translateTarget = targetCode
        detected = nil
        resolvedTarget = nil
        if let r = result, !r.isEmpty { buf = r; edited = true }
        result = nil
        resultText.text = ""
        rebuildMenus()
        refreshTitles()
        textChanged()
    }
}

// MARK: - Nút chọn ngôn ngữ (bấm là mở menu)
private final class LangButton: UIButton {
    private let label = UILabel()
    private let chevron = UIImageView(image: Icon.image(.chevronDown, size: 14))

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.font = .systemFont(ofSize: 14, weight: .semibold)
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.75
        label.isUserInteractionEnabled = false
        chevron.contentMode = .center
        chevron.isUserInteractionEnabled = false
        addSubview(label)
        addSubview(chevron)
        layer.cornerRadius = 15
        showsMenuAsPrimaryAction = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func set(title: String) { label.text = title }

    func recolor(bg: UIColor, fg: UIColor) {
        backgroundColor = bg
        label.textColor = fg
        chevron.tintColor = fg
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.7 : 1 }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        chevron.frame = CGRect(x: bounds.width - 22, y: 0, width: 16, height: bounds.height)
        label.frame = CGRect(x: 10, y: 0, width: max(0, bounds.width - 32), height: bounds.height)
    }
}

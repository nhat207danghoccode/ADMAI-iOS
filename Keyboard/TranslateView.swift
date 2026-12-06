import UIKit

/// Màn hình dịch: tự phát hiện ngôn ngữ, chọn ngôn ngữ đích, dịch chữ bôi đen / dòng đang gõ / clipboard.
final class TranslateView: UIView {

    struct Source {
        enum Kind { case selection, line, clipboard }
        var text: String
        var kind: Kind
    }

    // Bàn phím chính cung cấp / nhận dữ liệu
    var provideSource: (() -> Source?)?
    var onReplace: ((Source, String) -> Void)?
    var onAppend: ((Source, String) -> Void)?
    var onCopy: ((String) -> Void)?

    private let autoCode = "auto"
    private var target: String = Store.shared.translateTarget
    private var source: Source?
    private var result: String?
    private var requestID = 0

    private let chipStack = UIStackView()
    private let infoLabel = UILabel()
    private let resultView = UITextView()
    private var chipButtons: [(code: String, button: UIButton)] = []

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

        // Chọn ngôn ngữ đích
        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        chipStack.axis = .horizontal
        chipStack.spacing = 5
        chipStack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(chipStack)
        NSLayoutConstraint.activate([
            chipStack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            chipStack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            chipStack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            chipStack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            chipStack.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor)
        ])
        scroll.heightAnchor.constraint(equalToConstant: 30).isActive = true
        column.addArrangedSubview(scroll)

        var codes: [(String, String)] = [(autoCode, "Tự động")]
        codes += Translator.languages.map { ($0.code, $0.name) }
        for (code, title) in codes {
            let b = UIButton(type: .custom)
            b.setTitle(title, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
            b.layer.cornerRadius = 15
            b.contentEdgeInsets = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)
            b.addAction(UIAction { [weak self] _ in self?.selectTarget(code) }, for: .touchUpInside)
            chipButtons.append((code: code, button: b))
            chipStack.addArrangedSubview(b)
        }

        infoLabel.font = .systemFont(ofSize: 12, weight: .medium)
        infoLabel.numberOfLines = 1
        infoLabel.text = "Gõ hoặc bôi đen chữ rồi bấm Dịch"
        column.addArrangedSubview(infoLabel)

        resultView.isEditable = false
        resultView.font = .systemFont(ofSize: 16)
        resultView.layer.cornerRadius = 10
        resultView.textContainerInset = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
        column.addArrangedSubview(resultView)

        let buttons = UIStackView()
        buttons.axis = .horizontal
        buttons.spacing = 5
        buttons.distribution = .fillEqually
        buttons.heightAnchor.constraint(equalToConstant: 36).isActive = true
        let defs: [(String, Bool, () -> Void)] = [
            ("Dịch", true, { [weak self] in self?.translateNow() }),
            ("Thay thế", false, { [weak self] in self?.replace() }),
            ("Thêm dưới", false, { [weak self] in self?.append() }),
            ("Copy", false, { [weak self] in self?.copy() })
        ]
        for (title, primary, action) in defs {
            let b = UIButton(type: .custom)
            b.setTitle(title, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
            b.layer.cornerRadius = 9
            b.tag = primary ? 1 : 0
            b.addAction(UIAction { _ in action() }, for: .touchUpInside)
            buttons.addArrangedSubview(b)
        }
        column.addArrangedSubview(buttons)
        buttonRow = buttons

        recolor()
    }

    private var buttonRow: UIStackView?

    /// Áp màu theo giao diện hiện tại.
    func recolor() {
        for (code, b) in chipButtons {
            let selected = (code == target)
            b.backgroundColor = selected ? Theme.accent : Theme.chip
            b.setTitleColor(selected ? .white : Theme.text, for: .normal)
        }
        infoLabel.textColor = Theme.secondaryText
        resultView.backgroundColor = Theme.chip
        resultView.textColor = Theme.text
        buttonRow?.arrangedSubviews.compactMap { $0 as? UIButton }.forEach { b in
            b.backgroundColor = b.tag == 1 ? Theme.accent : Theme.function
            b.setTitleColor(b.tag == 1 ? .white : Theme.text, for: .normal)
        }
    }

    /// Gọi mỗi khi mở màn hình: tự dịch nếu có chữ bôi đen / dòng đang gõ.
    func activate() {
        recolor()
        if let s = provideSource?(), s.kind != .clipboard {
            let changed = (source?.text != s.text)
            if changed || result == nil { translateNow() }
        } else if result == nil {
            infoLabel.text = "Gõ hoặc bôi đen chữ rồi bấm Dịch (hoặc copy chữ rồi bấm Dịch)"
        }
    }

    private func selectTarget(_ code: String) {
        target = code
        Store.shared.translateTarget = code
        recolor()
        translateNow()
    }

    private func translateNow(retried: Bool = false, forcedTarget: String? = nil) {
        guard let src = provideSource?(),
              !src.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            infoLabel.text = "Chưa có chữ để dịch. Gõ hoặc bôi đen chữ trước."
            return
        }
        source = src
        let offline = Translator.detectOffline(src.text)
        var to = forcedTarget ?? target
        if to == autoCode { to = Translator.isVietnamese(offline) ? "en" : "vi" }

        requestID += 1
        let id = requestID
        infoLabel.text = "Đang dịch… (\(Translator.name(for: offline ?? "")) → \(Translator.name(for: to)))"

        Translator.translate(src.text, to: to) { [weak self] res in
            guard let self = self, id == self.requestID else { return }
            switch res {
            case .success(let r):
                // Chế độ tự động: nếu máy đoán sai (vd tiếng Việt không dấu), dịch lại theo ngôn ngữ server phát hiện
                if self.target == self.autoCode, !retried, forcedTarget == nil {
                    let detectedVi = Translator.isVietnamese(r.detected)
                    let wanted = detectedVi ? "en" : "vi"
                    if wanted != to { self.translateNow(retried: true, forcedTarget: wanted); return }
                }
                self.result = r.text
                self.resultView.text = r.text
                self.infoLabel.text = "Phát hiện: \(Translator.name(for: r.detected)) → \(Translator.name(for: to))"
            case .failure:
                self.result = nil
                self.resultView.text = ""
                self.infoLabel.text = "Không dịch được. Kiểm tra mạng và Cho phép truy cập đầy đủ."
            }
        }
    }

    private func replace() {
        guard let s = source, let r = result else { return }
        onReplace?(s, r)
    }

    private func append() {
        guard let s = source, let r = result else { return }
        onAppend?(s, r)
    }

    private func copy() {
        guard let r = result else { return }
        onCopy?(r)
    }
}

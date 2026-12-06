import UIKit

/// Bảng chỉnh giao diện: mẫu có sẵn, chọn màu từng phần, viền, bo góc, độ đặc, ảnh nền.
final class ThemeEditorView: UIView {

    /// Báo cho bàn phím áp giao diện mới (nil = về mặc định)
    var onChange: ((KBTheme?) -> Void)?
    var onPasteImage: (() -> Void)?
    var onRemoveImage: (() -> Void)?

    private var theme: KBTheme = ThemeStore.current ?? KBTheme.light
    private let content = UIStackView()
    private var swatchRows: [(path: WritableKeyPath<KBTheme, [Double]>, buttons: [UIButton])] = []

    private static let palette: [String] = [
        "#FFFFFF", "#F2F2F7", "#C7C7CC", "#8E8E93", "#48484A", "#000000",
        "#FF3B30", "#FF9500", "#FFCC00", "#34C759", "#00C7BE", "#32ADE6",
        "#007AFF", "#5856D6", "#AF52DE", "#FF2D55", "#FFD6E0", "#D6E6FF",
        "#D5F5E3", "#FFE0C2", "#1B2A49", "#7B1E3A", "#F5C84B", "#E6DDFB"
    ]

    override init(frame: CGRect) {
        super.init(frame: frame)
        build()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        build()
    }

    // MARK: Dựng giao diện
    private func build() {
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.showsVerticalScrollIndicator = false
        addSubview(scroll)
        content.axis = .vertical
        content.spacing = 8
        content.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(content)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: topAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            content.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            content.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -6),
            content.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 4),
            content.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -4),
            content.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -8)
        ])
        rebuildContent()
    }

    private func rebuildContent() {
        content.arrangedSubviews.forEach { $0.removeFromSuperview() }
        swatchRows = []

        // 1. Mẫu có sẵn
        content.addArrangedSubview(sectionLabel("Mẫu có sẵn"))
        let presetRow = hScroll(height: 34)
        for p in KBTheme.presets {
            let b = UIButton(type: .custom)
            b.setTitle(p.name, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
            b.setTitleColor(KBTheme.color(p.theme.text), for: .normal)
            b.backgroundColor = KBTheme.color(p.theme.key)
            b.layer.cornerRadius = 10
            b.layer.borderWidth = 2
            b.layer.borderColor = KBTheme.color(p.theme.accent).cgColor
            b.contentEdgeInsets = UIEdgeInsets(top: 0, left: 14, bottom: 0, right: 14)
            b.addAction(UIAction { [weak self] _ in
                guard let self = self else { return }
                var t = p.theme
                t.hasImage = self.theme.hasImage          // giữ ảnh nền đang dùng
                t.dim = self.theme.dim
                t.keyAlpha = self.theme.keyAlpha
                self.theme = t
                self.commit()
                self.refreshSwatches()
                self.rebuildContent()
            }, for: .touchUpInside)
            presetRow.stack.addArrangedSubview(b)
        }
        content.addArrangedSubview(presetRow.scroll)

        // 2. Màu từng phần
        let targets: [(String, WritableKeyPath<KBTheme, [Double]>)] = [
            ("Màu nền", \.bg), ("Màu phím chữ", \.key), ("Màu phím chức năng", \.fn),
            ("Màu chữ", \.text), ("Màu nhấn (phím Enter)", \.accent), ("Màu viền phím", \.border)
        ]
        for (title, path) in targets {
            content.addArrangedSubview(sectionLabel(title))
            let row = hScroll(height: 30)
            var buttons: [UIButton] = []
            for hex in ThemeEditorView.palette {
                let rgb = KBTheme.hex(hex)
                let b = UIButton(type: .custom)
                b.backgroundColor = KBTheme.color(rgb)
                b.layer.cornerRadius = 15
                b.layer.borderWidth = 1
                b.layer.borderColor = UIColor.gray.withAlphaComponent(0.5).cgColor
                b.widthAnchor.constraint(equalToConstant: 30).isActive = true
                b.addAction(UIAction { [weak self] _ in
                    guard let self = self else { return }
                    self.theme[keyPath: path] = rgb
                    self.commit()
                    self.refreshSwatches()
                }, for: .touchUpInside)
                row.stack.addArrangedSubview(b)
                buttons.append(b)
            }
            swatchRows.append((path: path, buttons: buttons))
            content.addArrangedSubview(row.scroll)
        }
        refreshSwatches()

        // 3. Thanh trượt
        content.addArrangedSubview(sliderRow("Độ dày viền", value: theme.borderWidth, min: 0, max: 4) { [weak self] v in
            self?.theme.borderWidth = v; self?.commit()
        })
        content.addArrangedSubview(sliderRow("Bo góc phím", value: theme.corner, min: 0, max: 20) { [weak self] v in
            self?.theme.corner = v; self?.commit()
        })
        content.addArrangedSubview(sliderRow("Độ đặc của phím", value: theme.keyAlpha, min: 0.15, max: 1) { [weak self] v in
            self?.theme.keyAlpha = v; self?.commit()
        })
        content.addArrangedSubview(sliderRow("Làm tối ảnh nền", value: theme.dim, min: 0, max: 0.8) { [weak self] v in
            self?.theme.dim = v; self?.commit()
        })

        // 4. Ảnh nền & đặt lại
        content.addArrangedSubview(sectionLabel("Ảnh nền: copy một ảnh trong Ảnh/Safari rồi bấm Dán ảnh"))
        let actions = UIStackView()
        actions.axis = .horizontal
        actions.spacing = 6
        actions.distribution = .fillEqually
        actions.heightAnchor.constraint(equalToConstant: 38).isActive = true
        let defs: [(String, UIColor, () -> Void)] = [
            ("📋 Dán ảnh nền", Theme.accent, { [weak self] in self?.onPasteImage?() }),
            ("Xóa ảnh", Theme.function, { [weak self] in
                guard let self = self else { return }
                self.theme.hasImage = false
                self.onRemoveImage?()
                self.commit()
            }),
            ("Mặc định", Theme.function, { [weak self] in
                guard let self = self else { return }
                self.theme = KBTheme.light
                self.onRemoveImage?()
                self.onChange?(nil)
                self.rebuildContent()
            })
        ]
        for (title, bg, action) in defs {
            let b = UIButton(type: .custom)
            b.setTitle(title, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
            b.setTitleColor(bg == Theme.accent ? .white : Theme.text, for: .normal)
            b.backgroundColor = bg
            b.layer.cornerRadius = 9
            b.addAction(UIAction { _ in action() }, for: .touchUpInside)
            actions.addArrangedSubview(b)
        }
        content.addArrangedSubview(actions)
    }

    /// Bàn phím gọi sau khi dán ảnh thành công để đồng bộ trạng thái.
    func imageDidChange(hasImage: Bool) {
        theme.hasImage = hasImage
        commit()
    }

    private func commit() {
        onChange?(theme)
        retint()
    }

    /// Đổi màu chữ của các nhãn theo giao diện vừa áp (không dựng lại để không làm giật thanh trượt).
    private func retint() {
        for v in content.arrangedSubviews {
            if let l = v as? UILabel {
                l.textColor = Theme.secondaryText
            } else if let s = v as? UIStackView {
                for sub in s.arrangedSubviews {
                    if let l = sub as? UILabel { l.textColor = Theme.text }
                    if let b = sub as? UIButton {
                        let isPrimary = b.title(for: .normal)?.hasPrefix("📋") ?? false
                        b.backgroundColor = isPrimary ? Theme.accent : Theme.function
                        b.setTitleColor(isPrimary ? .white : Theme.text, for: .normal)
                    }
                }
            }
        }
    }

    private func refreshSwatches() {
        for row in swatchRows {
            let current = theme[keyPath: row.path]
            for (i, b) in row.buttons.enumerated() {
                let rgb = KBTheme.hex(ThemeEditorView.palette[i])
                let same = zip(rgb, current).allSatisfy { abs($0 - $1) < 0.01 }
                b.layer.borderWidth = same ? 3 : 1
                b.layer.borderColor = same ? Theme.accent.cgColor : UIColor.gray.withAlphaComponent(0.5).cgColor
            }
        }
    }

    // MARK: Thành phần nhỏ
    private func sectionLabel(_ text: String) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 12, weight: .semibold)
        l.textColor = Theme.secondaryText
        l.numberOfLines = 0
        return l
    }

    private func hScroll(height: CGFloat) -> (scroll: UIScrollView, stack: UIStackView) {
        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        let stack = UIStackView()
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
        return (scroll, stack)
    }

    private func sliderRow(_ title: String, value: Double, min lo: Double, max hi: Double,
                           onChange: @escaping (Double) -> Void) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 8
        row.alignment = .center
        let l = UILabel()
        l.text = title
        l.font = .systemFont(ofSize: 13, weight: .medium)
        l.textColor = Theme.text
        l.widthAnchor.constraint(equalToConstant: 118).isActive = true
        let s = UISlider()
        s.minimumValue = Float(lo)
        s.maximumValue = Float(hi)
        s.value = Float(value)
        s.addAction(UIAction { [weak s] _ in
            if let s = s { onChange(Double(s.value)) }
        }, for: .valueChanged)
        row.addArrangedSubview(l)
        row.addArrangedSubview(s)
        return row
    }
}

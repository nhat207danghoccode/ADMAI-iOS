import UIKit

/// Bảng chọn thay cho phần phím chữ: Emoji · Ký tự đặc biệt · Kaomoji · Sticker · Phông · (Dịch) · Giao diện · Cài đặt.
/// Nhẹ hơn bản cũ: ô lưới tự chia khung (không Auto Layout), không co chữ tự động ở ô emoji, nút dùng icon SVG.
final class PickerPanel: UIView, UICollectionViewDataSource, UICollectionViewDelegate {

    enum Mode: Int { case emoji, symbols, kaomoji, sticker, font, theme, settings }

    // Callback cho bàn phím chính
    var onInsert: ((String) -> Void)?
    var onSticker: ((Library.Sticker) -> Void)?
    var onFont: ((FancyText.Style) -> Void)?
    var onSettingChanged: ((String) -> Void)?
    var onBack: (() -> Void)?
    var onTranslate: (() -> Void)?
    var onDeleteDown: (() -> Void)?
    var onDeleteUp: (() -> Void)?

    private(set) var mode: Mode = .emoji
    private var category = 0

    private struct Item {
        var text: String
        var caption: String? = nil
        var icon: IconName? = nil
        var iconOn = false
    }
    private var items: [Item] = []
    private var cachedCategories: [Library.Category] = []

    private let settingsList: [(key: String, title: String)] = [
        ("haptic", "Rung khi gõ phím"),
        ("autoCap", "Tự viết hoa đầu câu"),
        ("dotSpace", "Bấm cách 2 lần = dấu chấm"),
        ("telex", "Gõ Telex (tắt = gõ tiếng Anh)")
    ]

    /// Thanh dưới: (icon, chế độ) – chế độ nil = mở ô dịch
    private let tabs: [(icon: IconName, mode: Mode?)] = [
        (.smile, .emoji), (.omega, .symbols), (.kaomoji, .kaomoji), (.sticker, .sticker),
        (.fontAa, .font), (.translate, nil), (.palette, .theme), (.sliders, .settings)
    ]

    private let catScroll = UIScrollView()
    private let catStack = UIStackView()
    private var catButtons: [UIButton] = []
    private var collection: UICollectionView!
    private let flow = UICollectionViewFlowLayout()
    private let modeStack = UIStackView()
    private var modeButtons: [UIButton] = []
    private var lastWidth: CGFloat = 0
    private var backButton: UIButton?
    private var deleteButton: UIButton?

    /// Bảng chỉnh giao diện (bàn phím chính gắn callback)
    let themeView = ThemeEditorView()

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

        // Thanh danh mục
        catScroll.showsHorizontalScrollIndicator = false
        catStack.axis = .horizontal
        catStack.spacing = 4
        catStack.translatesAutoresizingMaskIntoConstraints = false
        catScroll.addSubview(catStack)
        NSLayoutConstraint.activate([
            catStack.topAnchor.constraint(equalTo: catScroll.contentLayoutGuide.topAnchor),
            catStack.bottomAnchor.constraint(equalTo: catScroll.contentLayoutGuide.bottomAnchor),
            catStack.leadingAnchor.constraint(equalTo: catScroll.contentLayoutGuide.leadingAnchor),
            catStack.trailingAnchor.constraint(equalTo: catScroll.contentLayoutGuide.trailingAnchor),
            catStack.heightAnchor.constraint(equalTo: catScroll.frameLayoutGuide.heightAnchor)
        ])
        catScroll.heightAnchor.constraint(equalToConstant: 34).isActive = true
        column.addArrangedSubview(catScroll)

        // Lưới nội dung
        flow.minimumInteritemSpacing = 0
        flow.minimumLineSpacing = 0
        collection = UICollectionView(frame: .zero, collectionViewLayout: flow)
        collection.backgroundColor = .clear
        collection.dataSource = self
        collection.delegate = self
        collection.register(GridCell.self, forCellWithReuseIdentifier: "cell")
        collection.showsVerticalScrollIndicator = false
        collection.delaysContentTouches = false
        collection.isPrefetchingEnabled = false
        column.addArrangedSubview(collection)
        themeView.isHidden = true
        column.addArrangedSubview(themeView)

        // Thanh dưới: bàn phím | các chế độ | xóa
        let bottom = UIStackView()
        bottom.axis = .horizontal
        bottom.spacing = 4
        bottom.heightAnchor.constraint(equalToConstant: 40).isActive = true

        let back = barButton(icon: .keyboard, bg: Theme.function)
        back.widthAnchor.constraint(equalToConstant: 50).isActive = true
        back.addAction(UIAction { [weak self] _ in self?.onBack?() }, for: .touchUpInside)
        bottom.addArrangedSubview(back)
        backButton = back

        modeStack.axis = .horizontal
        modeStack.distribution = .fillEqually
        modeStack.spacing = 2
        for (i, t) in tabs.enumerated() {
            let b = barButton(icon: t.icon, bg: .clear)
            b.addAction(UIAction { [weak self] _ in
                guard let self = self else { return }
                if let m = t.mode { self.setMode(m) } else { self.onTranslate?() }
            }, for: .touchUpInside)
            b.tag = i
            modeButtons.append(b)
            modeStack.addArrangedSubview(b)
        }
        bottom.addArrangedSubview(modeStack)

        let del = barButton(icon: .backspace, bg: Theme.function)
        del.widthAnchor.constraint(equalToConstant: 46).isActive = true
        del.addAction(UIAction { [weak self] _ in self?.onDeleteDown?() }, for: .touchDown)
        del.addAction(UIAction { [weak self] _ in self?.onDeleteUp?() },
                      for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit])
        bottom.addArrangedSubview(del)
        deleteButton = del
        column.addArrangedSubview(bottom)
    }

    private func barButton(icon: IconName, bg: UIColor) -> UIButton {
        let b = UIButton(type: .custom)
        b.setImage(Icon.image(icon, size: 22), for: .normal)
        b.tintColor = Theme.text
        b.backgroundColor = bg
        b.layer.cornerRadius = 9
        b.layer.cornerCurve = .continuous
        return b
    }

    private func updateTabHighlight() {
        for (i, b) in modeButtons.enumerated() {
            b.backgroundColor = (tabs[i].mode == mode) ? Theme.chip : .clear
            b.tintColor = (tabs[i].mode == mode) ? Theme.accent : Theme.text
        }
    }

    // MARK: Chế độ & danh mục
    func setMode(_ m: Mode) {
        mode = m
        category = 0
        collection.isHidden = (m == .theme)
        themeView.isHidden = (m != .theme)
        updateTabHighlight()
        reloadCategories()
        applyItemSize()
        reloadGrid()
    }

    /// Áp lại màu sau khi đổi giao diện.
    func recolor() {
        backButton?.backgroundColor = Theme.function
        backButton?.tintColor = Theme.text
        deleteButton?.backgroundColor = Theme.function
        deleteButton?.tintColor = Theme.text
        updateTabHighlight()
        refresh()
    }

    /// Gọi mỗi khi bảng được mở lại (emoji gần đây có thể đã thay đổi).
    func refresh() {
        reloadCategories()
        reloadGrid()
    }

    private func categories() -> [Library.Category] {
        switch mode {
        case .emoji:
            var c = Library.emoji
            let recent = Store.shared.recentEmoji
            if !recent.isEmpty { c.insert(Library.Category(icon: "🕘", name: "Gần đây", items: recent), at: 0) }
            return c
        case .symbols:
            return Library.symbols
        default:
            return []
        }
    }

    private func reloadCategories() {
        cachedCategories = categories()
        catStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        catButtons = []
        catScroll.isHidden = cachedCategories.isEmpty
        for (i, c) in cachedCategories.enumerated() {
            let b = UIButton(type: .custom)
            b.setTitle(c.icon, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 20)
            b.layer.cornerRadius = 8
            b.widthAnchor.constraint(equalToConstant: 42).isActive = true
            b.addAction(UIAction { [weak self] _ in
                guard let self = self, self.category != i else { return }
                self.category = i
                self.highlightCategory()   // chỉ đổi màu nút, không dựng lại thanh danh mục
                self.reloadGrid()
            }, for: .touchUpInside)
            catButtons.append(b)
            catStack.addArrangedSubview(b)
        }
        highlightCategory()
    }

    private func highlightCategory() {
        for (i, b) in catButtons.enumerated() {
            b.backgroundColor = (i == category) ? Theme.chip : .clear
        }
    }

    private static var fontPreview: [Item] = []

    private func reloadGrid() {
        switch mode {
        case .emoji, .symbols:
            if cachedCategories.isEmpty { items = [] } else {
                let i = min(category, cachedCategories.count - 1)
                items = cachedCategories[i].items.map { Item(text: $0) }
            }
        case .kaomoji:
            items = Library.kaomoji.map { Item(text: $0) }
        case .sticker:
            items = Library.stickers.map { Item(text: $0.emoji, caption: $0.caption.isEmpty ? nil : $0.caption) }
        case .font:
            if PickerPanel.fontPreview.isEmpty {
                PickerPanel.fontPreview = FancyText.styles.map { st -> Item in
                    if case .reset = st.mode { return Item(text: "Aa → aa", caption: st.name) }
                    return Item(text: FancyText.apply(st, to: "Hello Việt Nam"), caption: st.name)
                }
            }
            items = PickerPanel.fontPreview
        case .theme:
            items = []
        case .settings:
            items = settingsList.map { s in
                let on = Store.shared.flag(s.key)
                return Item(text: s.title, caption: nil, icon: on ? .checkCircle : .circle, iconOn: on)
            }
        }
        collection.reloadData()
        collection.setContentOffset(.zero, animated: false)
    }

    // MARK: Kích thước ô theo chế độ
    private var columns: Int {
        switch mode {
        case .emoji, .symbols: return 8
        case .kaomoji: return 2
        case .sticker: return 4
        case .font: return 2
        case .settings, .theme: return 1
        }
    }

    private var rowHeight: CGFloat {
        switch mode {
        case .emoji: return 42
        case .symbols: return 40
        case .kaomoji: return 40
        case .sticker: return 66
        case .font: return 52
        case .settings, .theme: return 46
        }
    }

    private var cellFont: UIFont {
        switch mode {
        case .emoji: return .systemFont(ofSize: 28)
        case .symbols: return .systemFont(ofSize: 24)
        case .kaomoji: return .systemFont(ofSize: 15)
        case .sticker: return .systemFont(ofSize: 30)
        case .font: return .systemFont(ofSize: 15)
        case .settings, .theme: return .systemFont(ofSize: 16)
        }
    }

    private func applyItemSize() {
        let w = max(collection.bounds.width, 300)
        let size = CGSize(width: floor(w / CGFloat(columns)), height: rowHeight)
        if flow.itemSize != size {
            flow.itemSize = size
            flow.invalidateLayout()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if collection.bounds.width != lastWidth {
            lastWidth = collection.bounds.width
            applyItemSize()
        }
    }

    // MARK: UICollectionView
    func collectionView(_ cv: UICollectionView, numberOfItemsInSection section: Int) -> Int { items.count }

    func collectionView(_ cv: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = cv.dequeueReusableCell(withReuseIdentifier: "cell", for: indexPath) as! GridCell
        let it = items[indexPath.item]
        let shrink = (mode == .kaomoji || mode == .font || mode == .sticker)
        cell.configure(text: it.text, caption: it.caption, font: cellFont,
                       leftAligned: mode == .settings, shrink: shrink,
                       icon: it.icon, iconOn: it.iconOn)
        return cell
    }

    func collectionView(_ cv: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let i = indexPath.item
        guard i < items.count else { return }
        switch mode {
        case .emoji:
            let e = items[i].text
            Store.shared.addRecentEmoji(e)
            onInsert?(e)
        case .symbols, .kaomoji:
            onInsert?(items[i].text)
        case .sticker:
            if i < Library.stickers.count { onSticker?(Library.stickers[i]) }
        case .font:
            if i < FancyText.styles.count { onFont?(FancyText.styles[i]) }
        case .theme:
            break
        case .settings:
            let key = settingsList[i].key
            Store.shared.setFlag(key, !Store.shared.flag(key))
            onSettingChanged?(key)
            reloadGrid()
        }
    }
}

// MARK: - Ô trong lưới (tự chia khung, không Auto Layout)
private final class GridCell: UICollectionViewCell {
    private let label = UILabel()
    private let iconView = UIImageView()
    private var hasIcon = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.cornerRadius = 8
        label.numberOfLines = 0
        label.textAlignment = .center
        iconView.contentMode = .center
        contentView.addSubview(label)
        contentView.addSubview(iconView)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var isHighlighted: Bool {
        didSet { contentView.backgroundColor = isHighlighted ? Theme.keyPressed : .clear }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let b = contentView.bounds
        if hasIcon {
            iconView.frame = CGRect(x: 10, y: (b.height - 24) / 2, width: 24, height: 24)
            label.frame = CGRect(x: 42, y: 0, width: max(0, b.width - 50), height: b.height)
        } else {
            label.frame = b.insetBy(dx: 4, dy: 0)
        }
    }

    func configure(text: String, caption: String?, font: UIFont, leftAligned: Bool, shrink: Bool,
                   icon: IconName?, iconOn: Bool) {
        hasIcon = icon != nil
        iconView.isHidden = !hasIcon
        if let icon = icon {
            iconView.image = Icon.image(icon, size: 22)
            iconView.tintColor = iconOn ? Theme.accent : Theme.secondaryText
        }
        label.textAlignment = leftAligned ? .left : .center
        label.adjustsFontSizeToFitWidth = shrink
        label.minimumScaleFactor = shrink ? 0.6 : 1
        if let cap = caption {
            let s = NSMutableAttributedString(string: text, attributes: [
                .font: font, .foregroundColor: Theme.text
            ])
            s.append(NSAttributedString(string: "\n" + cap, attributes: [
                .font: UIFont.systemFont(ofSize: 10, weight: .medium),
                .foregroundColor: Theme.secondaryText
            ]))
            label.attributedText = s
        } else {
            label.attributedText = nil
            label.text = text
            label.font = font
            label.textColor = Theme.text
        }
        setNeedsLayout()
    }
}

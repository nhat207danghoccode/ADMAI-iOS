import UIKit

/// Bảng chọn thay cho phần phím chữ: Emoji · Ký tự đặc biệt · Kaomoji · Sticker · Phông · Cài đặt.
final class PickerPanel: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {

    enum Mode: Int, CaseIterable { case emoji, symbols, kaomoji, sticker, font, translate, theme, settings }

    // Callback cho bàn phím chính
    var onInsert: ((String) -> Void)?
    var onSticker: ((Library.Sticker) -> Void)?
    var onFont: ((FancyText.Style) -> Void)?
    var onSettingChanged: ((String) -> Void)?
    var onBack: (() -> Void)?
    var onDeleteDown: (() -> Void)?
    var onDeleteUp: (() -> Void)?

    private(set) var mode: Mode = .emoji
    private var category = 0
    private var items: [(text: String, caption: String?)] = []

    private let settingsList: [(key: String, title: String)] = [
        ("haptic", "Rung khi gõ phím"),
        ("autoCap", "Tự viết hoa đầu câu"),
        ("dotSpace", "Bấm cách 2 lần = dấu chấm"),
        ("telex", "Gõ Telex (tắt = gõ tiếng Anh)")
    ]

    private let catScroll = UIScrollView()
    private let catStack = UIStackView()
    private var collection: UICollectionView!
    private let modeStack = UIStackView()
    private var modeButtons: [UIButton] = []
    private var lastWidth: CGFloat = 0
    private var backButton: UIButton?
    private var deleteButton: UIButton?

    /// Màn dịch và bảng chỉnh giao diện (bàn phím chính gắn callback)
    let translateView = TranslateView()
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
        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 0
        layout.minimumLineSpacing = 0
        collection = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collection.backgroundColor = .clear
        collection.dataSource = self
        collection.delegate = self
        collection.register(GridCell.self, forCellWithReuseIdentifier: "cell")
        collection.showsVerticalScrollIndicator = false
        collection.delaysContentTouches = false
        column.addArrangedSubview(collection)
        translateView.isHidden = true
        themeView.isHidden = true
        column.addArrangedSubview(translateView)
        column.addArrangedSubview(themeView)

        // Thanh dưới: ABC | các chế độ | xóa
        let bottom = UIStackView()
        bottom.axis = .horizontal
        bottom.spacing = 4
        bottom.heightAnchor.constraint(equalToConstant: 40).isActive = true

        let back = barButton("ABC", bg: Theme.function)
        back.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        back.widthAnchor.constraint(equalToConstant: 50).isActive = true
        back.addAction(UIAction { [weak self] _ in self?.onBack?() }, for: .touchUpInside)
        bottom.addArrangedSubview(back)
        backButton = back

        modeStack.axis = .horizontal
        modeStack.distribution = .fillEqually
        modeStack.spacing = 2
        let titles: [Mode: String] = [.emoji: "😀", .symbols: "Ω", .kaomoji: "ツ", .sticker: "🖼️", .font: "Aa", .translate: "🌐", .theme: "🎨", .settings: "⚙️"]
        for m in Mode.allCases {
            let b = barButton(titles[m] ?? "?", bg: .clear)
            b.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
            b.addAction(UIAction { [weak self] _ in self?.setMode(m) }, for: .touchUpInside)
            modeButtons.append(b)
            modeStack.addArrangedSubview(b)
        }
        bottom.addArrangedSubview(modeStack)

        let del = barButton("⌫", bg: Theme.function)
        del.titleLabel?.font = .systemFont(ofSize: 19)
        del.widthAnchor.constraint(equalToConstant: 46).isActive = true
        del.addAction(UIAction { [weak self] _ in self?.onDeleteDown?() }, for: .touchDown)
        del.addAction(UIAction { [weak self] _ in self?.onDeleteUp?() },
                      for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit])
        bottom.addArrangedSubview(del)
        deleteButton = del
        column.addArrangedSubview(bottom)

        setMode(.emoji)
    }

    private func barButton(_ title: String, bg: UIColor) -> UIButton {
        let b = UIButton(type: .custom)
        b.setTitle(title, for: .normal)
        b.setTitleColor(Theme.text, for: .normal)
        b.backgroundColor = bg
        b.layer.cornerRadius = 9
        return b
    }

    // MARK: Chế độ & danh mục
    func setMode(_ m: Mode) {
        mode = m
        category = 0
        for (i, b) in modeButtons.enumerated() {
            b.backgroundColor = (i == m.rawValue) ? Theme.chip : .clear
        }
        let custom = (m == .translate || m == .theme)
        collection.isHidden = custom
        translateView.isHidden = (m != .translate)
        themeView.isHidden = (m != .theme)
        reloadCategories()
        reloadGrid()
        if m == .translate { translateView.activate() }
    }

    /// Áp lại màu sau khi đổi giao diện.
    func recolor() {
        backButton?.backgroundColor = Theme.function
        backButton?.setTitleColor(Theme.text, for: .normal)
        deleteButton?.backgroundColor = Theme.function
        deleteButton?.setTitleColor(Theme.text, for: .normal)
        for (i, b) in modeButtons.enumerated() {
            b.backgroundColor = (i == mode.rawValue) ? Theme.chip : .clear
            b.setTitleColor(Theme.text, for: .normal)
        }
        translateView.recolor()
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
        catStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let cats = categories()
        catScroll.isHidden = cats.isEmpty
        for (i, c) in cats.enumerated() {
            let b = UIButton(type: .custom)
            b.setTitle(c.icon, for: .normal)
            b.setTitleColor(Theme.text, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 20)
            b.backgroundColor = (i == category) ? Theme.chip : .clear
            b.layer.cornerRadius = 8
            b.widthAnchor.constraint(equalToConstant: 42).isActive = true
            b.addAction(UIAction { [weak self] _ in
                guard let self = self else { return }
                self.category = i
                self.reloadCategories()
                self.reloadGrid()
            }, for: .touchUpInside)
            catStack.addArrangedSubview(b)
        }
    }

    private func reloadGrid() {
        switch mode {
        case .emoji, .symbols:
            let cats = categories()
            if cats.isEmpty { items = [] } else {
                let i = min(category, cats.count - 1)
                items = cats[i].items.map { (text: $0, caption: nil) }
            }
        case .kaomoji:
            items = Library.kaomoji.map { (text: $0, caption: nil) }
        case .sticker:
            items = Library.stickers.map { (text: $0.emoji, caption: $0.caption.isEmpty ? nil : $0.caption) }
        case .font:
            items = FancyText.styles.map { st in
                if case .reset = st.mode { return (text: "Aa → aa", caption: st.name) }
                return (text: FancyText.apply(st, to: "Hello Việt Nam"), caption: st.name)
            }
        case .translate, .theme:
            items = []
        case .settings:
            items = settingsList.map { s in
                (text: (Store.shared.flag(s.key) ? "✅  " : "⬜️  ") + s.title, caption: nil)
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
        case .settings, .translate, .theme: return 1
        }
    }

    private var rowHeight: CGFloat {
        switch mode {
        case .emoji: return 42
        case .symbols: return 40
        case .kaomoji: return 40
        case .sticker: return 66
        case .font: return 52
        case .settings, .translate, .theme: return 46
        }
    }

    private var cellFont: UIFont {
        switch mode {
        case .emoji: return .systemFont(ofSize: 28)
        case .symbols: return .systemFont(ofSize: 24)
        case .kaomoji: return .systemFont(ofSize: 15)
        case .sticker: return .systemFont(ofSize: 30)
        case .font: return .systemFont(ofSize: 15)
        case .settings, .translate, .theme: return .systemFont(ofSize: 16)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if collection.bounds.width != lastWidth {
            lastWidth = collection.bounds.width
            collection.collectionViewLayout.invalidateLayout()
        }
    }

    // MARK: UICollectionView
    func collectionView(_ cv: UICollectionView, numberOfItemsInSection section: Int) -> Int { items.count }

    func collectionView(_ cv: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = cv.dequeueReusableCell(withReuseIdentifier: "cell", for: indexPath) as! GridCell
        let it = items[indexPath.item]
        cell.configure(text: it.text, caption: it.caption, font: cellFont,
                       leftAligned: mode == .settings)
        return cell
    }

    func collectionView(_ cv: UICollectionView, layout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize {
        let w = max(cv.bounds.width, 300)
        return CGSize(width: floor(w / CGFloat(columns)), height: rowHeight)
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
        case .translate, .theme:
            break
        case .settings:
            let key = settingsList[i].key
            Store.shared.setFlag(key, !Store.shared.flag(key))
            onSettingChanged?(key)
            reloadGrid()
        }
    }
}

// MARK: - Ô trong lưới
private final class GridCell: UICollectionViewCell {
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.cornerRadius = 8
        label.numberOfLines = 0
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.6
        label.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 4),
            label.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -4),
            label.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            label.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor),
            label.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var isHighlighted: Bool {
        didSet { contentView.backgroundColor = isHighlighted ? Theme.keyPressed : .clear }
    }

    func configure(text: String, caption: String?, font: UIFont, leftAligned: Bool) {
        label.textAlignment = leftAligned ? .left : .center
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
    }
}

import UIKit

/// Bảng chọn thay cho phần phím chữ: Emoji · Ký tự đặc biệt · Kaomoji · Sticker · Phông · (Dịch) · Giao diện · Cài đặt.
/// Nhẹ hơn bản cũ: ô lưới tự chia khung (không Auto Layout), không co chữ tự động ở ô emoji, nút dùng icon SVG.
final class PickerPanel: UIView, UICollectionViewDataSource, UICollectionViewDelegate, UIGestureRecognizerDelegate {

    enum Mode: Int { case emoji, symbols, kaomoji, sticker, font, clips, words, theme, settings }

    // Callback cho bàn phím chính
    var onInsert: ((String) -> Void)?
    /// Chọn 1 mục trong kho copy / từ khóa: chèn rồi đóng bảng
    var onPick: ((String) -> Void)?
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
        var iconTint: UIColor? = nil
        var payload: String? = nil          // nội dung chèn (kho copy / từ khóa)
        var onDelete: (() -> Void)? = nil   // có nút xóa ở cuối dòng
    }
    private var items: [Item] = []
    private var cachedCategories: [Library.Category] = []

    private let settingsList: [(key: String, title: String)] = [
        ("haptic", "Rung khi gõ phím"),
        ("autoCap", "Tự viết hoa đầu câu"),
        ("dotSpace", "Bấm cách 2 lần = dấu chấm"),
        ("telex", "Gõ Telex (tắt = gõ tiếng Anh)"),
        ("autoClip", "Tự lưu nội dung đã copy")
    ]

    /// Thanh dưới: (icon, chế độ) – chế độ nil = mở ô dịch
    private let tabs: [(icon: IconName, mode: Mode?)] = [
        (.smile, .emoji), (.omega, .symbols), (.kaomoji, .kaomoji), (.sticker, .sticker),
        (.fontAa, .font), (.clipboard, .clips), (.star, .words),
        (.translate, nil), (.palette, .theme), (.sliders, .settings)
    ]

    /// Thứ tự khi vuốt ngang qua lại giữa các mục (bỏ qua Giao diện vì có thanh trượt)
    private var swipeOrder: [Mode] { tabs.compactMap { $0.mode }.filter { $0 != .theme } }

    private let catScroll = UIScrollView()
    private let catStack = UIStackView()
    private var catButtons: [UIButton] = []
    private var collection: UICollectionView!
    private let flow = UICollectionViewFlowLayout()
    private let modeScroll = UIScrollView()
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
        // Vuốt ngang để chuyển nhóm emoji / chuyển mục (dùng pan nên chỉ cần kéo nhẹ là đổi, không cần vuốt mạnh)
        let pan = UIPanGestureRecognizer(target: self, action: #selector(panned(_:)))
        pan.delegate = self
        pan.cancelsTouchesInView = false
        collection.addGestureRecognizer(pan)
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

        modeScroll.showsHorizontalScrollIndicator = false
        modeScroll.setContentHuggingPriority(.defaultLow, for: .horizontal)
        modeStack.axis = .horizontal
        modeStack.spacing = 2
        modeStack.translatesAutoresizingMaskIntoConstraints = false
        modeScroll.addSubview(modeStack)
        NSLayoutConstraint.activate([
            modeStack.topAnchor.constraint(equalTo: modeScroll.contentLayoutGuide.topAnchor),
            modeStack.bottomAnchor.constraint(equalTo: modeScroll.contentLayoutGuide.bottomAnchor),
            modeStack.leadingAnchor.constraint(equalTo: modeScroll.contentLayoutGuide.leadingAnchor),
            modeStack.trailingAnchor.constraint(equalTo: modeScroll.contentLayoutGuide.trailingAnchor),
            modeStack.heightAnchor.constraint(equalTo: modeScroll.frameLayoutGuide.heightAnchor)
        ])
        for (i, t) in tabs.enumerated() {
            let b = barButton(icon: t.icon, bg: .clear)
            b.widthAnchor.constraint(equalToConstant: 40).isActive = true
            b.addAction(UIAction { [weak self] _ in
                guard let self = self else { return }
                if let m = t.mode { self.setMode(m) } else { self.onTranslate?() }
            }, for: .touchUpInside)
            b.tag = i
            modeButtons.append(b)
            modeStack.addArrangedSubview(b)
        }
        bottom.addArrangedSubview(modeScroll)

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
    func setMode(_ m: Mode, startAtEnd: Bool = false) {
        mode = m
        category = 0
        collection.isHidden = (m == .theme)
        themeView.isHidden = (m != .theme)
        updateTabHighlight()
        reloadCategories()
        if startAtEnd, !cachedCategories.isEmpty {      // vuốt lùi: vào nhóm cuối của mục trước
            category = cachedCategories.count - 1
            highlightCategory()
        }
        applyItemSize()
        reloadGrid()
        DispatchQueue.main.async { [weak self] in
            self?.revealTab()
            self?.revealCategory()
        }
    }

    /// Kho copy vừa có mục mới (tự lưu) → làm mới nếu đang mở.
    func clipsChanged() {
        if mode == .clips { reloadGrid(keepOffset: true) }
    }

    // MARK: Vuốt ngang
    func gestureRecognizer(_ g: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

    private var swipeDone = false

    /// Kéo ngang quá ~24pt (hoặc vuốt nhanh) là chuyển ngay, không đợi nhấc tay.
    @objc private func panned(_ g: UIPanGestureRecognizer) {
        switch g.state {
        case .began:
            swipeDone = false
        case .changed:
            guard !swipeDone else { return }
            let t = g.translation(in: self)
            if abs(t.x) > 24, abs(t.x) > abs(t.y) * 1.2 {
                swipeDone = true
                step(t.x < 0 ? 1 : -1)
            }
        case .ended:
            guard !swipeDone else { return }
            let v = g.velocity(in: self)
            if abs(v.x) > 280, abs(v.x) > abs(v.y) * 1.2 {
                swipeDone = true
                step(v.x < 0 ? 1 : -1)
            }
        default:
            break
        }
    }

    /// d = +1: sang phải (nhóm/mục kế tiếp), -1: về trước.
    private func step(_ d: Int) {
        let n = cachedCategories.count
        if n > 0, category + d >= 0, category + d < n {
            category += d
            highlightCategory()
            revealCategory()
            reloadGrid()
            slide(d)
            return
        }
        let order = swipeOrder
        guard let idx = order.firstIndex(of: mode), order.indices.contains(idx + d) else { return }
        setMode(order[idx + d], startAtEnd: d < 0)
        slide(d)
    }

    private func slide(_ d: Int) {
        collection.layer.removeAllAnimations()
        collection.transform = CGAffineTransform(translationX: CGFloat(d) * 70, y: 0)
        collection.alpha = 0.2
        UIView.animate(withDuration: 0.2, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
            self.collection.transform = .identity
            self.collection.alpha = 1
        }
    }

    private func revealTab() {
        guard let i = tabs.firstIndex(where: { $0.mode == mode }), i < modeButtons.count else { return }
        let f = modeButtons[i].frame
        guard f.width > 0 else { return }
        modeScroll.scrollRectToVisible(f.insetBy(dx: -44, dy: 0), animated: true)
    }

    private func revealCategory() {
        guard category < catButtons.count else { return }
        let f = catButtons[category].frame
        guard f.width > 0 else { return }
        catScroll.scrollRectToVisible(f.insetBy(dx: -50, dy: 0), animated: true)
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

    private func reloadGrid(keepOffset: Bool = false) {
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
        case .clips:
            let clips = Store.shared.clips
            if clips.isEmpty {
                let msg = Store.shared.flag("autoClip")
                    ? "Chưa có gì. Cứ copy chữ ở đâu cũng được, bàn phím tự lưu vào đây."
                    : "Chưa có gì. Bật “Tự lưu nội dung đã copy” trong Cài đặt."
                items = [Item(text: msg, icon: .clipboard)]
            } else {
                items = clips.map { c in
                    Item(text: c.replacingOccurrences(of: "\n", with: " ⏎ "), icon: .copy, payload: c,
                         onDelete: { [weak self] in
                            Store.shared.removeClip(c)
                            self?.reloadGrid(keepOffset: true)
                         })
                }
            }
        case .words:
            let words = Store.shared.sortedWords
            if words.isEmpty {
                items = [Item(text: "Chưa có từ khóa. Bôi đen chữ trong ô chat rồi bấm ⭐ để lưu; sau này gõ tắt sẽ hiện gợi ý.",
                              icon: .star, iconTint: Theme.gold)]
            } else {
                items = words.map { w in
                    Item(text: w.key + "  →  " + w.value.replacingOccurrences(of: "\n", with: " ⏎ "),
                         icon: .star, iconTint: Theme.gold, payload: w.value + " ",
                         onDelete: { [weak self] in
                            Store.shared.removeWord(w.key)
                            self?.reloadGrid(keepOffset: true)
                         })
                }
            }
        case .theme:
            items = []
        case .settings:
            items = settingsList.map { s in
                let on = Store.shared.flag(s.key)
                return Item(text: s.title, caption: nil, icon: on ? .checkCircle : .circle, iconOn: on)
            }
        }
        collection.reloadData()
        if !keepOffset { collection.setContentOffset(.zero, animated: false) }
    }

    // MARK: Kích thước ô theo chế độ
    private var columns: Int {
        switch mode {
        case .emoji, .symbols: return 8
        case .kaomoji: return 2
        case .sticker: return 4
        case .font: return 2
        case .settings, .theme, .clips, .words: return 1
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
        case .clips, .words: return 50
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
        case .clips, .words: return .systemFont(ofSize: 15)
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
        let list = (mode == .clips || mode == .words)
        cell.configure(text: it.text, caption: it.caption, font: cellFont,
                       leftAligned: mode == .settings || list, shrink: shrink,
                       icon: it.icon, iconTint: it.iconTint ?? (it.iconOn ? Theme.accent : Theme.secondaryText),
                       lines: list ? 2 : 0, onDelete: it.onDelete)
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
        case .clips, .words:
            if let p = items[i].payload { onPick?(p) }
        case .theme:
            break
        case .settings:
            let key = settingsList[i].key
            Store.shared.setFlag(key, !Store.shared.flag(key))
            onSettingChanged?(key)
            reloadGrid(keepOffset: true)
        }
    }
}

// MARK: - Ô trong lưới (tự chia khung, không Auto Layout)
private final class GridCell: UICollectionViewCell {
    private let label = UILabel()
    private let iconView = UIImageView()
    private let deleteButton = UIButton(type: .custom)
    private var hasIcon = false
    private var hasDelete = false
    private var onDelete: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.cornerRadius = 8
        label.numberOfLines = 0
        label.textAlignment = .center
        iconView.contentMode = .center
        deleteButton.setImage(Icon.image(.close, size: 16), for: .normal)
        deleteButton.addAction(UIAction { [weak self] _ in self?.onDelete?() }, for: .touchUpInside)
        contentView.addSubview(label)
        contentView.addSubview(iconView)
        contentView.addSubview(deleteButton)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var isHighlighted: Bool {
        didSet { contentView.backgroundColor = isHighlighted ? Theme.keyPressed : .clear }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let b = contentView.bounds
        let right: CGFloat = hasDelete ? 44 : 0
        deleteButton.frame = CGRect(x: b.width - 44, y: 0, width: 44, height: b.height)
        if hasIcon {
            iconView.frame = CGRect(x: 10, y: (b.height - 24) / 2, width: 24, height: 24)
            label.frame = CGRect(x: 42, y: 0, width: max(0, b.width - 50 - right), height: b.height)
        } else {
            label.frame = b.insetBy(dx: 4, dy: 0)
        }
    }

    func configure(text: String, caption: String?, font: UIFont, leftAligned: Bool, shrink: Bool,
                   icon: IconName?, iconTint: UIColor, lines: Int, onDelete: (() -> Void)?) {
        hasIcon = icon != nil
        iconView.isHidden = !hasIcon
        if let icon = icon {
            iconView.image = Icon.image(icon, size: 22)
            iconView.tintColor = iconTint
        }
        self.onDelete = onDelete
        hasDelete = onDelete != nil
        deleteButton.isHidden = !hasDelete
        deleteButton.tintColor = Theme.secondaryText
        label.numberOfLines = lines
        label.lineBreakMode = .byTruncatingTail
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

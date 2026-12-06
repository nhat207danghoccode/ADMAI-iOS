import UIKit

// MARK: - Phím (nhẹ, phản hồi ngay khi chạm)
final class KeyButton: UIControl {
    enum Style { case normal, function, accent }

    let style: Style
    private let label = UILabel()
    private let iconView = UIImageView()

    init(style: Style) {
        self.style = style
        super.init(frame: .zero)
        layer.cornerCurve = .continuous
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.25
        layer.shadowOffset = CGSize(width: 0, height: 1.2)
        layer.shadowRadius = 0.6
        label.textAlignment = .center
        label.isUserInteractionEnabled = false
        iconView.contentMode = .center
        iconView.isUserInteractionEnabled = false
        addSubview(label)
        addSubview(iconView)
        restyle()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: Nội dung
    func set(title: String?, fontSize: CGFloat = 22, weight: UIFont.Weight = .regular) {
        label.text = title
        label.font = .systemFont(ofSize: fontSize, weight: weight)
        label.isHidden = (title == nil)
    }

    func set(icon: IconName?, size: CGFloat = 20) {
        if let icon = icon {
            iconView.image = Icon.image(icon, size: size)
            iconView.isHidden = false
        } else {
            iconView.image = nil
            iconView.isHidden = true
        }
    }

    // MARK: Sự kiện
    @discardableResult func onDown(_ f: @escaping () -> Void) -> KeyButton {
        addAction(UIAction { _ in f() }, for: .touchDown); return self
    }
    @discardableResult func onTap(_ f: @escaping () -> Void) -> KeyButton {
        addAction(UIAction { _ in f() }, for: .touchUpInside); return self
    }
    @discardableResult func onUp(_ f: @escaping () -> Void) -> KeyButton {
        addAction(UIAction { _ in f() }, for: [.touchUpInside, .touchUpOutside, .touchCancel]); return self
    }

    // MARK: Màu
    func restyle() {
        layer.cornerRadius = Theme.corner
        layer.borderWidth = Theme.borderWidth
        layer.borderColor = Theme.border.cgColor
        let fg: UIColor = (style == .accent) ? .white : Theme.text
        label.textColor = fg
        iconView.tintColor = fg
        updateBackground()
        lastShadowSize = .zero      // bo góc có thể đổi → vẽ lại đường bóng
        setNeedsLayout()
    }

    private func updateBackground() {
        switch style {
        case .normal:   backgroundColor = isHighlighted ? Theme.keyPressed : Theme.key
        case .function: backgroundColor = isHighlighted ? Theme.functionPressed : Theme.function
        case .accent:   backgroundColor = isHighlighted ? Theme.accentPressed : Theme.accent
        }
    }

    override var isHighlighted: Bool {
        didSet { if oldValue != isHighlighted { updateBackground() } }
    }

    private var lastShadowSize = CGSize.zero
    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds.insetBy(dx: 2, dy: 0)
        iconView.frame = bounds
        if bounds.size != lastShadowSize {
            lastShadowSize = bounds.size
            layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: layer.cornerRadius).cgPath
        }
    }
}

// MARK: - Một trang phím (chữ / số / ký hiệu) – tự chia khung, không dùng Auto Layout
final class KeysPage: UIView {
    struct Item {
        let view: UIView
        var fixed: CGFloat?          // nil = chia đều phần còn lại
    }
    struct Row {
        var items: [Item]
        var inset: CGFloat = 0
    }

    private(set) var rows: [Row] = []
    var hSpacing: CGFloat = 6
    var vSpacing: CGFloat = 8

    func setRows(_ r: [Row]) {
        rows = r
        for row in r { for it in row.items { addSubview(it.view) } }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard !rows.isEmpty else { return }
        let n = CGFloat(rows.count)
        let rowH = (bounds.height - (n - 1) * vSpacing) / n
        for (ri, row) in rows.enumerated() {
            let y = CGFloat(ri) * (rowH + vSpacing)
            let fixedSum = row.items.reduce(CGFloat(0)) { $0 + ($1.fixed ?? 0) }
            let flexCount = row.items.filter { $0.fixed == nil }.count
            let spacing = CGFloat(max(row.items.count - 1, 0)) * hSpacing
            let avail = bounds.width - 2 * row.inset - fixedSum - spacing
            let flexW = flexCount > 0 ? avail / CGFloat(flexCount) : 0
            var x = row.inset
            for it in row.items {
                let w = it.fixed ?? flexW
                it.view.frame = CGRect(x: x, y: y, width: w, height: rowH)
                x += w + hSpacing
            }
        }
    }

    /// Chạm vào khe giữa các phím vẫn trúng phím gần nhất (đỡ bấm hụt).
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard !isHidden, alpha > 0.01, bounds.contains(point) else { return nil }
        var best: UIView?
        var bestD = CGFloat.greatestFiniteMagnitude
        for row in rows {
            for it in row.items where !it.view.isHidden {
                let f = it.view.frame
                let dx = max(f.minX - point.x, 0, point.x - f.maxX)
                let dy = max(f.minY - point.y, 0, point.y - f.maxY)
                let d = dx * dx + dy * dy
                if d < bestD { bestD = d; best = it.view }
            }
        }
        return best
    }
}

// MARK: - Chip gợi ý
final class ChipButton: UIButton {
    private let iconView = UIImageView()
    private let label = UILabel()
    private var hasIcon = false
    var onTap: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        addAction(UIAction { [weak self] _ in self?.onTap?() }, for: .touchUpInside)
        iconView.contentMode = .center
        iconView.isUserInteractionEnabled = false
        label.font = .systemFont(ofSize: 15, weight: .medium)
        label.isUserInteractionEnabled = false
        addSubview(iconView)
        addSubview(label)
        layer.masksToBounds = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(title: String, icon: IconName?, tint: UIColor) {
        label.text = title
        label.isHidden = title.isEmpty
        label.textColor = Theme.text
        hasIcon = icon != nil
        iconView.isHidden = !hasIcon
        if let icon = icon {
            iconView.image = Icon.image(icon, size: 18)
            iconView.tintColor = tint
        }
        backgroundColor = Theme.chip
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    private func contentWidth() -> CGFloat {
        var w: CGFloat = 0
        if hasIcon { w += 18 }
        if !label.isHidden {
            if hasIcon { w += 6 }
            w += ceil(label.sizeThatFits(CGSize(width: 400, height: 40)).width)
        }
        return w
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: contentWidth() + 24, height: 40)
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize { intrinsicContentSize }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.6 : 1 }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.height / 2
        let cw = contentWidth()
        var x = (bounds.width - cw) / 2
        if hasIcon {
            iconView.frame = CGRect(x: x, y: (bounds.height - 18) / 2, width: 18, height: 18)
            x += 24
        }
        if !label.isHidden {
            label.frame = CGRect(x: x, y: 0, width: max(0, bounds.width - x - 12), height: bounds.height)
        }
    }
}

// MARK: - Thanh gợi ý cuộn ngang (tái sử dụng chip, bố cục thủ công)
final class SuggestionStrip: UIScrollView {
    struct Entry {
        var title: String
        var icon: IconName?
        var tint: UIColor
        var onTap: () -> Void
        var onDelete: (() -> Void)?
    }

    private var pool: [ChipButton] = []
    private var shown = 0
    private var dirty = true
    private var lastHeight: CGFloat = 0
    var onDeleted: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        showsHorizontalScrollIndicator = false
        alwaysBounceHorizontal = true
        delaysContentTouches = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setEntries(_ entries: [Entry], resetScroll: Bool) {
        while pool.count < entries.count {
            let c = ChipButton()
            addSubview(c)
            pool.append(c)
        }
        for (i, e) in entries.enumerated() {
            let c = pool[i]
            c.isHidden = false
            c.configure(title: e.title, icon: e.icon, tint: e.tint)
            c.onTap = e.onTap
            if let del = e.onDelete {
                c.menu = UIMenu(children: [
                    UIAction(title: "Xóa", image: UIImage(systemName: "trash"), attributes: .destructive) { [weak self] _ in
                        del()
                        self?.onDeleted?()
                    }
                ])
            } else {
                c.menu = nil
            }
        }
        if entries.count < shown {
            for i in entries.count..<shown { pool[i].isHidden = true }
        }
        shown = entries.count
        if resetScroll { contentOffset = .zero }
        dirty = true
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard dirty || bounds.height != lastHeight else { return }
        dirty = false
        lastHeight = bounds.height
        var x: CGFloat = 0
        let h = bounds.height
        for i in 0..<shown {
            let c = pool[i]
            let w = c.intrinsicContentSize.width
            c.frame = CGRect(x: x, y: 0, width: w, height: h)
            x += w + 6
        }
        contentSize = CGSize(width: max(0, x - 6), height: h)
    }
}

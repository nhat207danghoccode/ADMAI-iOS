import Foundation

/// Lưu từ khóa custom và lịch sử copy ngay trong sandbox của bàn phím.
/// (Không dùng App Group để cài được bằng Apple ID miễn phí.)
/// Dữ liệu được cache trong RAM nên đọc mỗi lần gõ phím không còn tốn thời gian giải mã UserDefaults.
final class Store {
    static let shared = Store()
    private let d = UserDefaults.standard

    // MARK: Từ khóa
    private var wordsCache: [String: String]?
    private var sortedCache: [(key: String, value: String)]?

    /// gõ tắt -> nội dung đầy đủ
    var words: [String: String] {
        get {
            if let w = wordsCache { return w }
            let w = d.dictionary(forKey: "words") as? [String: String] ?? [:]
            wordsCache = w
            return w
        }
        set {
            wordsCache = newValue
            sortedCache = nil
            d.set(newValue, forKey: "words")
        }
    }

    /// Từ khóa đã sắp xếp theo khóa (cache)
    var sortedWords: [(key: String, value: String)] {
        if let s = sortedCache { return s }
        let s = words.sorted { $0.key < $1.key }
        sortedCache = s
        return s
    }

    // MARK: Lịch sử copy
    private var clipsCache: [String]?

    /// Lịch sử copy, mới nhất ở đầu
    var clips: [String] {
        get {
            if let c = clipsCache { return c }
            let c = d.stringArray(forKey: "clips") ?? []
            clipsCache = c
            return c
        }
        set {
            clipsCache = newValue
            d.set(newValue, forKey: "clips")
        }
    }

    func addClip(_ s: String) {
        var list = clips.filter { $0 != s }
        list.insert(s, at: 0)
        clips = Array(list.prefix(30))
    }

    /// changeCount của clipboard lần cuối đã xét (để không lưu trùng khi tự lưu)
    var lastPasteboardCount: Int {
        get { d.integer(forKey: "pbCount") }
        set { d.set(newValue, forKey: "pbCount") }
    }

    func removeClip(_ s: String) { clips = clips.filter { $0 != s } }

    // MARK: Cài đặt bật/tắt (mặc định: bật)
    private var flagCache: [String: Bool] = [:]

    /// Các khóa: haptic, autoCap, dotSpace, telex, autoClip
    func flag(_ key: String) -> Bool {
        if let v = flagCache[key] { return v }
        let v = d.object(forKey: "flag." + key) == nil ? true : d.bool(forKey: "flag." + key)
        flagCache[key] = v
        return v
    }

    func setFlag(_ key: String, _ value: Bool) {
        flagCache[key] = value
        d.set(value, forKey: "flag." + key)
    }

    // MARK: Dịch
    /// Ngôn ngữ đích của bảng dịch ("auto" = vi ↔ en tự động)
    var translateTarget: String {
        get { d.string(forKey: "translateTarget") ?? "auto" }
        set { d.set(newValue, forKey: "translateTarget") }
    }

    /// Ngôn ngữ nguồn của bảng dịch ("auto" = tự phát hiện)
    var translateSource: String {
        get { d.string(forKey: "translateSource") ?? "auto" }
        set { d.set(newValue, forKey: "translateSource") }
    }

    // MARK: Emoji dùng gần đây
    private var recentCache: [String]?

    var recentEmoji: [String] {
        get {
            if let r = recentCache { return r }
            let r = d.stringArray(forKey: "recentEmoji") ?? []
            recentCache = r
            return r
        }
        set {
            recentCache = newValue
            d.set(newValue, forKey: "recentEmoji")
        }
    }

    func addRecentEmoji(_ s: String) {
        var list = recentEmoji.filter { $0 != s }
        list.insert(s, at: 0)
        recentEmoji = Array(list.prefix(32))
    }

    func removeWord(_ key: String) {
        var w = words
        w.removeValue(forKey: key)
        words = w
    }

    /// "Số điện thoại" -> "sdt"
    static func shortcut(for text: String) -> String {
        let folded = text.replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "D")
            .folding(options: .diacriticInsensitive, locale: nil)
            .lowercased()
        let initials = folded.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .compactMap { $0.first }
        let s = String(initials)
        if s.count >= 2 { return s }
        return String(folded.filter { $0.isLetter || $0.isNumber }.prefix(8))
    }
}

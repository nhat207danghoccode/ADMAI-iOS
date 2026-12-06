import Foundation

/// Lưu từ khóa custom và lịch sử copy ngay trong sandbox của bàn phím.
/// (Không dùng App Group để cài được bằng Apple ID miễn phí.)
final class Store {
    static let shared = Store()
    private let d = UserDefaults.standard

    /// gõ tắt -> nội dung đầy đủ
    var words: [String: String] {
        get { d.dictionary(forKey: "words") as? [String: String] ?? [:] }
        set { d.set(newValue, forKey: "words") }
    }

    /// Lịch sử copy, mới nhất ở đầu
    var clips: [String] {
        get { d.stringArray(forKey: "clips") ?? [] }
        set { d.set(newValue, forKey: "clips") }
    }

    func addClip(_ s: String) {
        var list = clips.filter { $0 != s }
        list.insert(s, at: 0)
        clips = Array(list.prefix(30))
    }

    func removeClip(_ s: String) { clips = clips.filter { $0 != s } }

    // MARK: Cài đặt bật/tắt (mặc định: bật)
    /// Các khóa: haptic, autoCap, dotSpace, telex
    func flag(_ key: String) -> Bool {
        d.object(forKey: "flag." + key) == nil ? true : d.bool(forKey: "flag." + key)
    }
    func setFlag(_ key: String, _ value: Bool) { d.set(value, forKey: "flag." + key) }

    /// Ngôn ngữ đích của bảng dịch ("auto" = vi ↔ en tự động)
    var translateTarget: String {
        get { d.string(forKey: "translateTarget") ?? "auto" }
        set { d.set(newValue, forKey: "translateTarget") }
    }

    // MARK: Emoji dùng gần đây
    var recentEmoji: [String] {
        get { d.stringArray(forKey: "recentEmoji") ?? [] }
        set { d.set(newValue, forKey: "recentEmoji") }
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

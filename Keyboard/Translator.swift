import Foundation
import NaturalLanguage

/// Dịch văn bản + phát hiện ngôn ngữ.
/// - Phát hiện sơ bộ: NaturalLanguage (offline, tức thì).
/// - Dịch: endpoint công khai của Google Translate (cần Cho phép truy cập đầy đủ), trả luôn ngôn ngữ nguồn.
enum Translator {
    struct Language { let code: String; let name: String }

    enum TranslateError: Error { case failed }

    static let languages: [Language] = [
        Language(code: "vi", name: "Tiếng Việt"), Language(code: "en", name: "English"),
        Language(code: "ja", name: "日本語"), Language(code: "ko", name: "한국어"),
        Language(code: "zh-CN", name: "中文 (giản thể)"), Language(code: "zh-TW", name: "中文 (phồn thể)"),
        Language(code: "th", name: "ไทย"), Language(code: "fr", name: "Français"),
        Language(code: "de", name: "Deutsch"), Language(code: "es", name: "Español"),
        Language(code: "it", name: "Italiano"), Language(code: "pt", name: "Português"),
        Language(code: "ru", name: "Русский"), Language(code: "id", name: "Indonesia"),
        Language(code: "ms", name: "Melayu"), Language(code: "hi", name: "हिन्दी"),
        Language(code: "ar", name: "العربية"), Language(code: "tr", name: "Türkçe"),
        Language(code: "nl", name: "Nederlands"), Language(code: "pl", name: "Polski"),
        Language(code: "km", name: "ខ្មែរ"), Language(code: "lo", name: "ລາວ")
    ]

    /// Mã ngôn ngữ (vd "zh-Hans", "en-US") -> tên hiển thị
    static func name(for code: String) -> String {
        var c = code.lowercased()
        if c == "zh-hans" || c == "zh" { c = "zh-cn" }
        if c == "zh-hant" { c = "zh-tw" }
        if let l = languages.first(where: { $0.code.lowercased() == c }) { return l.name }
        let two = String(c.prefix(2))
        if let l = languages.first(where: { $0.code.lowercased().hasPrefix(two) }) { return l.name }
        return Locale(identifier: "vi").localizedString(forLanguageCode: two) ?? code
    }

    /// Phát hiện ngôn ngữ ngay trên máy (không cần mạng).
    static func detectOffline(_ text: String) -> String? {
        let r = NLLanguageRecognizer()
        r.processString(text)
        return r.dominantLanguage?.rawValue
    }

    static func isVietnamese(_ code: String?) -> Bool {
        (code ?? "").lowercased().hasPrefix("vi")
    }

    static func translate(_ text: String, to target: String,
                          completion: @escaping (Result<(text: String, detected: String), Error>) -> Void) {
        let source = String(text.prefix(1500))
        guard let q = source.addingPercentEncoding(withAllowedCharacters: .alphanumerics),
              let url = URL(string: "https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=\(target)&dt=t&q=\(q)") else {
            completion(.failure(TranslateError.failed)); return
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 10
        URLSession.shared.dataTask(with: req) { data, _, error in
            var result: Result<(text: String, detected: String), Error> = .failure(error ?? TranslateError.failed)
            if let data = data,
               let json = try? JSONSerialization.jsonObject(with: data) as? [Any],
               let segments = json.first as? [Any] {
                var out = ""
                for seg in segments {
                    if let a = seg as? [Any], let t = a.first as? String { out += t }
                }
                let detected = (json.count > 2 ? json[2] as? String : nil) ?? ""
                if !out.isEmpty { result = .success((text: out, detected: detected)) }
            }
            DispatchQueue.main.async { completion(result) }
        }.resume()
    }
}

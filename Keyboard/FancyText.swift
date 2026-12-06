import Foundation

/// Đổi chữ sang các kiểu phông đặc biệt (𝐃ậ𝐦, 𝓥𝓲ế𝓽 𝓽𝓪𝔂, ⓣⓡòⓝ, g̶ạ̶c̶h̶ ̶n̶g̶a̶n̶g̶ ...).
/// Bảng chữ nằm trong FancyTextData.swift.
enum FancyText {
    enum Mode {
        case map                 // thay từng chữ cái/số theo bảng
        case flip                // lật ngược chữ
        case combining(UInt32)   // gắn dấu kết hợp sau mỗi ký tự (gạch ngang, gạch chân...)
        case reset               // đưa về chữ thường
        case upper, lower, title // IN HOA, in thường, Viết Hoa Chữ Đầu
        case noAccent            // bỏ dấu tiếng Việt
    }

    struct Style {
        let name: String
        let target: String       // 62 ký tự ứng với `source`
        let mode: Mode
    }

    static func apply(_ style: Style, to text: String) -> String {
        switch style.mode {
        case .map:
            // Tách dấu tiếng Việt ra (à = a + `) để vẫn đổi được chữ gốc: 𝐜𝐡𝐚̀𝐨
            return mapScalars(style, text.decomposedStringWithCanonicalMapping)
        case .flip:
            let mapped = mapScalars(style, text)
            let punctuation: [Character: Character] = [".": "˙", ",": "'", "?": "¿", "!": "¡", "'": ",", "(": ")", ")": "(", "[": "]", "]": "[", "<": ">", ">": "<"]
            return String(mapped.reversed().map { punctuation[$0] ?? $0 })
        case .combining(let value):
            guard let mark = Unicode.Scalar(value) else { return text }
            var out = ""
            for ch in text {
                out.append(ch)
                if !ch.isWhitespace { out.unicodeScalars.append(mark) }
            }
            return out
        case .reset:
            return reset(text)
        case .upper:
            return text.uppercased()
        case .lower:
            return text.lowercased()
        case .title:
            return text.lowercased().capitalized
        case .noAccent:
            return text.replacingOccurrences(of: "đ", with: "d")
                .replacingOccurrences(of: "Đ", with: "D")
                .folding(options: .diacriticInsensitive, locale: nil)
        }
    }

    private static func mapScalars(_ style: Style, _ text: String) -> String {
        let from = Array(source.unicodeScalars)
        let to = Array(style.target.unicodeScalars)
        guard from.count == to.count else { return text }
        var table: [Unicode.Scalar: Unicode.Scalar] = [:]
        for i in 0..<from.count { table[from[i]] = to[i] }
        var out = String.UnicodeScalarView()
        for u in text.unicodeScalars { out.append(table[u] ?? u) }
        return String(out)
    }

    /// Tra ngược bảng để đưa chữ đã đổi phông về chữ thường, bỏ gạch ngang/gạch chân.
    private static func reset(_ text: String) -> String {
        let src = Array(source.unicodeScalars)
        var back: [Unicode.Scalar: Unicode.Scalar] = [:]
        for st in styles {
            guard case .map = st.mode else { continue }
            let to = Array(st.target.unicodeScalars)
            guard to.count == src.count else { continue }
            for i in 0..<src.count where back[to[i]] == nil && to[i] != src[i] {
                back[to[i]] = src[i]
            }
        }
        let removed: Set<UInt32> = [0x0332, 0x0333, 0x0336]
        var out = String.UnicodeScalarView()
        for u in text.decomposedStringWithCanonicalMapping.unicodeScalars {
            if removed.contains(u.value) { continue }
            out.append(back[u] ?? u)
        }
        return String(out).precomposedStringWithCanonicalMapping
    }
}

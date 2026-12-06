import Foundation

/// Bộ chuyển Telex: nhận chuỗi phím thô ("tieengs") -> chữ có dấu ("tiếng").
/// Luôn tính lại từ đầu chuỗi phím nên xóa/sửa rất ổn định.
enum Telex {
    private static let rows: [String: [String]] = [
        "a": Array("aáàảãạ").map(String.init), "ă": Array("ăắằẳẵặ").map(String.init),
        "â": Array("âấầẩẫậ").map(String.init), "e": Array("eéèẻẽẹ").map(String.init),
        "ê": Array("êếềểễệ").map(String.init), "i": Array("iíìỉĩị").map(String.init),
        "o": Array("oóòỏõọ").map(String.init), "ô": Array("ôốồổỗộ").map(String.init),
        "ơ": Array("ơớờởỡợ").map(String.init), "u": Array("uúùủũụ").map(String.init),
        "ư": Array("ưứừửữự").map(String.init), "y": Array("yýỳỷỹỵ").map(String.init)
    ]
    private static let marked: Set<String> = ["ă", "â", "ê", "ô", "ơ", "ư"]
    private static let toneKeys: [String: Int] = ["s": 1, "f": 2, "r": 3, "x": 4, "j": 5]

    private enum Tag { case none, standaloneW, byW, oAfterU }
    private struct Letter { var base: String; var upper: Bool; var tag: Tag = .none }
    private static func isVowel(_ s: String) -> Bool { rows[s] != nil }

    static func convert(_ raw: String) -> String {
        var L: [Letter] = []
        var tone = 0

        for c in raw {
            let lc = String(c).lowercased()
            let up = c.isUppercase
            let hasVowel = L.contains { isVowel($0.base) }

            // Dấu thanh: s f r x j, z = xóa dấu
            if let t = toneKeys[lc], hasVowel {
                if tone == t { tone = 0; L.append(Letter(base: lc, upper: up)) }  // bấm lặp = hủy dấu
                else { tone = t }
                continue
            }
            if lc == "z", hasVowel, tone != 0 { tone = 0; continue }

            if let last = L.last {
                // --- phím w ---
                if lc == "w" {
                    switch last.base {
                    case "a": L[L.count - 1].base = "ă"; L[L.count - 1].tag = .byW; continue
                    case "u": L[L.count - 1].base = "ư"; L[L.count - 1].tag = .byW; continue
                    case "o":
                        if L.count >= 2, L[L.count - 2].base == "u" {      // "uow" -> "ươ"
                            L[L.count - 2].base = "ư"; L[L.count - 2].tag = .byW
                        }
                        L[L.count - 1].base = "ơ"; L[L.count - 1].tag = .byW; continue
                    case "ơ" where last.tag == .oAfterU:                   // "uwow": w thừa, bỏ qua
                        continue
                    case "ă", "ơ", "ư":
                        if last.tag == .standaloneW {                      // "ww" -> "w"
                            L[L.count - 1] = Letter(base: "w", upper: last.upper)
                        } else if last.tag == .byW {                       // "uww" -> "uw"
                            let orig = ["ă": "a", "ơ": "o", "ư": "u"][last.base]!
                            if last.base == "ơ", L.count >= 2, L[L.count - 2].base == "ư", L[L.count - 2].tag == .byW {
                                L[L.count - 2].base = "u"; L[L.count - 2].tag = .none
                            }
                            L[L.count - 1] = Letter(base: orig, upper: last.upper)
                            L.append(Letter(base: "w", upper: up))
                        } else {
                            L.append(Letter(base: "ư", upper: up, tag: .standaloneW))
                        }
                        continue
                    default: break
                    }
                }
                // --- dấu mũ / đ ---
                var newBase: String?
                switch (lc, last.base) {
                case ("a", "a"): newBase = "â"
                case ("e", "e"): newBase = "ê"
                case ("o", "o"): newBase = "ô"
                case ("d", "d"): newBase = "đ"
                case ("o", "ư") where last.tag == .byW:                    // "uwo" -> "ươ"
                    L.append(Letter(base: "ơ", upper: up, tag: .oAfterU)); continue
                default: break
                }
                if let nb = newBase { L[L.count - 1].base = nb; continue }
            }

            // w đứng một mình (đầu từ, sau phụ âm...) luôn ra "ư"
            if lc == "w" { L.append(Letter(base: "ư", upper: up, tag: .standaloneW)) }
            else { L.append(Letter(base: lc, upper: up)) }
        }

        if tone > 0, let idx = toneIndex(L), let table = rows[L[idx].base] {
            L[idx].base = table[tone]
        }
        return L.map { $0.upper ? $0.base.uppercased() : $0.base }
            .joined().precomposedStringWithCanonicalMapping
    }

    /// Quy tắc đặt dấu thanh (kiểu mới: hòa, thúy…)
    private static func toneIndex(_ L: [Letter]) -> Int? {
        var vs = L.indices.filter { isVowel(L[$0].base) }
        if vs.count > 1, let f = vs.first, f > 0 {
            let prev = L[f - 1].base
            if (prev == "q" && L[f].base == "u") || (prev == "g" && L[f].base == "i") { vs.removeFirst() }
        }
        guard !vs.isEmpty else { return nil }
        if vs.count == 1 { return vs[0] }
        if let m = vs.last(where: { marked.contains(L[$0].base) }) { return m }
        let endsWithVowel = vs.last! == L.count - 1
        if vs.count == 2 { return endsWithVowel ? vs[0] : vs[1] }
        return vs[1]
    }
}

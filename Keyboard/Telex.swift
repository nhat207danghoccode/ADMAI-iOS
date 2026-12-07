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

    private enum Tag { case none, standaloneW, byW, byWUA, oAfterU, byDouble, noMerge }
    private struct Letter { var base: String; var upper: Bool; var tag: Tag = .none }
    private static func isVowel(_ s: String) -> Bool { rows[s] != nil }

    /// Chuyển Telex thô, chưa kiểm tra có phải tiếng Việt hay không.
    private static func transform(_ raw: String) -> String {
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
                    case "a":
                        let n = L.count
                        if n >= 2, L[n - 2].base == "ư", L[n - 2].tag == .byWUA {
                            // "muaww" -> "muaw": w thứ hai hủy dấu, ra chữ w
                            L[n - 2].base = "u"; L[n - 2].tag = .none
                            L.append(Letter(base: "w", upper: up))
                            continue
                        }
                        if n >= 2, L[n - 2].base == "u", !afterQ(L, n - 2) {
                            // "muaw" -> "mưa", "cuaw" -> "cưa" (ua + w: w thuộc về u, không phải a)
                            L[n - 2].base = "ư"; L[n - 2].tag = .byWUA
                            continue
                        }
                        L[n - 1].base = "ă"; L[n - 1].tag = .byW; continue
                    case "u" where !afterQ(L, L.count - 1):
                        L[L.count - 1].base = "ư"; L[L.count - 1].tag = .byW; continue
                    case "o":
                        if L.count >= 2, L[L.count - 2].base == "u", !afterQ(L, L.count - 2) {   // "uow" -> "ươ"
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
                    default:
                        // w gõ muộn: "nguoiw" -> "người", "duocw" -> "dược", "thanhw" -> "thănh"
                        if lateW(&L) { continue }
                    }
                }
                // --- bấm thêm lần nữa để hủy dấu mũ: "aaa" -> "aa", "eee" -> "ee", "ooo" -> "oo", "ddd" -> "dd" ---
                if last.tag == .byDouble, let orig = ["â": "a", "ê": "e", "ô": "o", "đ": "d"][last.base], orig == lc {
                    L[L.count - 1] = Letter(base: orig, upper: last.upper)
                    L.append(Letter(base: lc, upper: up, tag: .noMerge))
                    continue
                }
                // --- dấu mũ / đ ---
                var newBase: String?
                switch (lc, last.base) {
                case ("a", "a") where last.tag != .noMerge: newBase = "â"
                case ("e", "e") where last.tag != .noMerge: newBase = "ê"
                case ("o", "o") where last.tag != .noMerge: newBase = "ô"
                case ("d", "d") where last.tag != .noMerge: newBase = "đ"
                case ("o", "ư") where last.tag == .byW:                    // "uwo" -> "ươ"
                    L.append(Letter(base: "ơ", upper: up, tag: .oAfterU)); continue
                default: break
                }
                if let nb = newBase { L[L.count - 1].base = nb; L[L.count - 1].tag = .byDouble; continue }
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


    // MARK: - Nhận diện chữ không phải tiếng Việt (deepseek, keep, text, ...)

    /// Hiển thị khi đang gõ: nếu chuỗi phím không thể là một âm tiết tiếng Việt thì giữ nguyên chữ thô.
    /// Dùng kiểm tra chặt ngay khi đang gõ (âm tiết kết thúc c/ch/p/t chưa có dấu sắc/nặng thì chưa đổi),
    /// nên gõ "deep" hiện đúng "deep" chứ không nháy qua "dêp", và "deepseek" không bao giờ bị biến thành "dêpsêk".
    static func convert(_ raw: String) -> String { resolve(raw, strict: true) }

    /// Khi chốt từ (bấm cách, dấu câu, xuống dòng): kiểm tra chặt hơn.
    /// Âm tiết kết thúc bằng c, ch, p, t bắt buộc phải có dấu sắc hoặc nặng,
    /// nên "deep" -> "deep", "text" -> "text", còn "tiết", "học" vẫn giữ.
    static func finalize(_ raw: String) -> String { resolve(raw, strict: true) }

    private static func resolve(_ raw: String, strict: Bool) -> String {
        let out = transform(raw)
        if out == raw { return out }
        let low = raw.lowercased()
        if englishWords.contains(low) { return raw }
        // Đang gõ dở một từ tiếng Anh dài trong danh sách (vd "deeps" của "deepseek") thì giữ nguyên chữ thô
        if low.count >= 4, englishWords.contains(where: { $0.count >= 6 && $0.hasPrefix(low) }) { return raw }
        return looksVietnamese(out, strict: strict) ? out : raw
    }

    /// Từ tiếng Anh ngắn mà vẫn trông giống âm tiết tiếng Việt sau khi chuyển Telex.
    private static let englishWords: Set<String> = [
        "does", "see", "seen", "seem", "teen", "been", "moon", "soon", "noon", "room",
        "boom", "doom", "loom", "too", "tree", "bee", "deepseek", "deepseeks",
        "coffee", "youtube", "zoom", "keep", "keeps", "deep", "feed", "need", "speed", "meet", "week"
    ]

    private static let initials: [String] = [
        "ngh", "ng", "nh", "ch", "gh", "gi", "kh", "ph", "th", "tr", "qu",
        "b", "c", "d", "đ", "g", "h", "k", "l", "m", "n", "p", "q", "r", "s", "t", "v", "x"
    ]
    private static let finals: Set<String> = ["", "c", "ch", "m", "n", "ng", "nh", "p", "t"]
    private static let stopFinals: Set<String> = ["c", "ch", "p", "t"]

    /// nguyên âm (có hoặc không dấu) -> chỉ số dấu thanh (0 = không dấu)
    private static let toneOf: [Character: Int] = {
        var m: [Character: Int] = [:]
        for (_, row) in rows {
            for (t, s) in row.enumerated() {
                if let ch = s.first { m[ch] = t }
            }
        }
        return m
    }()

    /// Có phải một âm tiết tiếng Việt: [phụ âm đầu][nguyên âm 1-3 chữ][phụ âm cuối].
    /// Chỉ có phụ âm đầu (đang gõ dở, ví dụ "đ") vẫn tính là hợp lệ.
    private static func looksVietnamese(_ word: String, strict: Bool) -> Bool {
        let low = word.lowercased()
        let chars = Array(low)
        guard !chars.isEmpty else { return true }

        func restOK(_ start: Int) -> Bool {
            var i = start
            var tone = 0
            var nucleus = 0
            while i < chars.count, let t = toneOf[chars[i]] {
                if t != 0 { tone = t }
                nucleus += 1
                i += 1
            }
            let fin = String(chars[i...])
            if nucleus == 0 { return fin.isEmpty && start > 0 }
            if nucleus > 3 { return false }
            guard finals.contains(fin) else { return false }
            if strict, stopFinals.contains(fin), tone != 1, tone != 5 { return false }
            return true
        }

        if restOK(0) { return true }
        for ini in initials where low.hasPrefix(ini) {
            if restOK(ini.count) { return true }
        }
        return false
    }

    private static func afterQ(_ L: [Letter], _ i: Int) -> Bool { i > 0 && L[i - 1].base == "q" }

    /// Áp w vào cụm nguyên âm cuối của từ, dù phía sau còn phụ âm / nguyên âm khác.
    private static func lateW(_ L: inout [Letter]) -> Bool {
        var end = L.count - 1
        while end >= 0, !isVowel(L[end].base) { end -= 1 }
        guard end >= 0 else { return false }
        var start = end
        while start > 0, isVowel(L[start - 1].base) { start -= 1 }
        if start < end, L[start].base == "u", afterQ(L, start) { start += 1 }   // "qu": u là phụ âm
        if start < end {
            for i in start..<end where L[i].base == "u" && L[i + 1].base == "o" {
                L[i].base = "ư"; L[i].tag = .byW
                L[i + 1].base = "ơ"; L[i + 1].tag = .byW
                return true
            }
        }
        var i = end
        while i >= start {
            switch L[i].base {
            case "a": L[i].base = "ă"; L[i].tag = .byW; return true
            case "o": L[i].base = "ơ"; L[i].tag = .byW; return true
            case "u" where !afterQ(L, i): L[i].base = "ư"; L[i].tag = .byW; return true
            default: break
            }
            i -= 1
        }
        return false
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

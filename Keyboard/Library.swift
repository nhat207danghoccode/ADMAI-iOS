import UIKit

/// Kho dữ liệu: emoji, ký tự đặc biệt, kaomoji, sticker.
enum Library {
    struct Category {
        let icon: String
        let name: String
        let items: [String]
    }

    struct Sticker {
        let emoji: String
        let caption: String
    }

    private static func list(_ s: String) -> [String] {
        s.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init)
    }

    // MARK: Emoji (chỉ dùng emoji có sẵn từ iOS 15)
    static let emoji: [Category] = [
        Category(icon: "😀", name: "Mặt cười", items: list("""
        😀 😃 😄 😁 😆 😅 🤣 😂 🙂 🙃 😉 😊 😇 🥰 😍 🤩 😘 😗 ☺️ 😚 😙 🥲 😋 😛 😜 🤪 😝 🤑 🤗 🤭 🤫 🤔
        🤐 🤨 😐 😑 😶 😏 😒 🙄 😬 🤥 😌 😔 😪 🤤 😴 😷 🤒 🤕 🤢 🤮 🤧 🥵 🥶 🥴 😵 🤯 🤠 🥳 😎 🤓 🧐
        😕 😟 🙁 ☹️ 😮 😯 😲 😳 🥺 😦 😧 😨 😰 😥 😢 😭 😱 😖 😣 😞 😓 😩 😫 🥱 😤 😡 😠 🤬 😈 👿
        💀 ☠️ 💩 🤡 👹 👺 👻 👽 👾 🤖 😺 😸 😹 😻 😼 😽 🙀 😿 😾 🙈 🙉 🙊
        """)),
        Category(icon: "👍", name: "Tay & người", items: list("""
        👋 🤚 🖐️ ✋ 🖖 👌 🤌 🤏 ✌️ 🤞 🤟 🤘 🤙 👈 👉 👆 👇 ☝️ 👍 👎 ✊ 👊 🤛 🤜 👏 🙌 👐 🤲 🤝 🙏 ✍️ 💅
        🤳 💪 🦾 🦵 🦶 👂 👃 🧠 👀 👁️ 👅 👄 💋 👶 🧒 👦 👧 🧑 👨 👩 🧓 👴 👵 🙍 🙎 🙅 🙆 💁 🙋 🙇 🤦
        🤷 💆 💇 🚶 🏃 💃 🕺 👯 🧘 👫 👭 👬 💑 💏 👪 👸 🤴 🦸 🦹 🧙 🧚 🧛 🧜 🧞 🎅 🤶
        """)),
        Category(icon: "❤️", name: "Tim & ký hiệu vui", items: list("""
        ❤️ 🧡 💛 💚 💙 💜 🖤 🤍 🤎 💔 ❣️ 💕 💞 💓 💗 💖 💘 💝 💟 ♥️ 💌 💋 💯 💢 💥 💫 💦 💨 💤 🔥 ✨ ⭐ 🌟
        🎉 🎊 🎈 🎁 🏆 🥇 🥈 🥉 🎀 🎶 🎵 💎 👑 🔔 🍀 🌈
        """)),
        Category(icon: "🐶", name: "Động vật & thiên nhiên", items: list("""
        🐶 🐱 🐭 🐹 🐰 🦊 🐻 🐼 🐨 🐯 🦁 🐮 🐷 🐸 🐵 🐔 🐧 🐦 🐤 🦆 🦅 🦉 🦇 🐺 🐗 🐴 🦄 🐝 🐛 🦋 🐌 🐞
        🐜 🐢 🐍 🦎 🐙 🦑 🦐 🦀 🐡 🐠 🐟 🐬 🐳 🐋 🦈 🐊 🐅 🐆 🦓 🦍 🐘 🦛 🦏 🐪 🐫 🦒 🦘 🐃 🐂 🐄 🐎 🐖
        🐏 🐑 🐐 🦌 🐕 🐩 🐈 🐓 🦃 🕊️ 🐇 🐁 🐀 🐿️ 🦔 🐾 🐉 🌵 🎄 🌲 🌳 🌴 🌱 🌿 ☘️ 🍃 🍂 🍁 🍄 🌾 💐
        🌷 🌹 🥀 🌺 🌸 🌼 🌻 🌞 🌝 🌙 🌈 ☀️ ⛅ ☁️ 🌧️ ⛈️ ❄️ ⛄ 🌊 💧
        """)),
        Category(icon: "🍜", name: "Đồ ăn", items: list("""
        🍏 🍎 🍐 🍊 🍋 🍌 🍉 🍇 🍓 🍈 🍒 🍑 🥭 🍍 🥥 🥝 🍅 🍆 🥑 🥦 🥬 🥒 🌶️ 🌽 🥕 🧄 🧅 🥔 🍠 🥐 🍞 🥖
        🧀 🥚 🍳 🥞 🥓 🥩 🍗 🍖 🌭 🍔 🍟 🍕 🥪 🌮 🌯 🥗 🍝 🍜 🍲 🍛 🍣 🍱 🥟 🍤 🍙 🍚 🍘 🍥 🍢 🍡 🍧 🍨
        🍦 🥧 🧁 🍰 🎂 🍮 🍭 🍬 🍫 🍿 🍩 🍪 🌰 🥜 🍯 🥛 🍼 ☕ 🍵 🧃 🥤 🧋 🍶 🍺 🍻 🥂 🍷 🥃 🍸 🍹 🍾 🧊 🥢 🍴
        """)),
        Category(icon: "⚽", name: "Hoạt động", items: list("""
        ⚽ 🏀 🏈 ⚾ 🥎 🎾 🏐 🏉 🎱 🏓 🏸 🥅 🏒 🏑 🏏 ⛳ 🏹 🎣 🥊 🥋 ⛸️ 🎿 🛷 🏂 🏋️ 🤸 🤺 🏇 🧗 🚴 🏊
        🎮 🕹️ 🎲 ♟️ 🎯 🎳 🎰 🧩 🎨 🎭 🎬 🎤 🎧 🎼 🎹 🥁 🎷 🎺 🎸 🎻 📷 📚 🏆 🎖️ 🏅
        """)),
        Category(icon: "🚗", name: "Du lịch", items: list("""
        🚗 🚕 🚙 🚌 🚎 🏎️ 🚓 🚑 🚒 🚚 🚛 🚜 🛵 🏍️ 🚲 🛴 🚨 🚦 🚧 ⚓ ⛵ 🚤 🛳️ ✈️ 🛫 🛬 🚁 🚀 🛸 🚂 🚆 🚄
        🚅 🚇 🚉 🏠 🏡 🏢 🏥 🏦 🏨 🏪 🏫 🏭 ⛪ 🕌 🗼 🗽 🗻 🏔️ 🌋 🏖️ 🏝️ 🌅 🌄 🌃 🌉 🎡 🎢 ⛲ 🌍 🌏 🗺️ 🧭
        """)),
        Category(icon: "💡", name: "Đồ vật", items: list("""
        ⌚ 📱 💻 ⌨️ 🖥️ 🖨️ 🖱️ 💾 💿 📹 🎥 📞 ☎️ 📺 📻 🔋 🔌 💡 🔦 🕯️ 💸 💵 💴 💶 💷 💰 💳 🔧 🔨 ⚙️ 🧰
        🔒 🔓 🔑 🗝️ 🚪 🛏️ 🛋️ 🚽 🚿 🛁 🧴 🧻 🧼 🧽 🛒 📦 📫 📝 ✏️ 🖊️ 📌 📎 ✂️ 📅 📆 📈 📉 📊 📋 📁 📖
        🔍 🔎 🔕 📢 📣 💬 💭 🗯️ 🕐 ⏳ ⌛ ⏰
        """)),
        Category(icon: "✅", name: "Ký hiệu", items: list("""
        ✅ ❌ ❎ ❓ ❔ ❗ ❕ ‼️ ⁉️ ⚠️ 🚫 ⛔ 🔞 ♻️ ✔️ ✖️ ➕ ➖ ➗ ➰ ➿ 〰️ ©️ ®️ ™️ 0️⃣ 1️⃣ 2️⃣ 3️⃣ 4️⃣ 5️⃣ 6️⃣ 7️⃣
        8️⃣ 9️⃣ 🔟 🔴 🟠 🟡 🟢 🔵 🟣 ⚫ ⚪ 🟤 🔺 🔻 🔶 🔷 🔸 🔹 ▪️ ▫️ ⬆️ ⬇️ ⬅️ ➡️ ↗️ ↘️ ↙️ ↖️ ↕️ ↔️ 🔄 🔃
        🔁 🔀 ▶️ ⏸️ ⏹️ ⏺️ ⏭️ ⏮️ ⏩ ⏪ 🆗 🆒 🆕 🆓 🆙 🆘
        """)),
        Category(icon: "🇻🇳", name: "Cờ", items: list("""
        🇻🇳 🇺🇸 🇬🇧 🇯🇵 🇰🇷 🇨🇳 🇹🇭 🇸🇬 🇫🇷 🇩🇪 🇮🇹 🇪🇸 🇧🇷 🇦🇷 🇷🇺 🇮🇳 🇦🇺 🇨🇦 🇲🇾 🇮🇩 🇵🇭 🇱🇦 🇰🇭 🇹🇼
        🏳️ 🏴 🏁 🚩 🏳️‍🌈
        """))
    ]

    // MARK: Ký tự đặc biệt
    static let symbols: [Category] = [
        Category(icon: "★", name: "Sao & hoa", items: list("""
        ★ ☆ ✦ ✧ ✩ ✪ ✫ ✬ ✭ ✮ ✯ ✰ ♥ ♡ ❥ ❣ ❦ ❧ ♠ ♣ ♦ ♤ ♧ ♢ ✿ ❀ ❁ ❃ ❋ ✾ ❂ ✺ ✹ ✸ ✷ ✶ ✵ ✴
        ☀ ☁ ☂ ☃ ☄ ☾ ☽ ♪ ♫ ♬ ♩ ♭ ♯ ☘ ☯ ☮ ☸ ⚜ ⚡ ☠ ☺ ☻ ♀ ♂
        """)),
        Category(icon: "→", name: "Mũi tên", items: list("""
        ← → ↑ ↓ ↔ ↕ ↖ ↗ ↘ ↙ ⇐ ⇒ ⇑ ⇓ ⇔ ⇆ ⇄ ↩ ↪ ↺ ↻ ➔ ➜ ➝ ➞ ➟ ➠ ➡ ➤ ➥ ➦ ➧ ➨ ➩ ➪ ➫ ➬ ➭ ➮ ➯ ➱ ➲
        ⟵ ⟶ ⟷ ⏎ ⌫ ⌦ ⇧ ⇪ ⌘ ⌥ ⌃ ⎋ ⇥
        """)),
        Category(icon: "±", name: "Toán & số mũ", items: list("""
        ± × ÷ − ≠ ≈ ≤ ≥ ∞ √ ∛ ∑ ∏ ∫ ∂ ∆ ∇ ∈ ∉ ∩ ∪ ⊂ ⊃ ⊆ ⊇ ∧ ∨ ¬ ∀ ∃ ∴ ∵ ∝ ∠ ⊥ ∥ ° ′ ″ ‰ ‱ π Ω µ
        ¹ ² ³ ⁴ ⁵ ⁶ ⁷ ⁸ ⁹ ⁰ ⁺ ⁻ ⁼ ⁿ ₀ ₁ ₂ ₃ ₄ ₅ ₆ ₇ ₈ ₉ ¼ ½ ¾ ⅓ ⅔ ⅛ ⅜ ⅝ ⅞
        """)),
        Category(icon: "₫", name: "Tiền tệ", items: list("""
        ₫ $ € £ ¥ ₩ ₽ ₹ ฿ ₱ ₺ ₴ ₦ ¢ ¤ ₪ ₿ ₡ ₲ ₵ ₸ ₼
        """)),
        Category(icon: "①", name: "Số & chữ khoanh", items: list("""
        ① ② ③ ④ ⑤ ⑥ ⑦ ⑧ ⑨ ⑩ ⑪ ⑫ ⑬ ⑭ ⑮ ⑯ ⑰ ⑱ ⑲ ⑳ ⓪ ❶ ❷ ❸ ❹ ❺ ❻ ❼ ❽ ❾ ❿ Ⅰ Ⅱ Ⅲ Ⅳ Ⅴ Ⅵ Ⅶ Ⅷ Ⅸ Ⅹ
        ⓐ ⓑ ⓒ ⓓ ⓔ ⓕ ⓖ ⓗ ⓘ ⓙ ⓚ ⓛ ⓜ ⓝ ⓞ ⓟ ⓠ ⓡ ⓢ ⓣ ⓤ ⓥ ⓦ ⓧ ⓨ ⓩ ☐ ☑ ☒ ✓ ✔ ✗ ✘
        """)),
        Category(icon: "❝", name: "Ngoặc & dấu câu", items: list("""
        « » ‹ › “ ” ‘ ’ „ ❛ ❜ ❝ ❞ 「 」 『 』 【 】 〖 〗 〔 〕 《 》 〈 〉 ‖ ¦ § ¶ † ‡ • ‣ ◦ … ⋯ ⋮ ※ ¿ ¡ · ~ ^ \\ | _ ` { } [ ] < >
        """)),
        Category(icon: "▦", name: "Khung & hình", items: list("""
        ─ ━ │ ┃ ┌ ┐ └ ┘ ├ ┤ ┬ ┴ ┼ ═ ║ ╔ ╗ ╚ ╝ ╠ ╣ ╦ ╩ ╬ ▀ ▄ █ ░ ▒ ▓ ■ □ ▪ ▫ ▲ △ ▼ ▽ ◆ ◇ ○ ● ◎ ◉ ◐ ◑ ❖ ◈
        """)),
        Category(icon: "©", name: "Khác", items: list("""
        © ® ™ ℠ № ℅ ℗ ☎ ✆ ✉ ✂ ✎ ✐ ✏ ✑ ✒ ✕ ✖ ☢ ☣ ⚠ ⚓ ⚔ ⚖ ⚙ ⚑ ⚐ ♻ ♿ ℃ ℉ ℮ ℓ ℗
        """))
    ]

    // MARK: Kaomoji (mặt cười chữ)
    static let kaomoji: [String] = [
        "¯\\_(ツ)_/¯", "(╯°□°)╯︵ ┻━┻", "┬─┬ ノ( ゜-゜ノ)", "ಠ_ಠ", "(づ｡◕‿‿◕｡)づ", "( ͡° ͜ʖ ͡°)",
        "(｡♥‿♥｡)", "(ノ◕ヮ◕)ノ*:･ﾟ✧", "٩(◕‿◕｡)۶", "(≧▽≦)", "(^_^)", "(^o^)/", "(T_T)", "(╥﹏╥)",
        "(>_<)", "(-_-)", "(◔_◔)", "ʕ•ᴥ•ʔ", "(=^･ω･^=)", "ฅ^•ﻌ•^ฅ", "(っ˘ω˘ς)", "(づ￣ ³￣)づ",
        "(☞ﾟヮﾟ)☞", "☜(ﾟヮﾟ☜)", "ヽ(´▽`)/", "(*^▽^*)", "(≖‿≖)", "( •̀ ω •́ )✧", "(¬_¬)", "(¬‿¬)",
        "┐(´д｀)┌", "orz", "m(_ _)m", "(ง •̀_•́)ง", "ᕦ(ò_óˇ)ᕤ", "(´∩｡• ᵕ •｡∩`)", "(๑˃ᴗ˂)ﻭ", "(ᵔᴥᵔ)",
        "(•‿•)", "(✿◠‿◠)", "(*≧ω≦)", "( ˘▽˘)っ♨", "(｡•́︿•̀｡)", "(╬ Ò﹏Ó)", "(︶︹︺)", "o(╥﹏╥)o"
    ]

    // MARK: Sticker (xuất ra ảnh PNG nền trong suốt rồi copy)
    static let stickers: [Sticker] = [
        Sticker(emoji: "😂", caption: "Haha"), Sticker(emoji: "🤣", caption: "Chết cười"),
        Sticker(emoji: "😍", caption: "Yêu quá"), Sticker(emoji: "🥰", caption: "Thương"),
        Sticker(emoji: "😘", caption: "Hun cái"), Sticker(emoji: "😭", caption: "Huhu"),
        Sticker(emoji: "🥺", caption: "Năn nỉ"), Sticker(emoji: "😡", caption: "Tức quá"),
        Sticker(emoji: "🙄", caption: "Thôi đi"), Sticker(emoji: "🤔", caption: "Hmmm"),
        Sticker(emoji: "😎", caption: "Ngầu"), Sticker(emoji: "🥳", caption: "Quẩy đi"),
        Sticker(emoji: "👍", caption: "Ok nha"), Sticker(emoji: "🙏", caption: "Cảm ơn"),
        Sticker(emoji: "💪", caption: "Cố lên"), Sticker(emoji: "🤝", caption: "Chốt"),
        Sticker(emoji: "👋", caption: "Chào nè"), Sticker(emoji: "😴", caption: "Ngủ ngon"),
        Sticker(emoji: "☕", caption: "Cà phê?"), Sticker(emoji: "🍜", caption: "Đi ăn"),
        Sticker(emoji: "🌧️", caption: "Mưa rồi"), Sticker(emoji: "🎉", caption: "Chúc mừng"),
        Sticker(emoji: "🔥", caption: "Đỉnh"), Sticker(emoji: "💯", caption: "Chuẩn"),
        Sticker(emoji: "❤️", caption: ""), Sticker(emoji: "😂", caption: ""),
        Sticker(emoji: "😭", caption: ""), Sticker(emoji: "🥺", caption: "")
    ]

    /// Vẽ sticker 512×512, nền trong suốt: emoji lớn + nhãn chữ trong khung bo tròn.
    static func renderSticker(_ s: Sticker) -> UIImage {
        let size = CGSize(width: 512, height: 512)
        let fmt = UIGraphicsImageRendererFormat.preferred()
        fmt.scale = 1
        fmt.opaque = false
        return UIGraphicsImageRenderer(size: size, format: fmt).image { _ in
            let hasCaption = !s.caption.isEmpty
            let emojiFont = UIFont.systemFont(ofSize: hasCaption ? 300 : 400)
            let emojiStr = NSAttributedString(string: s.emoji, attributes: [.font: emojiFont])
            let es = emojiStr.size()
            let emojiTop: CGFloat = hasCaption ? 24 : (size.height - es.height) / 2
            emojiStr.draw(at: CGPoint(x: (size.width - es.width) / 2, y: emojiTop))

            guard hasCaption else { return }
            let para = NSMutableParagraphStyle()
            para.alignment = .center
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 60, weight: .heavy),
                .foregroundColor: UIColor(red: 0.12, green: 0.14, blue: 0.20, alpha: 1),
                .paragraphStyle: para
            ]
            let text = NSAttributedString(string: s.caption, attributes: attrs)
            let ts = text.size()
            let w = min(ts.width + 64, size.width - 16)
            let h: CGFloat = 96
            let rect = CGRect(x: (size.width - w) / 2, y: size.height - h - 24, width: w, height: h)
            let pill = UIBezierPath(roundedRect: rect, cornerRadius: h / 2)
            UIColor.white.setFill()
            pill.fill()
            UIColor(red: 0.12, green: 0.14, blue: 0.20, alpha: 1).setStroke()
            pill.lineWidth = 6
            pill.stroke()
            text.draw(in: CGRect(x: rect.minX + 8, y: rect.minY + (h - ts.height) / 2, width: rect.width - 16, height: ts.height))
        }
    }
}

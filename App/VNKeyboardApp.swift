import SwiftUI

@main
struct VNKeyboardApp: App {
    var body: some Scene { WindowGroup { ContentView() } }
}

struct ContentView: View {
    @State private var test = ""

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Cài bàn phím")) {
                    Label("Cài đặt → Cài đặt chung → Bàn phím → Bàn phím → Thêm bàn phím mới → VN Keyboard", systemImage: "1.circle.fill")
                    Label("Bấm vào VN Keyboard, bật \"Cho phép truy cập đầy đủ\" để lưu lịch sử copy", systemImage: "2.circle.fill")
                    Label("Khi đang gõ, giữ nút quả địa cầu để chuyển bàn phím", systemImage: "globe")
                }
                Section(header: Text("Cách dùng")) {
                    Label("aa â · aw ă · ee ê · oo ô · ow ơ · w ư · dd đ", systemImage: "keyboard")
                    Label("Dấu: s sắc · f huyền · r hỏi · x ngã · j nặng · z xóa dấu (gõ dấu lúc nào cũng được, tự đặt đúng chữ)", systemImage: "textformat")
                    Label("Bấm biểu tượng clipboard để lưu nội dung vừa copy", systemImage: "doc.on.clipboard")
                    Label("Bôi đen chữ rồi bấm ngôi sao để lưu từ khóa (gõ tắt = chữ cái đầu mỗi từ)", systemImage: "star.fill")
                    Label("Giữ một gợi ý để xóa", systemImage: "trash")
                }
                Section(header: Text("Tính năng mới")) {
                    Label("Nút 😀 cạnh quả địa cầu: mở bảng Emoji (có mục \"Gần đây\"), Ω ký tự đặc biệt, ツ kaomoji, 🖼️ sticker, Aa đổi phông chữ, ⚙️ cài đặt", systemImage: "face.smiling")
                    Label("Sticker: chạm để copy ảnh sticker, rồi giữ ô chat → Dán (cần Cho phép truy cập đầy đủ)", systemImage: "photo")
                    Label("Aa: bôi đen chữ (hoặc cứ gõ xong dòng) rồi chọn kiểu 𝐃ậ𝐦, 𝓥𝓲ế𝓽 𝓽𝓪𝔂, ⓣⓡòⓝ, g̶ạ̶c̶h̶ ̶n̶g̶a̶n̶g̶ ...", systemImage: "textformat.alt")
                    Label("Nút VI/EN trên thanh gợi ý: bật/tắt Telex để gõ tiếng Anh", systemImage: "globe")
                    Label("Bấm shift 2 lần = Caps Lock · tự viết hoa đầu câu · bấm cách 2 lần = dấu chấm", systemImage: "shift")
                    Label("Trang số 123 có nút #+= để mở thêm ký hiệu [ ] { } # % ^ * € £ ¥ •", systemImage: "number")
                    Label("Gõ mưa: mưa hoặc muaw đều ra \"mưa\"", systemImage: "cloud.rain")
                }
                Section(header: Text("Dịch, giao diện, tiện ích")) {
                    Label("🌐 Dịch: tự phát hiện ngôn ngữ (Việt ↔ Anh tự động hoặc chọn 22 ngôn ngữ). Bôi đen chữ hoặc gõ xong dòng rồi bấm Dịch → Thay thế / Thêm dưới / Copy", systemImage: "character.bubble")
                    Label("🎨 Giao diện: mẫu có sẵn, chỉnh màu nền / phím / chữ / viền / nhấn, bo góc, độ đặc, ảnh nền (copy ảnh rồi bấm Dán ảnh nền)", systemImage: "paintpalette")
                    Label("Vuốt ngang trên phím cách để dời con trỏ", systemImage: "arrow.left.and.right")
                    Label("Aa còn có: IN HOA, in thường, Viết Hoa Chữ Đầu, Bỏ dấu tiếng Việt", systemImage: "textformat.size")
                }
                Section(header: Text("Thử gõ")) {
                    TextField("Chạm vào đây rồi chuyển sang VN Keyboard", text: $test)
                }
                Section {
                    HStack {
                        Spacer()
                        Text("Tạo bởi Nhaatj2007").font(.footnote).foregroundColor(.secondary)
                        Spacer()
                    }
                }
            }
            .navigationTitle("VN Keyboard")
        }
    }
}

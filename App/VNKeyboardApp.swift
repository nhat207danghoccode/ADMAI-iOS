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

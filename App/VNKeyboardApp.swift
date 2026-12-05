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
                    Text("1. Cài đặt → Cài đặt chung → Bàn phím → Bàn phím → Thêm bàn phím mới → chọn VN Keyboard.")
                    Text("2. Bấm vào VN Keyboard trong danh sách → bật \"Cho phép truy cập đầy đủ\" (để lưu lịch sử copy).")
                    Text("3. Khi đang gõ, giữ biểu tượng 🌐 để chuyển sang VN Keyboard.")
                }
                Section(header: Text("Cách dùng")) {
                    Text("Gõ Telex: aa=â, aw=ă, ee=ê, oo=ô, ow=ơ, uw=ư, dd=đ. Dấu: s sắc, f huyền, r hỏi, x ngã, j nặng, z xóa dấu.")
                    Text("📋: lưu nội dung đang copy vào lịch sử. Khi không gõ, thanh gợi ý hiện lịch sử, chạm để dán.")
                    Text("⭐: bôi đen một đoạn chữ rồi bấm ⭐ để lưu thành từ khóa. Gõ tắt (chữ cái đầu mỗi từ, VD \"số điện thoại\" → sdt) sẽ hiện gợi ý.")
                    Text("Giữ một gợi ý để xóa.")
                }
                Section(header: Text("Thử gõ")) {
                    TextField("Chạm vào đây rồi chuyển sang VN Keyboard", text: $test)
                }
            }
            .navigationTitle("VN Keyboard")
        }
    }
}

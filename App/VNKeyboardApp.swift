import SwiftUI
import Photos

@main
struct VNKeyboardApp: App {
    var body: some Scene { WindowGroup { ContentView() } }
}

struct ContentView: View {
    @State private var photoStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)

    private var photoText: String {
        switch photoStatus {
        case .authorized: return "Đã cấp quyền Ảnh (tất cả ảnh)"
        case .limited: return "Đã cấp quyền Ảnh (một số ảnh)"
        case .notDetermined: return "Chưa cấp quyền Ảnh"
        default: return "Đã từ chối: vào Cài đặt → VN Keyboard → Ảnh để bật lại"
        }
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Cài bàn phím")) {
                    Label("Cài đặt → Cài đặt chung → Bàn phím → Bàn phím → Thêm bàn phím mới → VN Keyboard", systemImage: "1.circle.fill")
                    Label("Bấm vào VN Keyboard, bật \"Cho phép truy cập đầy đủ\" (cần cho sticker, dịch, lưu copy)", systemImage: "2.circle.fill")
                    Label("Khi đang gõ, giữ nút quả địa cầu để chuyển bàn phím", systemImage: "globe")
                }
                Section(header: Text("Ảnh trong thư viện (làm sticker GIF)")) {
                    Text(photoText)
                    Button("Cấp quyền Ảnh") {
                        PHPhotoLibrary.requestAuthorization(for: .readWrite) { s in
                            DispatchQueue.main.async { photoStatus = s }
                        }
                    }
                }
                Section(header: Text("Một số tính năng")) {
                    Label("Gõ Telex tiếng Việt, gõ tiếng Anh (deepseek, keep...) vẫn ra đúng chữ", systemImage: "keyboard")
                    Label("Vuốt thanh trên cùng (chạm chỗ nào cũng được) sang trái: tạo GIF, GIF mạng, ảnh thư viện, vẽ rồi gửi", systemImage: "hand.draw")
                    Label("Nút ☰: emoji, ký tự đặc biệt, đổi phông chữ, dịch, giao diện", systemImage: "face.smiling")
                    Label("Kho copy tự lưu, ⭐ lưu từ khóa gõ tắt", systemImage: "doc.on.clipboard")
                }
                Section {
                    HStack {
                        Spacer()
                        Text("Tạo bởi Nhat2007").font(.footnote).foregroundColor(.secondary)
                        Spacer()
                    }
                }
            }
            .navigationTitle("VN Keyboard")
        }
    }
}

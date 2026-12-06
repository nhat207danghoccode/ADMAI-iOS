# VN Keyboard iOS — build thẳng bằng GitHub Actions

Tạo bởi **Nhaatj2007**.

Bàn phím tiếng Việt (Telex) cho iOS, có gợi ý từ khóa custom và lưu lịch sử copy.
Không cần Mac: GitHub Actions (macOS runner) build ra `VNKeyboard-unsigned.ipa`, rồi ký/cài bằng Sideloadly trên Windows.

## Build
1. Đẩy toàn bộ repo này lên GitHub (nhánh `main`).
2. Tab **Actions** → **Build VNKeyboard IPA** → **Run workflow** (hoặc tự chạy mỗi lần push vào `main`).
3. Chạy xong, tải artifact **VNKeyboard-unsigned-ipa** → bên trong là `VNKeyboard-unsigned.ipa`.

Workflow dùng XcodeGen đọc `project.yml` để tạo project Xcode (app + keyboard extension), nên repo không cần file `.xcodeproj`.

## Cài
1. Mở Sideloadly, kéo `VNKeyboard-unsigned.ipa` vào, nhập Apple ID, bấm Start. Đừng tick tùy chọn xóa app extension nếu có.
2. iPhone: Cài đặt → Cài đặt chung → VPN & Quản lý thiết bị → Tin cậy.
3. Cài đặt → Cài đặt chung → Bàn phím → Bàn phím → Thêm bàn phím mới → **VN Keyboard**.
4. Bấm vào VN Keyboard → bật **Cho phép truy cập đầy đủ**.
5. Apple ID miễn phí: app hết hạn sau 7 ngày, cần ký lại. Không đưa Apple ID vào GitHub.

## Dùng
- Telex: aa=â, aw=ă, ee=ê, oo=ô, ow=ơ, w=ư (bấm w đứng một mình hoặc uw đều ra ư), dd=đ; dấu s f r x j, z xóa dấu.
- Nút clipboard lưu nội dung đang copy; khi không gõ, thanh gợi ý hiện lịch sử copy, chạm để dán.
- Nút ngôi sao: bôi đen chữ rồi bấm để lưu thành từ khóa. Gõ tắt là chữ cái đầu mỗi từ (số điện thoại → `sdt`) sẽ hiện gợi ý.
- Giữ một gợi ý để xóa.

## Cấu trúc
- `project.yml` — định nghĩa 2 target (app + keyboard extension)
- `App/` — app chứa (hướng dẫn cài, ô thử gõ, icon)
- `Assets/icon.svg` — icon dạng SVG gốc
- `Keyboard/` — `KeyboardViewController.swift`, `Telex.swift`, `Store.swift`
- `.github/workflows/build-ios.yml` — workflow build IPA

Đổi bundle ID trong `project.yml` nếu `com.nhat207danghoccode.*` bị trùng khi ký.

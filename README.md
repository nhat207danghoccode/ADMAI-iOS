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

### Tính năng mới
- **Sửa lỗi Telex**: `muaw` / `cuaw` / `chuaw` giờ ra `mưa` / `cưa` / `chưa` (trước đây ra `muă`). `quaw` vẫn ra `quă`.
- **Bảng 😀** (nút cạnh quả địa cầu), thanh dưới có 8 mục:
  - 😀 Emoji, 10 nhóm + mục "Gần đây" (tự lưu).
  - Ω Ký tự đặc biệt: sao/hoa, mũi tên, toán & số mũ, tiền tệ, số khoanh, ngoặc/dấu câu, khung/hình...
  - ツ Kaomoji (mặt cười chữ).
  - 🖼️ Sticker: chạm để copy ảnh PNG nền trong suốt, rồi giữ ô chat → Dán. Cần Full Access.
  - Aa Phông chữ: 𝐃ậ𝐦, 𝑁𝑔ℎ𝑖ê𝑛𝑔, viết tay, gothic, tròn, vuông, toàn chiều rộng, chữ hoa nhỏ, lật ngược, gạch ngang/gạch chân... Bôi đen chữ rồi chọn; nếu không bôi đen thì đổi dòng đang gõ. "Về chữ gốc" để hoàn tác.
  - 🌐 Dịch: tự phát hiện ngôn ngữ (offline bằng NaturalLanguage, xác nhận lại bằng server). "Tự động" = Việt → Anh, ngôn ngữ khác → Việt; hoặc chọn 1 trong 22 ngôn ngữ. Nguồn dịch: chữ bôi đen, nếu không có thì dòng đang gõ, nếu trống thì clipboard. Nút Thay thế / Thêm dưới / Copy. Cần Full Access + mạng.
  - 🎨 Giao diện: 10 mẫu, chỉnh màu nền/phím/phím chức năng/chữ/nhấn/viền, độ dày viền, bo góc, độ đặc của phím, ảnh nền (copy ảnh rồi bấm "Dán ảnh nền", chỉnh độ tối). Lưu trong bàn phím.
  - ⚙️ Cài đặt: rung phím, tự viết hoa, bấm cách 2 lần = dấu chấm, bật/tắt Telex.
- Vuốt ngang trên phím cách để dời con trỏ.
- Aa có thêm: IN HOA, in thường, Viết Hoa Chữ Đầu, Bỏ dấu tiếng Việt.
- Nút **VI/EN** trên thanh gợi ý: tắt Telex để gõ tiếng Anh.
- Shift bấm 2 lần = Caps Lock; tự viết hoa đầu câu; trang ký hiệu thứ 2 (`#+=`).
- Cấu trúc thêm: `Library.swift` (dữ liệu emoji/ký tự/sticker), `PickerPanel.swift` (bảng chọn), `FancyText.swift` + `FancyTextData.swift` (đổi phông), `Translator.swift` + `TranslateView.swift` (dịch), `ThemeStore.swift` + `ThemeEditorView.swift` (giao diện).

## Cấu trúc
- `project.yml` — định nghĩa 2 target (app + keyboard extension)
- `App/` — app chứa (hướng dẫn cài, ô thử gõ, icon)
- `Assets/icon.svg` — icon dạng SVG gốc
- `Keyboard/` — `KeyboardViewController.swift`, `Telex.swift`, `Store.swift`
- `.github/workflows/build-ios.yml` — workflow build IPA

Đổi bundle ID trong `project.yml` nếu `com.nhat207danghoccode.*` bị trùng khi ký.


### Cập nhật: sticker GIF
- Khung sticker (vuốt thanh trên cùng sang trái, chạm chỗ nào trong thanh cũng vuốt được) giờ gồm 4 tab, icon SVG:
  - **Tạo**: chữ + emoji dễ thương + kiểu khung + chuyển động (Nảy, Lắc, Đập, Đưa, Lượn, Bung) → **GIF động**. Chọn "Tĩnh" nếu muốn PNG.
  - **GIF**: sticker GIF động từ GIPHY (Hot, Dễ thương, Mèo, Yêu...; "Chữ gõ" tìm theo chữ đang gõ). Chạm là copy sẵn.
  - **Ảnh**: chọn ảnh từ thư viện (hoặc dán ảnh đã copy) → sticker GIF. Cấp quyền Ảnh một lần trong app VN Keyboard.
  - **Vẽ**: vẽ tay rồi gửi thành GIF.
- Bấm **Gửi** là GIF đã nằm sẵn trong clipboard dưới dạng GIF thật (không phải ảnh). iOS không cho bàn phím tự gửi vào app khác, nên chỉ còn một thao tác: chạm giữ ô chat → Dán.
- Nếu GIPHY báo giới hạn: lấy khóa miễn phí ở developers.giphy.com rồi thay `GifNet.apiKey` trong `Keyboard/StickerStudio.swift`.
- Telex: gõ `deepseek`, `deep`, `keep`... ra đúng chữ, không còn nháy qua `dêp`.

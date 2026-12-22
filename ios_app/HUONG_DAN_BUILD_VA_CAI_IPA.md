# Hướng Dẫn Xuất & Cài Đặt `VietDung2.ipa` Lên iPad & iPhone (Chuẩn Appllama Universal)

## 1. Cấu Trúc Dự Án Universal (`iPhone + iPad`)
Thư mục `M:\___VIETDUNG\ios_app\` đã bao gồm trọn bộ dự án **SwiftUI Universal (`TARGETED_DEVICE_FAMILY: "1,2"`, iOS/iPadOS 16.0+)**:
- **Hoạt động độc lập 100% Offline:** Đóng gói trực tiếp kho học liệu thật `Sources/Resources/standalone_seed.json` (360 ngày IELTS `0 -> 7.0`, 3.000+ từ Oxford, 39 bài báo khoa học song ngữ, 60 bài Piano Yamaha P-45B).
- **Thích ứng thông minh theo thiết bị:**
  - **Trên iPad:** Giao diện `NavigationSplitView` nhiều cột, đọc song ngữ 2 cột cạnh nhau, hỗ trợ `Split View / Stage Manager` và phím tắt bàn phím rời (`Cmd + 1..5`, `Cmd + K`).
  - **Trên iPhone:** Thanh `TabView` 5 phân hệ chuẩn Apple HIG, không tràn hay gãy chữ, lật thẻ Flashcard có rung xúc giác `Haptic`.
- **Kết nối AI riêng & Đồng bộ đa thiết bị:** Lưu khóa AI (`Mirai / OpenAI`) và khóa ghép PC 1 lần trong **iOS Keychain**; hỗ trợ đồng bộ qua mạng LAN/Tailscale hoặc qua tệp trên **Google Drive (`UPDATE VIETDUNG`) / iCloud Drive**; tự động nhận cộng/trừ tiền ngân hàng qua **Phím tắt iOS (`vietdung://bank-alert?text=...`)**.

---

## 2. Cách Xuất File `VietDung2.ipa` & Đưa Lên `G:\My Drive\UPDATE VIETDUNG`
1. Đẩy thư mục `ios_app/` và `.github/workflows/build-ios-ipa.yml` lên GitHub repository cá nhân (Private hoặc Public), vào tab **Actions -> Build VietDung2 Universal iOS & iPadOS IPA -> Run workflow**.
2. Tải gói `VietDung2.ipa` từ mục Artifacts về lưu tại **`G:\My Drive\UPDATE VIETDUNG\VietDung2.ipa`**.
3. Cài đặt lên iPad / iPhone:
   - **Lần đầu (hoặc qua SideStore / AltStore tự gia hạn trên máy không cần bật PC):** Mở **Sideloadly** hoặc **SideStore**, chọn `VietDung2.ipa` và cài đặt bằng Apple ID cá nhân.
   - **Lưu ý về Chế độ Nhà phát triển (Developer Mode trên iOS 16+):** Với tài khoản Apple ID cá nhân miễn phí (sideload), Apple bắt buộc bật *Developer Mode* trong Cài đặt iOS. Cách duy nhất để chạy ứng dụng gốc mà **tắt được Developer Mode** là phân phối qua **Apple TestFlight / App Store** (tài khoản Apple Developer \$99/năm).

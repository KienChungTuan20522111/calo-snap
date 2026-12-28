# CaloSnap v1.3 – App quản lý Calo, Vi chất & Gợi ý ăn uống bằng AI (Android / Flutter)

📥 **Tải nhanh APK cài đặt cho Android (`v1.3.0`, ~20 MB):** [**CaloSnap-v1.3-arm64.apk**](https://github.com/KienChungTuan20522111/calo-snap/raw/main/releases/CaloSnap-v1.3-arm64.apk)

Ứng dụng Android viết bằng **Flutter** giúp **chụp ảnh nhanh (kèm Widget màn hình chính)** hoặc **mô tả bữa ăn bằng lời** để tính calo, **3 nhóm Macro (Đạm / Tinh bột / Béo)** cùng **15 chỉ số Macro mở rộng & Vi chất quan trọng (Chất xơ, Omega-3, Đường, Béo bão hòa, Cholesterol, Natri, Kali, Canxi, Sắt, Magie, Kẽm, Vitamin A/C/D/B12)** qua **Google Gemini API**, kèm **gợi ý món ăn bù dưỡng chất** theo mức tiêu thụ hiện tại, biểu đồ cân nặng & calo, lưu cục bộ **SQLite**, xuất/nhập JSON và đồng bộ 2 chiều với **Google Drive**.

## Điểm mới trên v1.3
- **🥗 Đo lường 15 chỉ số Macro mở rộng & Vi chất quan trọng (Micronutrients):**
  - Tự động ước tính và tổng hợp theo từng món ăn (cả khi chụp ảnh AI, mô tả món ăn hoặc chỉnh sửa chi tiết):
    - *Đa lượng mở rộng & Giới hạn:* **Chất xơ (Fiber)**, **Omega-3**, **Đường (Sugar)**, **Béo bão hòa (Saturated Fat)**, **Cholesterol**.
    - *Khoáng chất & Điện giải:* **Natri / Muối (Sodium)**, **Kali (Potassium)**, **Canxi (Calcium)**, **Sắt (Iron)**, **Magie (Magnesium)**, **Kẽm (Zinc)**.
    - *Vitamin thiết yếu:* **Vitamin A**, **Vitamin C**, **Vitamin D**, **Vitamin B12**.
  - Tự động tính ngưỡng mục tiêu khuyến nghị (RDA theo giới tính, độ tuổi, mức calo) và giới hạn trần an toàn theo WHO, chấm **Điểm cân bằng dinh dưỡng (0–100)** cho **Hôm nay** và **Trung bình 7 ngày**.
- **🍲 Gợi ý chế độ ăn dựa vào mức tiêu thụ hiện tại ("Ăn gì để bù chất gì?"):**
  - Tự động phát hiện các dưỡng chất đang thiếu (Đạm, Chất xơ, Sắt, Canxi, Vitamin C/D...) và gợi ý ngay **các món ăn quen thuộc của người Việt** khớp ngân sách calo còn lại (kèm nút **`+ Ghi món`** 1 chạm vào nhật ký).
  - Cảnh báo sớm khi **Natri (muối), Đường, Béo bão hòa hoặc Cholesterol** sắp chạm hoặc vượt ngưỡng kèm mẹo điều chỉnh bữa tiếp theo.
  - Tích hợp nút **`✨ AI gợi ý thực đơn bù dưỡng chất`**: Gemini thiết kế riêng 3 món Việt phù hợp lượng calo còn lại, bù đúng vi chất thiếu và tránh các chỉ số đang vượt ngưỡng.

## Điểm mới trên v1.2
- **📲 Tiện ích màn hình chính (Android Home Screen Widget):**
  - Hiển thị trực tiếp calo **Còn lại / Đã nạp / Mục tiêu**, thanh tiến độ và chỉ số **Đạm • Bột • Béo** ngay ngoài màn hình chính (tự động đồng bộ mỗi khi thêm/sửa món và tự reset sang ngày mới).
  - Tích hợp 2 nút thao tác nhanh trên Widget: **`📸 Chụp nhanh`** (bật thẳng Camera ngay lập tức) và **`✨ Mô tả AI`** (mở thẳng ô nhập mô tả).
  - Hỗ trợ nút **Ghim Widget ra màn hình chính** 1 chạm trong *Cài đặt*.
- **⚡ Chụp nhanh & Xác nhận nhanh 1 chạm (Quick Snap & Quick Confirm):**
  - Bấm **Chụp nhanh** mở thẳng Camera (bỏ qua menu trung gian).
  - Sau khi Gemini AI nhận diện xong, hiện ngay **Thẻ Xác nhận nhanh** gọn gàng: nút tăng/giảm khẩu phần nhanh `-25% / +25%` cho từng món, nút lớn **`⚡ Xác nhận lưu`** 1 chạm, nút **`📸 Lưu & chụp tiếp`** để chụp liên hoàn nhiều món, và tùy chọn **Tự động xác nhận sau 5 giây** (chạm bất kỳ đâu sẽ tạm dừng đếm ngược).

## Điểm mới trên v1.1
- **✨ Mô tả món ăn bằng AI:** Nút chuyên biệt ngay màn hình chính — chỉ cần gõ tự nhiên như *"1 tô phở bò tái nạm tô lớn, thêm 1 quẩy và 1 ly cà phê sữa đá ít đường"*, Gemini AI tự tách từng món, tính khối lượng (g), calo và Đạm/Tinh bột/Béo kèm các mẫu gợi ý nhanh.
- **🎨 Giao diện Modern & Sinh động:** Thiết kế Material 3 Vibrant với thẻ Hero chuyển sắc (gradient), vòng tròn calo phát sáng có hiệu ứng chuyển động mượt, thẻ Macro phân màu trực quan, huy hiệu icon màu cho từng bữa ăn & mục cài đặt (hỗ trợ cả Chế độ Sáng & Tối).
- **☁️ Nâng cấp kết nối Google Drive:**
  - Sửa bố cục thẻ Google Drive thoáng, rõ ràng (không bị ép chữ trên màn hình điện thoại).
  - Tích hợp **Hướng dẫn bật OAuth & đọc trực tiếp mã SHA-1 thực tế của APK đang cài** ngay trong ứng dụng (có nút Sao chép 1 chạm + mở thẳng trang Google Cloud Console).
  - Tự động nhận diện và hướng dẫn khắc phục cụ thể cho từng lỗi (`UNREGISTERED_ON_API_CONSOLE`, chưa bật *Google Drive API*, hoặc thiếu *Test Users*), kèm tự làm mới token khi hết hạn (HTTP 401).

---

## 1. Cấu hình Gemini API Key (để chụp ảnh & mô tả món ăn tính calo)
1. Mở app **CaloSnap** → tab **Cài đặt** → mục **Gemini AI** → bấm **Mở AI Studio lấy Key** (hoặc vào https://aistudio.google.com/apikey).
2. Dán **Gemini API Key** (model mặc định: `gemini-3.8-flash`) → nhấn **Kiểm tra kết nối AI**.

---

## 2. Cấu hình Google Drive Sync (1 lần duy nhất ngay trên điện thoại)
Google Play Services yêu cầu đăng ký **Package Name** và mã **SHA-1** của APK trên một Google Cloud Project (bạn có thể dùng ngay **`Default Gemini Project`** có sẵn khi tạo Gemini API Key):

1. Trong app **CaloSnap**, vào **Cài đặt → Đồng bộ Google Drive → Hướng dẫn bật OAuth & lấy SHA-1**.
2. Bấm **Mở trang bật Drive API** để bật *Google Drive API* cho project.
3. Bấm **Sao chép** `Package name` (`com.calosnap.calo_snap`) và mã `SHA-1` hiển thị sẵn trên màn hình → bấm **Mở trang tạo OAuth Client**:
   - **Application type:** bắt buộc chọn **`Android`** *(không chọn Web hay Desktop)*.
   - Dán `Package name` và `SHA-1` vừa sao chép rồi bấm **Create**.
   *(Mã SHA-1 của bản APK release đi kèm: `35:9E:70:B6:D4:45:2E:66:D8:DF:9E:5C:AD:87:2B:0B:F9:ED:54:4E`; nếu bạn tự build bằng khóa riêng trên máy tính, app sẽ tự động đọc và hiện đúng mã SHA-1 của máy bạn).*
4. Nếu màn hình *OAuth consent screen* đang ở chế độ **Testing**, bấm **Mở trang Test Users** và thêm địa chỉ Gmail của bạn vào danh sách *Test users*.
5. Chờ khoảng 1–2 phút cho Google đồng bộ rồi quay lại app bấm **Kết nối Google Drive**.

---

## 3. Tự build từ mã nguồn
Yêu cầu: Flutter SDK (stable) + Android SDK + JDK 17/21.

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

File APK sau khi build nằm tại: `build/app/outputs/flutter-apk/app-release.apk`

# CaloSnap – App quản lý Calo & Cân nặng bằng AI (Android / Flutter)

Ứng dụng Android viết bằng **Flutter** giúp chụp ảnh món ăn để ước tính calo & dinh dưỡng (Đạm / Tinh bột / Chất béo) qua **Google Gemini API**, theo dõi nhật ký ăn uống, biểu đồ cân nặng & calo theo tuần/tháng, lưu cục bộ bằng **SQLite**, xuất/nhập file JSON và đồng bộ 2 chiều với **Google Drive**.

## Tính năng chính
- **Hồ sơ cá nhân & Mục tiêu (BMR / TDEE):** Công thức Mifflin-St Jeor, tự tính mục tiêu calo/ngày và tỉ lệ macro (Đạm, Tinh bột, Chất béo), hoặc tự đặt mức calo tùy chỉnh.
- **Nhận diện món ăn từ ảnh (Gemini API):**
  - Chụp ảnh trực tiếp hoặc chọn từ thư viện; tối ưu nhận diện món Việt (phở, bún bò, cơm tấm, bánh mì...) & đồ uống.
  - Có ô gợi ý cho AI (ví dụ: *"phở bò tái tô lớn, ít bánh"*) và nút phân tích lại.
  - Chỉnh sửa tên món, khẩu phần nhanh (`×0.5` đến `×2.0`), hoặc đổi số gram để tự động tính lại calo & macro theo tỉ lệ.
  - Hỗ trợ nhập thủ công (có thể nhờ AI ước tính từ mô tả chữ) và chọn nhanh từ **Món gần đây**.
- **Quản lý cân nặng:** Ghi cân nặng theo ngày, tính BMI (chuẩn châu Á – WHO), tiến độ tới mục tiêu và biểu đồ đường theo `1T / 3T / 6T / 1N / Tất cả` kèm đường mục tiêu.
- **Thống kê 7 ngày & 30 ngày:** Biểu đồ cột calo mỗi ngày so với mục tiêu, trung bình/ngày, số ngày đạt mục tiêu, biểu đồ tròn tỉ lệ macro và xu hướng cân nặng.
- **Đa ngôn ngữ & Giao diện:** Tiếng Việt / English, chế độ Sáng / Tối / Theo hệ thống (Material 3).
- **Sao lưu & Đồng bộ:**
  - Lưu cục bộ trên máy (SQLite – dùng offline không cần tài khoản).
  - Xuất / chia sẻ / nhập lại file sao lưu `.json` (hỗ trợ **Gộp bản mới nhất** hoặc **Thay thế toàn bộ**).
  - Kết nối **Google Drive** (`drive.file` scope – chỉ truy cập thư mục `CaloSnap/calosnap_backup.json` do app tạo): đồng bộ 2 chiều, sao lưu lên Drive hoặc khôi phục từ Drive.

---

## 1. Cấu hình Gemini API Key (để chụp ảnh tính calo)
1. Truy cập [Google AI Studio](https://aistudio.google.com/apikey) và tạo một API key miễn phí.
2. Mở app **CaloSnap** → tab **Cài đặt (Settings)** → mục **AI nhận diện món ăn** → nhập **Gemini API key** (model mặc định: `gemini-3.8-flash`, có thể đổi sang model Gemini khác nếu muốn).
3. Nhấn **Kiểm tra kết nối** để xác nhận key hoạt động.

---

## 2. Cấu hình Google Drive Sync (tùy chọn)
Google Sign-In trên Android yêu cầu đăng ký **Package Name** và mã **SHA-1** của chứng chỉ ký APK trên Google Cloud Console:

1. Mở [Google Cloud Console](https://console.cloud.google.com/), tạo project (hoặc chọn project có sẵn).
2. Bật **Google Drive API** trong *APIs & Services → Library*.
3. Cấu hình *OAuth consent screen* (External → thêm email của bạn vào danh sách *Test users* khi đang thử nghiệm).
4. Vào *APIs & Services → Credentials → Create Credentials → OAuth client ID*:
   - **Application type:** `Android`
   - **Package name:** `com.calosnap.calo_snap`
   - **SHA-1 certificate fingerprint** (của bản APK đi kèm trong `android/app/calosnap-release.jks`):
     ```
     35:9E:70:B6:D4:45:2E:66:D8:DF:9E:5C:AD:87:2B:0B:F9:ED:54:4E
     ```
     *(Nếu bạn tự tạo keystore riêng, lấy SHA-1 bằng lệnh `keytool -list -v -keystore <path.jks>`).*
5. Sau khi tạo xong Android OAuth Client ID, mở app → **Cài đặt → Google Drive → Kết nối Google Drive**.

---

## 3. Tự build từ mã nguồn
Yêu cầu: Flutter SDK (stable) + Android SDK + JDK 17/21.

```bash
cd calo_snap
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

File APK sau khi build nằm tại:
`build/app/outputs/flutter-apk/app-release.apk`

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'state.dart';

/// Lightweight bilingual strings (Vietnamese / English) – v1.1.
const Map<String, Map<String, String>> _strings = {
  'appName': {'vi': 'CaloSnap', 'en': 'CaloSnap'},
  // Navigation
  'navToday': {'vi': 'Hôm nay', 'en': 'Today'},
  'navWeight': {'vi': 'Cân nặng', 'en': 'Weight'},
  'navStats': {'vi': 'Thống kê', 'en': 'Stats'},
  'navSettings': {'vi': 'Cài đặt', 'en': 'Settings'},
  // Meals
  'breakfast': {'vi': 'Bữa sáng', 'en': 'Breakfast'},
  'lunch': {'vi': 'Bữa trưa', 'en': 'Lunch'},
  'dinner': {'vi': 'Bữa tối', 'en': 'Dinner'},
  'snack': {'vi': 'Ăn vặt', 'en': 'Snack'},
  // Today
  'eaten': {'vi': 'Đã nạp', 'en': 'Eaten'},
  'remaining': {'vi': 'Còn lại', 'en': 'Remaining'},
  'over': {'vi': 'Vượt mức', 'en': 'Over'},
  'goal': {'vi': 'Mục tiêu', 'en': 'Goal'},
  'protein': {'vi': 'Đạm', 'en': 'Protein'},
  'carbs': {'vi': 'Tinh bột', 'en': 'Carbs'},
  'fat': {'vi': 'Chất béo', 'en': 'Fat'},
  'kcal': {'vi': 'kcal', 'en': 'kcal'},
  'noFood': {'vi': 'Chưa ghi món nào cho bữa này', 'en': 'No food logged yet'},
  'takePhoto': {'vi': 'Chụp ảnh AI', 'en': 'Snap photo'},
  'takePhotoSub': {'vi': 'Nhận diện từ camera', 'en': 'Analyze with camera'},
  'fromGallery': {'vi': 'Thư viện ảnh', 'en': 'Photo gallery'},
  'describeFood': {'vi': 'Mô tả món ăn', 'en': 'Describe meal'},
  'describeFoodSub': {'vi': 'AI tính calo từ lời tả', 'en': 'AI estimates from text'},
  'manualEntry': {'vi': 'Nhập thủ công', 'en': 'Manual entry'},
  'recentFoods': {'vi': 'Món gần đây', 'en': 'Recent foods'},
  'addFood': {'vi': 'Thêm món', 'en': 'Add food'},
  'today': {'vi': 'Hôm nay', 'en': 'Today'},
  'yesterday': {'vi': 'Hôm qua', 'en': 'Yesterday'},
  'delete': {'vi': 'Xóa', 'en': 'Delete'},
  'deleted': {'vi': 'Đã xóa', 'en': 'Deleted'},
  'undo': {'vi': 'Hoàn tác', 'en': 'Undo'},
  'edit': {'vi': 'Sửa', 'en': 'Edit'},
  'cancel': {'vi': 'Hủy', 'en': 'Cancel'},
  'save': {'vi': 'Lưu vào nhật ký', 'en': 'Save to diary'},
  'saveShort': {'vi': 'Lưu', 'en': 'Save'},
  'ok': {'vi': 'OK', 'en': 'OK'},
  'close': {'vi': 'Đóng', 'en': 'Close'},
  'copied': {'vi': 'Đã sao chép vào bộ nhớ tạm', 'en': 'Copied to clipboard'},
  'copy': {'vi': 'Sao chép', 'en': 'Copy'},
  // Describe & Analyze
  'describeTitle': {'vi': 'Mô tả bữa ăn cho AI', 'en': 'Describe your meal'},
  'describeHint': {
    'vi':
        'Ví dụ: 1 tô phở bò tái nạm tô lớn, thêm 1 quẩy và 1 ly cà phê sữa đá ít đường...',
    'en':
        'E.g. 1 large bowl of beef pho, 2 fried eggs, and an iced milk coffee with less sugar...'
  },
  'describeHelper': {
    'vi':
        'Ghi rõ số lượng, kích cỡ (tô nhỏ/lớn, số gram, ít cơm, không đường...) để AI tính chuẩn hơn.',
    'en':
        'Include amounts or sizes (small/large bowl, grams, less sugar...) for higher accuracy.'
  },
  'calcCaloAi': {'vi': 'Tính calo bằng AI', 'en': 'Calculate with AI'},
  'quickExamples': {'vi': 'Gợi ý mẫu thử nhanh', 'en': 'Quick examples'},
  'ex1': {
    'vi': '1 tô phở bò tái + 1 ly trà đá',
    'en': '1 bowl of rare beef pho + iced tea'
  },
  'ex2': {
    'vi': 'Cơm tấm sườn bì chả + trứng ốp la',
    'en': 'Broken rice with grilled pork chop & fried egg'
  },
  'ex3': {
    'vi': '2 quả trứng luộc, 1 củ khoai lang 150g, 1 hộp sữa không đường',
    'en': '2 boiled eggs, 150g sweet potato, 1 unsweetened milk box'
  },
  'ex4': {
    'vi': '1 ổ bánh mì thịt đầy đủ + 1 ly cà phê sữa đá ít đường',
    'en': '1 Vietnamese pork banh mi + iced milk coffee less sugar'
  },
  'analyzing': {
    'vi': 'Gemini AI đang phân tích dinh dưỡng...',
    'en': 'Gemini AI is calculating nutrition...'
  },
  'analyzeFailed': {'vi': 'Phân tích thất bại', 'en': 'Analysis failed'},
  'retry': {'vi': 'Thử lại', 'en': 'Retry'},
  'reanalyze': {'vi': 'Tính lại', 'en': 'Re-analyze'},
  'hintForAi': {
    'vi': 'Gợi ý thêm cho AI (vd: "phở bò tái, tô lớn")',
    'en': 'Extra hint for AI (e.g. "large beef pho")'
  },
  'detectedItems': {'vi': 'Kết quả phân tích AI', 'en': 'AI nutrition breakdown'},
  'addItem': {'vi': 'Thêm món thủ công', 'en': 'Add item manually'},
  'foodName': {'vi': 'Tên món', 'en': 'Food name'},
  'grams': {'vi': 'Khối lượng (g)', 'en': 'Weight (g)'},
  'calories': {'vi': 'Calo (kcal)', 'en': 'Calories (kcal)'},
  'proteinG': {'vi': 'Đạm (g)', 'en': 'Protein (g)'},
  'carbsG': {'vi': 'Tinh bột (g)', 'en': 'Carbs (g)'},
  'fatG': {'vi': 'Chất béo (g)', 'en': 'Fat (g)'},
  'portion': {'vi': 'Hệ số khẩu phần', 'en': 'Portion multiplier'},
  'meal': {'vi': 'Bữa', 'en': 'Meal'},
  'total': {'vi': 'Tổng cộng', 'en': 'Total'},
  'confidence': {'vi': 'Độ tin cậy', 'en': 'Confidence'},
  'aiNote': {
    'vi': 'Số liệu AI là ước tính — bạn có thể chỉnh trực tiếp bên dưới.',
    'en': 'AI numbers are estimates — tweak any field below.'
  },
  'noApiKey': {
    'vi': 'Chưa nhập Gemini API key. Vào Cài đặt để dán key trước khi dùng AI.',
    'en': 'No Gemini API key yet. Add your key in Settings to use AI.'
  },
  'goSettings': {'vi': 'Mở Cài đặt', 'en': 'Open Settings'},
  'noFoodDetected': {
    'vi': 'Chưa nhận diện được món ăn nào. Hãy mô tả rõ hơn hoặc chụp lại.',
    'en': 'No food recognized. Try adding more detail or another photo.'
  },
  'enterDescriptionFirst': {
    'vi': 'Hãy nhập mô tả món ăn trước khi phân tích',
    'en': 'Please type what you ate first'
  },
  'saved': {'vi': 'Đã lưu vào nhật ký!', 'en': 'Saved to diary!'},
  'editFood': {'vi': 'Chỉnh sửa món ăn', 'en': 'Edit food entry'},
  'required': {'vi': 'Vui lòng nhập tên món ăn', 'en': 'Food name is required'},
  'autoScale': {
    'vi': 'Đổi gram tự nhân lại calo & macro',
    'en': 'Auto-scale calories & macros with weight'
  },
  // Weight
  'currentWeight': {'vi': 'Hiện tại', 'en': 'Current'},
  'startWeight': {'vi': 'Ban đầu', 'en': 'Start'},
  'targetWeight': {'vi': 'Mục tiêu', 'en': 'Target'},
  'logWeight': {'vi': 'Cập nhật cân nặng', 'en': 'Log weight'},
  'weightKg': {'vi': 'Cân nặng (kg)', 'en': 'Weight (kg)'},
  'date': {'vi': 'Ngày', 'en': 'Date'},
  'history': {'vi': 'Lịch sử cân', 'en': 'Weight history'},
  'noWeight': {
    'vi': 'Chưa có dữ liệu cân nặng. Nhấn nút + để ghi lần cân đầu tiên.',
    'en': 'No weight logs yet. Tap + to record your first weigh-in.'
  },
  'toGo': {'vi': 'Còn cách đích', 'en': 'To goal'},
  'reached': {'vi': 'Đạt mục tiêu!', 'en': 'Goal reached!'},
  'change': {'vi': 'Thay đổi', 'en': 'Change'},
  'bmi': {'vi': 'BMI', 'en': 'BMI'},
  'bmiUnder': {'vi': 'Thiếu cân', 'en': 'Underweight'},
  'bmiNormal': {'vi': 'Chuẩn', 'en': 'Normal'},
  'bmiOver': {'vi': 'Thừa cân', 'en': 'Overweight'},
  'bmiObese': {'vi': 'Béo phì', 'en': 'Obese'},
  'range1M': {'vi': '1T', 'en': '1M'},
  'range3M': {'vi': '3T', 'en': '3M'},
  'range6M': {'vi': '6T', 'en': '6M'},
  'range1Y': {'vi': '1N', 'en': '1Y'},
  'rangeAll': {'vi': 'Tất cả', 'en': 'All'},
  // Stats
  'week': {'vi': '7 ngày qua', 'en': 'Last 7 days'},
  'month': {'vi': '30 ngày qua', 'en': 'Last 30 days'},
  'caloriesChart': {'vi': 'Biểu đồ calo mỗi ngày', 'en': 'Daily calories'},
  'avgPerDay': {'vi': 'TB / ngày', 'en': 'Avg / day'},
  'daysLogged': {'vi': 'Ngày đã ghi', 'en': 'Days logged'},
  'daysOnTarget': {'vi': 'Đạt mục tiêu', 'en': 'On target'},
  'macroAvg': {'vi': 'Cơ cấu dinh dưỡng trung bình', 'en': 'Average macro split'},
  'noData': {'vi': 'Chưa có dữ liệu trong khoảng này', 'en': 'No data in this range'},
  'weightTrend': {'vi': 'Xu hướng cân nặng', 'en': 'Weight trend'},
  // Profile / onboarding
  'welcome': {'vi': 'Chào mừng đến CaloSnap', 'en': 'Welcome to CaloSnap'},
  'welcomeSub': {
    'vi': 'Thiết lập hồ sơ để tính chuẩn BMR, TDEE và lộ trình calo hằng ngày.',
    'en': 'Set up your profile to calculate BMR, TDEE and your daily calorie target.'
  },
  'profile': {'vi': 'Hồ sơ & Mục tiêu', 'en': 'Profile & Goals'},
  'name': {'vi': 'Tên hiển thị', 'en': 'Display name'},
  'gender': {'vi': 'Giới tính', 'en': 'Gender'},
  'male': {'vi': 'Nam', 'en': 'Male'},
  'female': {'vi': 'Nữ', 'en': 'Female'},
  'birthYear': {'vi': 'Năm sinh', 'en': 'Birth year'},
  'height': {'vi': 'Chiều cao (cm)', 'en': 'Height (cm)'},
  'activity': {'vi': 'Mức độ vận động', 'en': 'Activity level'},
  'sedentary': {
    'vi': 'Ít vận động (văn phòng)',
    'en': 'Sedentary (desk job)'
  },
  'light': {'vi': 'Nhẹ (1–3 buổi/tuần)', 'en': 'Light (1–3 days/week)'},
  'moderate': {
    'vi': 'Vừa (3–5 buổi/tuần)',
    'en': 'Moderate (3–5 days/week)'
  },
  'active': {'vi': 'Năng động (6–7 buổi/tuần)', 'en': 'Active (6–7 days/week)'},
  'veryActive': {
    'vi': 'Cường độ cao (lao động nặng)',
    'en': 'Very active (intense training)'
  },
  'goalType': {'vi': 'Mục tiêu cân nặng', 'en': 'Weight goal'},
  'lose': {'vi': 'Giảm cân', 'en': 'Lose'},
  'maintain': {'vi': 'Giữ cân', 'en': 'Maintain'},
  'gain': {'vi': 'Tăng cân', 'en': 'Gain'},
  'weeklyRate': {'vi': 'Tốc độ mong muốn (kg/tuần)', 'en': 'Target pace (kg/week)'},
  'customCalories': {
    'vi': 'Tự đặt calo/ngày (để trống = tự tính theo TDEE)',
    'en': 'Custom kcal/day (leave blank = auto TDEE)'
  },
  'macroSplit': {'vi': 'Tỉ lệ Macro (%)', 'en': 'Macro ratio (%)'},
  'macroSumError': {
    'vi': 'Tổng 3 tỉ lệ Đạm + Tinh bột + Béo phải bằng 100%',
    'en': 'Protein + Carbs + Fat must equal 100%'
  },
  'calcResult': {'vi': 'Chỉ số cơ thể & Mục tiêu', 'en': 'Your body metrics'},
  'bmr': {'vi': 'BMR (trao đổi chất nền)', 'en': 'BMR'},
  'tdee': {'vi': 'TDEE (tiêu hao mỗi ngày)', 'en': 'TDEE'},
  'dailyGoal': {'vi': 'Mục tiêu calo / ngày', 'en': 'Daily calorie target'},
  'start': {'vi': 'Bắt đầu hành trình', 'en': 'Start tracking'},
  'invalid': {'vi': 'Giá trị chưa hợp lệ', 'en': 'Invalid value'},
  // Settings
  'general': {'vi': 'Giao diện & Ngôn ngữ', 'en': 'Appearance & Language'},
  'language': {'vi': 'Ngôn ngữ', 'en': 'Language'},
  'theme': {'vi': 'Chế độ màu', 'en': 'Theme'},
  'themeSystem': {'vi': 'Hệ thống', 'en': 'System'},
  'themeLight': {'vi': 'Sáng', 'en': 'Light'},
  'themeDark': {'vi': 'Tối', 'en': 'Dark'},
  'aiSettings': {'vi': 'Gemini AI', 'en': 'Gemini AI'},
  'apiKey': {'vi': 'Gemini API Key', 'en': 'Gemini API Key'},
  'apiKeyHelp': {
    'vi': 'Lấy key tại Google AI Studio (aistudio.google.com/apikey)',
    'en': 'Get a key from Google AI Studio (aistudio.google.com/apikey)'
  },
  'getApiKeyBtn': {'vi': 'Mở AI Studio lấy Key', 'en': 'Get Key in AI Studio'},
  'model': {'vi': 'Model Gemini', 'en': 'Gemini model'},
  'testKey': {'vi': 'Kiểm tra kết nối AI', 'en': 'Test AI connection'},
  'keyOk': {'vi': 'Kết nối Gemini AI thành công!', 'en': 'Gemini AI connected!'},
  'notSet': {'vi': 'Chưa thiết lập', 'en': 'Not configured'},
  'data': {'vi': 'Sao lưu trên máy', 'en': 'Local backup'},
  'exportData': {'vi': 'Xuất file sao lưu (.json)', 'en': 'Export backup (.json)'},
  'importData': {'vi': 'Nhập dữ liệu từ file', 'en': 'Import backup file'},
  'shareBackup': {'vi': 'Chia sẻ file sao lưu', 'en': 'Share backup file'},
  'exported': {'vi': 'Đã lưu file sao lưu!', 'en': 'Backup exported!'},
  'imported': {
    'vi': 'Hoàn tất: {n} bản ghi đã cập nhật',
    'en': 'Done: {n} records updated'
  },
  'importMode': {'vi': 'Chọn chế độ nhập', 'en': 'Choose import mode'},
  'importMerge': {
    'vi': 'Gộp thông minh (giữ bản ghi mới nhất)',
    'en': 'Smart merge (keep newest)'
  },
  'importReplace': {
    'vi': 'Ghi đè toàn bộ dữ liệu hiện tại',
    'en': 'Replace all current data'
  },
  'invalidFile': {'vi': 'File sao lưu không đúng định dạng CaloSnap', 'en': 'Not a valid CaloSnap backup'},
  // Google Drive
  'googleDrive': {'vi': 'Đồng bộ Google Drive', 'en': 'Google Drive Sync'},
  'driveConnect': {'vi': 'Kết nối Google Drive', 'en': 'Connect Google Drive'},
  'driveDisconnect': {'vi': 'Ngắt kết nối', 'en': 'Disconnect'},
  'driveUpload': {'vi': 'Tải lên Drive', 'en': 'Back up now'},
  'driveDownload': {'vi': 'Khôi phục từ Drive', 'en': 'Restore'},
  'driveSync': {'vi': 'Đồng bộ 2 chiều', 'en': 'Two-way sync'},
  'driveSyncSub': {
    'vi': 'Gộp dữ liệu trên Drive với máy rồi cập nhật bản mới nhất',
    'en': 'Merge Drive backup with local logs and upload merged result'
  },
  'driveConnected': {'vi': 'Đã kết nối', 'en': 'Connected'},
  'driveNotConnected': {'vi': 'Chưa kết nối tài khoản', 'en': 'Not connected'},
  'lastSync': {'vi': 'Đồng bộ cuối', 'en': 'Last sync'},
  'driveUploaded': {'vi': 'Đã sao lưu lên Google Drive!', 'en': 'Backed up to Google Drive!'},
  'driveNoBackup': {
    'vi': 'Chưa có file sao lưu nào trên Drive của bạn',
    'en': 'No backup file found on your Drive yet'
  },
  'driveSynced': {
    'vi': 'Đồng bộ xong ({n} bản ghi cập nhật)',
    'en': 'Synced ({n} records updated)'
  },
  'driveError': {'vi': 'Lỗi Google Drive', 'en': 'Google Drive error'},
  'driveCanceled': {'vi': 'Đã hủy đăng nhập Google', 'en': 'Sign-in canceled'},
  'driveSetupBtn': {
    'vi': 'Hướng dẫn bật OAuth & lấy SHA-1',
    'en': 'OAuth setup & SHA-1 guide'
  },
  'driveDesc': {
    'vi': 'Sao lưu an toàn vào thư mục CaloSnap trên Google Drive cá nhân.',
    'en': 'Safely sync your logs to a CaloSnap folder in your Google Drive.'
  },
  'driveSetupTitle': {
    'vi': 'Cài đặt Google Drive OAuth (1 lần)',
    'en': 'One-time Google Drive OAuth Setup'
  },
  'driveUnregisteredMsg': {
    'vi':
        'Mã lỗi UNREGISTERED_ON_API_CONSOLE: Google Cloud chưa nhận diện Package & SHA-1 của bản APK này. Bạn chỉ cần đăng ký 1 lần theo 3 bước dưới đây (có thể tạo ngay trên Default Gemini Project có sẵn của bạn):',
    'en':
        'UNREGISTERED_ON_API_CONSOLE: This APK\'s Package & SHA-1 are not registered in Google Cloud yet. Follow these 3 quick steps once:'
  },
  'driveApiDisabledMsg': {
    'vi':
        'Google Drive API chưa được bật trên Google Cloud Project của bạn. Hãy bấm nút bên dưới để bật rồi thử lại.',
    'en':
        'Google Drive API is not enabled on your Google Cloud project yet. Enable it below and retry.'
  },
  'driveAccessDeniedMsg': {
    'vi':
        'Tài khoản bị từ chối quyền (403). Nếu OAuth Consent Screen đang ở chế độ Testing, hãy thêm Gmail của bạn vào mục Test Users.',
    'en':
        'Access denied (403). If your OAuth consent screen is in Testing mode, add your Gmail under Test Users.'
  },
  'driveStep1': {
    'vi': '1. Bật Google Drive API trên Google Cloud Project của bạn',
    'en': '1. Enable Google Drive API in your Google Cloud project'
  },
  'driveStep1Btn': {'vi': 'Mở trang bật Drive API', 'en': 'Open Drive API page'},
  'driveStep2': {
    'vi':
        '2. Tạo OAuth Client ID loại ANDROID (bắt buộc chọn Android, không chọn Web) với đúng 2 thông số của máy này:',
    'en':
        '2. Create an ANDROID OAuth Client ID (choose Android, not Web) with these exact values:'
  },
  'driveStep2Btn': {
    'vi': 'Mở trang tạo OAuth Client',
    'en': 'Open Create OAuth Client'
  },
  'driveStep3': {
    'vi':
        '3. Nếu màn hình OAuth ở chế độ Testing, thêm Gmail của bạn vào Test Users (chờ ~1–2 phút sau khi lưu rồi bấm Kết nối lại):',
    'en':
        '3. If OAuth screen is in Testing mode, add your Gmail to Test Users (wait ~1–2 min after saving, then tap Connect):'
  },
  'driveStep3Btn': {'vi': 'Mở trang Test Users', 'en': 'Open Test Users'},
  'packageNameLabel': {'vi': 'Package name', 'en': 'Package name'},
  'sha1Label': {'vi': 'SHA-1 của bản APK đang cài', 'en': 'Installed APK SHA-1'},
  'dangerZone': {'vi': 'Hệ thống', 'en': 'System'},
  'clearData': {'vi': 'Xóa toàn bộ dữ liệu', 'en': 'Delete all local data'},
  'clearConfirm': {
    'vi': 'Xóa toàn bộ nhật ký ăn uống và cân nặng trên máy này? Không thể hoàn tác.',
    'en': 'Delete all food and weight logs on this device? This cannot be undone.'
  },
  'about': {'vi': 'Thông tin ứng dụng', 'en': 'About CaloSnap'},
  // v1.2 Widget & Quick Snap / Quick Confirm
  'quickSnap': {'vi': 'Chụp nhanh', 'en': 'Quick snap'},
  'quickSnapSub': {'vi': 'Mở camera & xác nhận 1 chạm', 'en': 'Instant camera & 1-tap save'},
  'quickConfirmTitle': {'vi': 'Xác nhận nhanh', 'en': 'Quick confirm'},
  'quickConfirmBtn': {'vi': 'Xác nhận lưu • {kcal} kcal', 'en': 'Confirm & save • {kcal} kcal'},
  'saveAndSnapNext': {'vi': 'Lưu & chụp tiếp', 'en': 'Save & snap next'},
  'editDetails': {'vi': 'Chỉnh chi tiết từng món', 'en': 'Edit item details'},
  'hideDetails': {'vi': 'Thu gọn chi tiết', 'en': 'Hide details'},
  'autoSaveCountdown': {
    'vi': 'Tự động lưu sau {s}s — chạm để dừng',
    'en': 'Auto-saving in {s}s — tap to pause'
  },
  'quickAutoSaveTitle': {
    'vi': 'Tự động xác nhận sau 5 giây khi Chụp nhanh',
    'en': '5s auto-confirm on Quick Snap'
  },
  'quickAutoSaveSub': {
    'vi': 'Tự lưu kết quả AI sau 5 giây nếu bạn không chạm chỉnh sửa',
    'en': 'Automatically saves AI result after 5s unless you tap to edit'
  },
  'widgetSection': {'vi': 'Tiện ích màn hình chính (Widget)', 'en': 'Home Screen Widget'},
  'pinWidget': {'vi': 'Ghim Widget ra màn hình chính', 'en': 'Pin Widget to Home Screen'},
  'pinWidgetSub': {
    'vi': 'Xem calo còn lại và bấm Chụp nhanh / Mô tả AI ngay ngoài màn hình chính',
    'en': 'Track remaining calories and launch Quick Snap from your Home Screen'
  },
  'pinWidgetUnsupported': {
    'vi': 'Trình khởi chạy này chưa hỗ trợ ghim tự động. Hãy nhấn giữ màn hình chính → Widget → chọn CaloSnap.',
    'en': 'Launcher does not support auto-pin. Long-press your Home Screen → Widgets → CaloSnap.'
  },
  'pinWidgetRequested': {
    'vi': 'Đã gửi yêu cầu ghim Widget ra màn hình chính!',
    'en': 'Widget pin request sent to launcher!'
  },
  // v1.3 Micronutrients & Diet Suggestions
  'navNutrition': {'vi': 'Dinh dưỡng', 'en': 'Nutrition'},
  'nutritionTitle': {'vi': 'Dinh dưỡng & Gợi ý ăn', 'en': 'Nutrients & Diet'},
  'todayIntake': {'vi': 'Hôm nay', 'en': 'Today'},
  'avg7Days': {'vi': 'TB 7 ngày', 'en': '7-day avg'},
  'nutritionScore': {'vi': 'Điểm cân bằng dinh dưỡng', 'en': 'Nutrient balance score'},
  'nutritionScoreSub': {
    'vi': 'Đánh giá độ phủ Đạm, Chất xơ, Vitamin, Khoáng chất & ngưỡng an toàn',
    'en': 'Tracks macro, fiber, vitamin & mineral coverage vs upper limits'
  },
  'targetsMet': {
    'vi': '{n}/{total} vi chất đạt chuẩn',
    'en': '{n}/{total} targets met'
  },
  'limitsAlert': {
    'vi': '{n} chỉ số vượt/sát ngưỡng',
    'en': '{n} limits to watch'
  },
  'dietSuggestions': {
    'vi': 'Gợi ý chế độ ăn theo mức tiêu thụ',
    'en': 'Diet suggestions for current intake'
  },
  'whatToEatTitle': {
    'vi': 'Ăn gì để bù dưỡng chất đang thiếu?',
    'en': 'What to eat to fill nutrient gaps?'
  },
  'lackingTag': {'vi': 'Thiếu {val} {unit}', 'en': 'Need +{val} {unit}'},
  'excessWarnings': {
    'vi': 'Cảnh báo vượt / sát ngưỡng giới hạn',
    'en': 'Upper-limit warnings'
  },
  'quickLogBtn': {'vi': '+ Ghi món', 'en': '+ Quick log'},
  'loggedFoodMsg': {
    'vi': 'Đã ghi "{name}" vào {meal}!',
    'en': 'Logged "{name}" to {meal}!'
  },
  'allBalancedTitle': {
    'vi': 'Chế độ ăn đang rất cân đối!',
    'en': 'Great nutrient balance!'
  },
  'allBalancedSub': {
    'vi': 'Bạn đã đáp ứng tốt các nhóm Đạm, Chất xơ, Vitamin & Khoáng chất quan trọng trong ngưỡng an toàn.',
    'en': 'You have covered key macros, fiber, vitamins & minerals within healthy limits.'
  },
  'noIntakeYetAdvice': {
    'vi': 'Chưa có món ăn nào — hãy chụp ảnh hoặc mô tả bữa ăn để đo 15 vi chất quan trọng và nhận gợi ý món ăn bù chất.',
    'en': 'No meals logged yet — snap or describe a meal to track 15 micronutrients and get tailored food suggestions.'
  },
  'aiSuggestBtn': {
    'vi': 'AI gợi ý thực đơn bù dưỡng chất',
    'en': 'AI meal plan for missing nutrients'
  },
  'aiSuggestSub': {
    'vi': 'Gemini thiết kế 3 món Việt khớp calo còn lại & bù đúng chất đang thiếu',
    'en': 'Gemini designs 3 dishes matching remaining kcal & lacking nutrients'
  },
  'aiSuggestLoading': {
    'vi': 'Gemini đang lên thực đơn bù dưỡng chất...',
    'en': 'Gemini is crafting nutrient-targeted dishes...'
  },
  'aiTipsTitle': {
    'vi': 'Mẹo phối hợp tăng hấp thu',
    'en': 'Absorption & meal tips'
  },
  'groupExtendedMacros': {
    'vi': 'Chất đa lượng mở rộng & Giới hạn',
    'en': 'Extended Macros & Upper Limits'
  },
  'groupMinerals': {
    'vi': 'Khoáng chất & Điện giải',
    'en': 'Minerals & Electrolytes'
  },
  'groupVitamins': {'vi': 'Vitamin thiết yếu', 'en': 'Essential Vitamins'},
  'statusLow': {'vi': 'Thiếu', 'en': 'Low'},
  'statusNear': {'vi': 'Gần đạt', 'en': 'Near'},
  'statusMet': {'vi': 'Đạt', 'en': 'Met'},
  'statusSafe': {'vi': 'An toàn', 'en': 'Safe'},
  'statusWatch': {'vi': 'Sát ngưỡng', 'en': 'Watch'},
  'statusExcess': {'vi': 'Vượt ngưỡng', 'en': 'Excess'},
  'limitPrefix': {'vi': 'Giới hạn ≤', 'en': 'Limit ≤'},
  'targetPrefix': {'vi': 'Mục tiêu ≥', 'en': 'Target ≥'},
  'microsEditorTitle': {
    'vi': 'Vi chất dinh dưỡng ({n} chỉ số có dữ liệu)',
    'en': 'Micronutrients ({n} populated)'
  },
  'topFoodsFor': {
    'vi': 'Thực phẩm gợi ý giàu {name}',
    'en': 'Suggested foods rich in {name}'
  },
  'todayMicroCardTitle': {
    'vi': 'Vi chất & Gợi ý ăn uống',
    'en': 'Micronutrients & Diet Guide'
  },
  'viewDetails': {'vi': 'Chi tiết', 'en': 'Details'},
  'needMoreHint': {'vi': 'Đang thiếu: {list}', 'en': 'Low on: {list}'},
  'tryEatingHint': {'vi': 'Nên ăn thêm: {foods}', 'en': 'Try eating: {foods}'},
  'watchLimitHint': {'vi': 'Chú ý ngưỡng: {list}', 'en': 'Watch limit: {list}'},
};

extension L10nX on BuildContext {
  /// Translate a key using the current language (rebuilds on language change).
  String t(String key, [Map<String, Object>? args]) {
    final lang = select<AppState, String>((s) => s.languageCode);
    return tr(lang, key, args);
  }

  /// Translate without subscribing (for callbacks).
  String tRead(String key, [Map<String, Object>? args]) =>
      tr(read<AppState>().languageCode, key, args);
}

String tr(String lang, String key, [Map<String, Object>? args]) {
  var s = _strings[key]?[lang] ?? _strings[key]?['en'] ?? key;
  args?.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
  return s;
}

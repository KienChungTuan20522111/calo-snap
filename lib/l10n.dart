import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'state.dart';

/// Lightweight bilingual strings (Vietnamese / English).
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
  'eaten': {'vi': 'Đã ăn', 'en': 'Eaten'},
  'remaining': {'vi': 'Còn lại', 'en': 'Remaining'},
  'over': {'vi': 'Vượt', 'en': 'Over'},
  'goal': {'vi': 'Mục tiêu', 'en': 'Goal'},
  'protein': {'vi': 'Đạm', 'en': 'Protein'},
  'carbs': {'vi': 'Tinh bột', 'en': 'Carbs'},
  'fat': {'vi': 'Chất béo', 'en': 'Fat'},
  'kcal': {'vi': 'kcal', 'en': 'kcal'},
  'noFood': {'vi': 'Chưa có món nào', 'en': 'No food yet'},
  'takePhoto': {'vi': 'Chụp ảnh', 'en': 'Take photo'},
  'fromGallery': {'vi': 'Chọn từ thư viện', 'en': 'From gallery'},
  'manualEntry': {'vi': 'Nhập thủ công', 'en': 'Manual entry'},
  'recentFoods': {'vi': 'Món gần đây', 'en': 'Recent foods'},
  'addFood': {'vi': 'Thêm món ăn', 'en': 'Add food'},
  'today': {'vi': 'Hôm nay', 'en': 'Today'},
  'yesterday': {'vi': 'Hôm qua', 'en': 'Yesterday'},
  'delete': {'vi': 'Xóa', 'en': 'Delete'},
  'deleted': {'vi': 'Đã xóa', 'en': 'Deleted'},
  'undo': {'vi': 'Hoàn tác', 'en': 'Undo'},
  'edit': {'vi': 'Sửa', 'en': 'Edit'},
  'cancel': {'vi': 'Hủy', 'en': 'Cancel'},
  'save': {'vi': 'Lưu', 'en': 'Save'},
  'ok': {'vi': 'OK', 'en': 'OK'},
  'close': {'vi': 'Đóng', 'en': 'Close'},
  // Analyze
  'analyzing': {
    'vi': 'AI đang phân tích món ăn...',
    'en': 'AI is analyzing your food...'
  },
  'analyzeFailed': {'vi': 'Phân tích thất bại', 'en': 'Analysis failed'},
  'retry': {'vi': 'Thử lại', 'en': 'Retry'},
  'reanalyze': {'vi': 'Phân tích lại', 'en': 'Re-analyze'},
  'hintForAi': {
    'vi': 'Gợi ý cho AI (vd: "phở bò tái, tô lớn")',
    'en': 'Hint for AI (e.g. "large beef pho")'
  },
  'detectedItems': {'vi': 'Món nhận diện được', 'en': 'Detected items'},
  'addItem': {'vi': 'Thêm món', 'en': 'Add item'},
  'foodName': {'vi': 'Tên món', 'en': 'Food name'},
  'grams': {'vi': 'Khối lượng (g)', 'en': 'Weight (g)'},
  'calories': {'vi': 'Calo (kcal)', 'en': 'Calories (kcal)'},
  'proteinG': {'vi': 'Đạm (g)', 'en': 'Protein (g)'},
  'carbsG': {'vi': 'Tinh bột (g)', 'en': 'Carbs (g)'},
  'fatG': {'vi': 'Chất béo (g)', 'en': 'Fat (g)'},
  'portion': {'vi': 'Khẩu phần', 'en': 'Portion'},
  'meal': {'vi': 'Bữa', 'en': 'Meal'},
  'total': {'vi': 'Tổng', 'en': 'Total'},
  'confidence': {'vi': 'Độ tin cậy', 'en': 'Confidence'},
  'aiNote': {
    'vi': 'Kết quả AI chỉ là ước tính, hãy chỉnh lại nếu cần.',
    'en': 'AI results are estimates – adjust if needed.'
  },
  'noApiKey': {
    'vi': 'Chưa có Gemini API key. Vào Cài đặt để nhập key.',
    'en': 'No Gemini API key. Add one in Settings.'
  },
  'goSettings': {'vi': 'Mở Cài đặt', 'en': 'Open Settings'},
  'noFoodDetected': {
    'vi': 'Không nhận diện được món ăn nào trong ảnh.',
    'en': 'No food detected in this photo.'
  },
  'saved': {'vi': 'Đã lưu', 'en': 'Saved'},
  'editFood': {'vi': 'Sửa món ăn', 'en': 'Edit food'},
  'required': {'vi': 'Bắt buộc', 'en': 'Required'},
  'autoScale': {
    'vi': 'Tự tính lại theo khối lượng',
    'en': 'Auto-scale with weight'
  },
  // Weight
  'currentWeight': {'vi': 'Hiện tại', 'en': 'Current'},
  'startWeight': {'vi': 'Ban đầu', 'en': 'Start'},
  'targetWeight': {'vi': 'Mục tiêu', 'en': 'Target'},
  'logWeight': {'vi': 'Ghi cân nặng', 'en': 'Log weight'},
  'weightKg': {'vi': 'Cân nặng (kg)', 'en': 'Weight (kg)'},
  'date': {'vi': 'Ngày', 'en': 'Date'},
  'history': {'vi': 'Lịch sử', 'en': 'History'},
  'noWeight': {
    'vi': 'Chưa có dữ liệu cân nặng. Nhấn + để thêm.',
    'en': 'No weight data yet. Tap + to add.'
  },
  'toGo': {'vi': 'Còn cách mục tiêu', 'en': 'To go'},
  'reached': {'vi': 'Đã đạt mục tiêu!', 'en': 'Goal reached!'},
  'change': {'vi': 'Thay đổi', 'en': 'Change'},
  'bmi': {'vi': 'BMI', 'en': 'BMI'},
  'bmiUnder': {'vi': 'Thiếu cân', 'en': 'Underweight'},
  'bmiNormal': {'vi': 'Bình thường', 'en': 'Normal'},
  'bmiOver': {'vi': 'Thừa cân', 'en': 'Overweight'},
  'bmiObese': {'vi': 'Béo phì', 'en': 'Obese'},
  'range1M': {'vi': '1T', 'en': '1M'},
  'range3M': {'vi': '3T', 'en': '3M'},
  'range6M': {'vi': '6T', 'en': '6M'},
  'range1Y': {'vi': '1N', 'en': '1Y'},
  'rangeAll': {'vi': 'Tất cả', 'en': 'All'},
  // Stats
  'week': {'vi': '7 ngày', 'en': '7 days'},
  'month': {'vi': '30 ngày', 'en': '30 days'},
  'caloriesChart': {'vi': 'Calo mỗi ngày', 'en': 'Daily calories'},
  'avgPerDay': {'vi': 'Trung bình/ngày', 'en': 'Average/day'},
  'daysLogged': {'vi': 'Ngày đã ghi', 'en': 'Days logged'},
  'daysOnTarget': {'vi': 'Ngày đạt mục tiêu', 'en': 'Days on target'},
  'macroAvg': {'vi': 'Tỉ lệ dinh dưỡng TB', 'en': 'Average macros'},
  'noData': {'vi': 'Chưa có dữ liệu', 'en': 'No data yet'},
  'weightTrend': {'vi': 'Xu hướng cân nặng', 'en': 'Weight trend'},
  // Profile / onboarding
  'welcome': {'vi': 'Chào mừng đến CaloSnap', 'en': 'Welcome to CaloSnap'},
  'welcomeSub': {
    'vi': 'Nhập vài thông tin để tính mục tiêu calo hằng ngày của bạn.',
    'en': 'Tell us a bit about you to calculate your daily calorie goal.'
  },
  'profile': {'vi': 'Hồ sơ & Mục tiêu', 'en': 'Profile & Goals'},
  'name': {'vi': 'Tên', 'en': 'Name'},
  'gender': {'vi': 'Giới tính', 'en': 'Gender'},
  'male': {'vi': 'Nam', 'en': 'Male'},
  'female': {'vi': 'Nữ', 'en': 'Female'},
  'birthYear': {'vi': 'Năm sinh', 'en': 'Birth year'},
  'height': {'vi': 'Chiều cao (cm)', 'en': 'Height (cm)'},
  'activity': {'vi': 'Mức độ vận động', 'en': 'Activity level'},
  'sedentary': {
    'vi': 'Ít vận động (ngồi nhiều)',
    'en': 'Sedentary (little exercise)'
  },
  'light': {'vi': 'Nhẹ (1–3 buổi/tuần)', 'en': 'Light (1–3 days/week)'},
  'moderate': {
    'vi': 'Vừa (3–5 buổi/tuần)',
    'en': 'Moderate (3–5 days/week)'
  },
  'active': {'vi': 'Nhiều (6–7 buổi/tuần)', 'en': 'Active (6–7 days/week)'},
  'veryActive': {
    'vi': 'Rất nhiều (lao động nặng)',
    'en': 'Very active (physical job)'
  },
  'goalType': {'vi': 'Mục tiêu', 'en': 'Goal'},
  'lose': {'vi': 'Giảm cân', 'en': 'Lose weight'},
  'maintain': {'vi': 'Giữ cân', 'en': 'Maintain'},
  'gain': {'vi': 'Tăng cân', 'en': 'Gain weight'},
  'weeklyRate': {'vi': 'Tốc độ (kg/tuần)', 'en': 'Rate (kg/week)'},
  'customCalories': {
    'vi': 'Tự đặt calo/ngày (bỏ trống = tự tính)',
    'en': 'Custom kcal/day (empty = auto)'
  },
  'macroSplit': {'vi': 'Tỉ lệ macro (%)', 'en': 'Macro split (%)'},
  'macroSumError': {
    'vi': 'Tổng tỉ lệ phải bằng 100%',
    'en': 'Macros must add up to 100%'
  },
  'calcResult': {'vi': 'Kết quả tính toán', 'en': 'Calculated'},
  'bmr': {'vi': 'BMR (trao đổi chất cơ bản)', 'en': 'BMR'},
  'tdee': {'vi': 'TDEE (tiêu hao mỗi ngày)', 'en': 'TDEE'},
  'dailyGoal': {'vi': 'Mục tiêu calo/ngày', 'en': 'Daily calorie goal'},
  'start': {'vi': 'Bắt đầu', 'en': 'Get started'},
  'invalid': {'vi': 'Không hợp lệ', 'en': 'Invalid'},
  // Settings
  'general': {'vi': 'Chung', 'en': 'General'},
  'language': {'vi': 'Ngôn ngữ', 'en': 'Language'},
  'theme': {'vi': 'Giao diện', 'en': 'Theme'},
  'themeSystem': {'vi': 'Theo hệ thống', 'en': 'System'},
  'themeLight': {'vi': 'Sáng', 'en': 'Light'},
  'themeDark': {'vi': 'Tối', 'en': 'Dark'},
  'aiSettings': {'vi': 'AI nhận diện món ăn', 'en': 'AI food recognition'},
  'apiKey': {'vi': 'Gemini API key', 'en': 'Gemini API key'},
  'apiKeyHelp': {
    'vi': 'Lấy key miễn phí tại aistudio.google.com/apikey',
    'en': 'Get a free key at aistudio.google.com/apikey'
  },
  'model': {'vi': 'Model', 'en': 'Model'},
  'testKey': {'vi': 'Kiểm tra kết nối', 'en': 'Test connection'},
  'keyOk': {'vi': 'Kết nối thành công!', 'en': 'Connection OK!'},
  'notSet': {'vi': 'Chưa đặt', 'en': 'Not set'},
  'data': {'vi': 'Dữ liệu & Sao lưu', 'en': 'Data & Backup'},
  'exportData': {'vi': 'Xuất dữ liệu (file JSON)', 'en': 'Export data (JSON)'},
  'importData': {'vi': 'Nhập dữ liệu từ file', 'en': 'Import data from file'},
  'shareBackup': {'vi': 'Chia sẻ file sao lưu', 'en': 'Share backup file'},
  'exported': {'vi': 'Đã xuất dữ liệu', 'en': 'Data exported'},
  'imported': {
    'vi': 'Đã nhập: {n} bản ghi được cập nhật',
    'en': 'Imported: {n} records updated'
  },
  'importMode': {'vi': 'Cách nhập dữ liệu', 'en': 'Import mode'},
  'importMerge': {
    'vi': 'Gộp (giữ bản mới nhất)',
    'en': 'Merge (keep newest)'
  },
  'importReplace': {
    'vi': 'Thay thế toàn bộ dữ liệu hiện tại',
    'en': 'Replace all current data'
  },
  'invalidFile': {'vi': 'File không hợp lệ', 'en': 'Invalid file'},
  'googleDrive': {'vi': 'Google Drive', 'en': 'Google Drive'},
  'driveConnect': {'vi': 'Kết nối Google Drive', 'en': 'Connect Google Drive'},
  'driveDisconnect': {'vi': 'Ngắt kết nối', 'en': 'Disconnect'},
  'driveUpload': {'vi': 'Sao lưu lên Drive', 'en': 'Back up to Drive'},
  'driveDownload': {'vi': 'Khôi phục từ Drive', 'en': 'Restore from Drive'},
  'driveSync': {
    'vi': 'Đồng bộ 2 chiều',
    'en': 'Two-way sync'
  },
  'driveSyncSub': {
    'vi': 'Gộp dữ liệu Drive với máy rồi tải bản gộp lên',
    'en': 'Merge Drive data with this device, then upload'
  },
  'driveConnected': {'vi': 'Đã kết nối', 'en': 'Connected'},
  'driveNotConnected': {
    'vi': 'Chưa kết nối',
    'en': 'Not connected'
  },
  'lastSync': {'vi': 'Lần đồng bộ cuối', 'en': 'Last sync'},
  'driveUploaded': {'vi': 'Đã sao lưu lên Drive', 'en': 'Backed up to Drive'},
  'driveNoBackup': {
    'vi': 'Chưa có bản sao lưu nào trên Drive',
    'en': 'No backup found on Drive'
  },
  'driveSynced': {
    'vi': 'Đồng bộ xong: {n} bản ghi cập nhật',
    'en': 'Sync done: {n} records updated'
  },
  'driveError': {'vi': 'Lỗi Google Drive', 'en': 'Google Drive error'},
  'driveSetupHint': {
    'vi':
        'Cần đăng ký OAuth Client (Android) trên Google Cloud với package & SHA-1 của app. Xem README.',
    'en':
        'Requires an Android OAuth client registered in Google Cloud with this app\'s package & SHA-1. See README.'
  },
  'dangerZone': {'vi': 'Khác', 'en': 'Other'},
  'clearData': {'vi': 'Xóa toàn bộ dữ liệu', 'en': 'Delete all data'},
  'clearConfirm': {
    'vi': 'Xóa toàn bộ nhật ký ăn uống và cân nặng? Không thể hoàn tác.',
    'en': 'Delete all food and weight logs? This cannot be undone.'
  },
  'about': {'vi': 'Giới thiệu', 'en': 'About'},
  'confirm': {'vi': 'Xác nhận', 'en': 'Confirm'},
  'working': {'vi': 'Đang xử lý...', 'en': 'Working...'},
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

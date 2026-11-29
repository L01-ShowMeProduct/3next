# 3Next Mobile

## Chạy luồng Android đầu tiên

Khởi động API trong một terminal ở gốc repo:

```powershell
npm ci --prefix backend
npm run start:dev --prefix backend
```

Trong terminal khác, chạy Flutter trên Android Emulator:

```powershell
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

Với thiết bị Android kết nối ADB, có thể chạy `adb reverse tcp:3000 tcp:3000` và đặt `API_BASE_URL=http://127.0.0.1:3000`. Bản debug hỗ trợ HTTP để thử với máy phát triển. Bản release cần URL API qua HTTPS.

Dùng câu “Mai 9 giờ họp nhóm, hôm nay gửi slide”. Sau khi tách việc, thử sửa tên, hạn và độ ưu tiên trong bản nháp. Lưu, mở Top 3 và đánh dấu một việc hoàn thành để kiểm tra thứ tự cập nhật từ server.

Luồng này dùng bộ tách theo quy tắc trên server. Backend hiện lưu trong RAM, nên dữ liệu thử tồn tại trong cùng phiên chạy của server. Kiểm tra app với `flutter analyze` và `flutter test`.

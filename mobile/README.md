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

Luồng này dùng bộ tách theo quy tắc trên server. RC4 yêu cầu backend v2. Mỗi bản cài Android tự tạo một khóa ngẫu nhiên lưu ngoài vùng sao lưu, dùng chung với widget trên máy. Khi gỡ app hoặc xóa dữ liệu, người dùng không thể truy cập lại việc của bản cài trước. Việc chung từ RC2 không được chuyển sang danh sách riêng. Cấu hình DATA_DIR hoặc dùng Azure App Service để lưu việc qua các lần khởi động lại. Kiểm tra app với `flutter analyze` và `flutter test`.

## Build APK để gọi Azure

Từ thư mục `mobile/`, thay `<azure-host>` bằng **Default domain** của Web App. Chạy lệnh sau để xuất APK RC4 cho ARM64 và x86_64. Ký lại bằng khóa phát hành của nhóm trước khi phân phối, cấu hình Gradle mặc định dùng khóa debug.

```powershell
flutter pub get
flutter build apk --release --target-platform android-arm64,android-x64 --build-name=1.0.3 --build-number=2007 --dart-define=API_BASE_URL=https://<azure-host>
```

APK nằm tại `build/app/outputs/flutter-apk/app-release.apk`. Trên Windows, nếu Gradle báo đường dẫn có ký tự ngoài ASCII, hãy build từ một thư mục có đường dẫn không dấu.

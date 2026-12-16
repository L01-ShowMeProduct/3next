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

## Build APK để gọi Azure

Từ thư mục `mobile/`, thay `<azure-host>` bằng **Default domain** của Web App. Chạy lệnh sau để xuất APK ARM64 bản 1.0.1.

```powershell
flutter pub get
flutter build apk --release --target-platform android-arm64 --split-per-abi --build-name=1.0.1 --build-number=2 --dart-define=API_BASE_URL=https://<azure-host>
```

APK nằm tại `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`. Trên Windows, nếu Gradle báo đường dẫn có ký tự ngoài ASCII, hãy build từ một thư mục có đường dẫn không dấu.

## Chạy trên iOS (cần máy Mac)

Không build được iOS trên Windows. Trên Mac có Xcode và CocoaPods:

```bash
cd mobile
flutter pub get
open ios/Runner.xcworkspace   # chọn Team ở Signing & Capabilities
flutter run --dart-define=API_BASE_URL=http://<ip-may-dev>:3000
```

- iOS Simulator dùng được `http://localhost:3000`. Máy thật cần IP LAN của máy dev; Info.plist đã bật `NSAllowsLocalNetworking`. Bản release cần HTTPS.
- Bundle ID: `com.showmeproduct.mobile`. Đổi nếu Apple Developer account của bạn không dùng được.
- Nhắc việc dùng thông báo cục bộ; iOS sẽ hỏi quyền khi app nhắc lần đầu.
- Widget Top 3 mới có trên Android. Code WidgetKit viết sẵn ở `ios/NextWidget/` (chưa chạy thử), xem `ios/NextWidget/README.md` để thêm target.

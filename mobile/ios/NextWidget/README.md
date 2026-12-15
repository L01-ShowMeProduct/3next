# Widget Top 3 cho iOS (WidgetKit)

Code Swift đã viết sẵn nhưng **chưa được biên dịch hay chạy thử** (viết trên Windows). Cần thêm target trong Xcode trên Mac một lần.

## Thêm target

1. Mở `ios/Runner.xcworkspace` trong Xcode.
2. File > New > Target > **Widget Extension**. Tên `NextWidget`, bỏ chọn "Include Live Activity" và "Include Configuration App Intent". Chọn Activate khi được hỏi.
3. Xóa các file Xcode tự sinh trong thư mục `NextWidget` (kể cả `NextWidget.swift` mẫu), rồi thêm `ios/NextWidget/NextWidget.swift` của repo vào target `NextWidget`.
4. Đặt **iOS Deployment Target = 17.0** cho target `NextWidget` (nút bấm tương tác dùng App Intents).
5. Cả hai target `Runner` và `NextWidget`: Signing & Capabilities > + Capability > **App Groups**, thêm `group.com.showmeproduct.mobile`. Đổi cả hằng `group` trong `NextWidget.swift` lẫn `appGroup` trong `AppDelegate.swift` nếu bạn dùng tên khác.
6. Chạy `flutter run` trên iPhone/Simulator, nhấn giữ màn hình chính, thêm widget 3Next.

## Hoạt động

- App Flutter gọi kênh `3next/widget`, `AppDelegate.swift` ghi địa chỉ API vào App Group; widget tự gọi `GET /tasks?status=open&ranked=true` và `PATCH /tasks/:id/status`.
- Địa chỉ HTTP (không phải HTTPS) chỉ chạy được với mạng nội bộ; target widget cần `NSAppTransportSecurity > NSAllowsLocalNetworking` trong Info.plist nếu thử với server dev. Bản release dùng HTTPS.
- `widgetURL` dùng scheme `next3://open` nhưng app chưa đăng ký scheme này; bấm vào widget chỉ mở app.
- `AppDelegate.swift` dùng `engineBridge.applicationRegistrar.messenger()`; nếu Xcode báo lỗi với phiên bản Flutter của bạn, đổi sang cách lấy messenger tương ứng.

import 'package:flutter/services.dart';

/// Cầu nối tới widget Top 3 trên màn hình chính Android.
/// Widget tự gọi API nên app chỉ cần báo địa chỉ API và nhắc widget tải lại khi dữ liệu đổi.
/// Mọi lỗi (ví dụ chạy test, hoặc nền tảng không có widget) được bỏ qua.
class WidgetBridge {
  const WidgetBridge._();
  static const _channel = MethodChannel('3next/widget');

  static Future<void> setApiBaseUrl(String baseUrl) async {
    try {
      await _channel.invokeMethod<void>('setApiBaseUrl', baseUrl);
    } on MissingPluginException {
      // Không phải Android hoặc đang chạy test.
    } on PlatformException {
      // Bỏ qua, widget vẫn hiện dữ liệu cũ.
    }
  }

  static Future<void> refresh() async {
    try {
      await _channel.invokeMethod<void>('refresh');
    } on MissingPluginException {
      // Bỏ qua.
    } on PlatformException {
      // Bỏ qua.
    }
  }

  /// Mở hộp thoại thêm widget. Trả về false nếu launcher không hỗ trợ.
  static Future<bool> pin() async {
    try {
      return await _channel.invokeMethod<bool>('pin') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}

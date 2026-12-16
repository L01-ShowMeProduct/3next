import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'capture_api.dart' show Task;
import 'reminder_planner.dart';

/// Hẹn thông báo nhắc việc trên máy. Mọi lỗi đều được nuốt lại để không làm hỏng
/// màn hình chính: thiếu quyền hay lỗi hệ thống chỉ khiến không có thông báo.
class ReminderService {
  ReminderService._();
  static final ReminderService instance = ReminderService._();

  static const _channelId = 'deadline_reminders';
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// null nếu chưa hỏi hoặc không hỗ trợ; false nếu người dùng đã từ chối.
  bool? permissionGranted;

  Future<bool> _init() async {
    if (_ready) return true;
    try {
      tz_data.initializeTimeZones();
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          // iOS: quyền được xin trong requestPermission, không hỏi lúc khởi tạo.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _ready = true;
    } catch (e) {
      debugPrint('Không khởi tạo được thông báo: $e');
    }
    return _ready;
  }

  /// Xin quyền thông báo (Android 13 trở lên cần hỏi). Trả về true nếu được phép.
  Future<bool> requestPermission() async {
    if (!await _init()) return false;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final granted = ios != null
          ? await ios.requestPermissions(alert: true, badge: true, sound: true)
          : await android?.requestNotificationsPermission();
      permissionGranted = granted ?? true;
    } catch (e) {
      debugPrint('Không xin được quyền thông báo: $e');
      permissionGranted = false;
    }
    return permissionGranted ?? false;
  }

  /// Hẹn lại toàn bộ nhắc việc theo danh sách việc hiện tại.
  /// Gọi sau mỗi lần tải danh sách hoặc khi một việc đổi trạng thái.
  Future<int> sync(Iterable<Task> tasks) async {
    if (!await _init()) return 0;
    try {
      if (permissionGranted == null) await requestPermission();
      await _plugin.cancelAllPendingNotifications();
      if (permissionGranted == false) return 0;
      final plan = planReminders(tasks, DateTime.now());
      var id = 1;
      for (final r in plan) {
        await _plugin.zonedSchedule(
          id: id++,
          title: r.title,
          body: r.body,
          scheduledDate: tz.TZDateTime.from(r.at, tz.local),
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              _channelId,
              'Nhắc việc đến hạn',
              channelDescription: 'Nhắc các việc sắp đến hạn',
              importance: Importance.high,
              priority: Priority.high,
            ),
            iOS: DarwinNotificationDetails(),
          ),
          // Không cần quyền báo thức chính xác, báo lệch vài phút vẫn chấp nhận được.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: r.taskId,
        );
      }
      return plan.length;
    } catch (e) {
      debugPrint('Không hẹn được thông báo: $e');
      return 0;
    }
  }
}

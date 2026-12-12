import 'capture_api.dart';

/// Một thông báo nhắc việc sẽ được hẹn giờ trên máy.
class PlannedReminder {
  const PlannedReminder({
    required this.taskId,
    required this.at,
    required this.title,
    required this.body,
  });

  final String taskId;
  final DateTime at;
  final String title;
  final String body;

  @override
  String toString() => 'PlannedReminder($taskId, $at, $title)';
}

/// Quy tắc nhắc việc, tách riêng khỏi plugin để kiểm thử được.
///
/// - Việc có giờ: nhắc trước hạn 1 giờ.
/// - Việc chỉ có ngày: nhắc lúc 8:00 sáng ngày đó.
/// - Việc ưu tiên Cao: nhắc thêm một lần sớm hơn, trước hạn 24 giờ (việc có giờ)
///   hoặc 20:00 tối hôm trước (việc chỉ có ngày).
/// - Bỏ qua việc đã xong, việc không có hạn, và mọi mốc đã qua.
/// - Chỉ giữ [limit] mốc gần nhất, vì hệ điều hành giới hạn số thông báo hẹn giờ.
List<PlannedReminder> planReminders(
  Iterable<Task> tasks,
  DateTime now, {
  int limit = 30,
}) {
  final plan = <PlannedReminder>[];

  void add(Task task, DateTime at, String title) {
    if (!at.isAfter(now)) return;
    plan.add(
      PlannedReminder(
        taskId: task.id,
        at: at,
        title: title,
        body: '${task.title} · ${describeDue(task, now: at)}',
      ),
    );
  }

  for (final task in tasks) {
    final due = task.due;
    if (task.isDone || due == null) continue;
    if (task.hasTime) {
      add(task, due.subtract(const Duration(hours: 1)), 'Sắp đến hạn');
      if (task.priority == Priority.high) {
        add(
          task,
          due.subtract(const Duration(hours: 24)),
          'Việc quan trọng sắp đến hạn',
        );
      }
    } else {
      final day = DateTime(due.year, due.month, due.day);
      add(task, day.add(const Duration(hours: 8)), 'Hôm nay có việc đến hạn');
      if (task.priority == Priority.high) {
        add(
          task,
          day.subtract(const Duration(days: 1)).add(const Duration(hours: 20)),
          'Ngày mai có việc quan trọng',
        );
      }
    }
  }
  plan.sort((a, b) => a.at.compareTo(b.at));
  return plan.take(limit).toList();
}

/// Chữ ngắn mô tả hạn, ví dụ "17:00 hôm nay", "ngày mai", "20/11 09:00".
String describeDue(Task task, {required DateTime now}) {
  final due = task.due;
  if (due == null) return 'chưa có hạn';
  final today = DateTime(now.year, now.month, now.day);
  final dueDay = DateTime(due.year, due.month, due.day);
  final days = dueDay.difference(today).inDays;
  final time = task.hasTime
      ? '${due.hour.toString().padLeft(2, '0')}:${due.minute.toString().padLeft(2, '0')}'
      : null;
  final day = switch (days) {
    0 => 'hôm nay',
    1 => 'ngày mai',
    _ =>
      '${due.day.toString().padLeft(2, '0')}/${due.month.toString().padLeft(2, '0')}',
  };
  return time == null ? day : '$time $day';
}

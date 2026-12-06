import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/services/capture_api.dart';
import 'package:mobile/services/reminder_planner.dart';

Task task(
  String id, {
  DateTime? due,
  bool hasTime = true,
  Priority priority = Priority.medium,
  bool done = false,
}) => Task.fromJson({
  'id': id,
  'title': 'Việc $id',
  'due': due?.toUtc().toIso8601String(),
  'hasTime': hasTime,
  'priority': priority.name,
  'status': done ? 'done' : 'open',
});

void main() {
  // 03/11/2026 14:00 giờ máy.
  final now = DateTime(2026, 11, 3, 14);

  test('việc có giờ được nhắc trước hạn 1 giờ', () {
    final plan = planReminders([task('a', due: DateTime(2026, 11, 4, 9))], now);
    expect(plan, hasLength(1));
    expect(plan.single.at, DateTime(2026, 11, 4, 8));
    // Thông báo hiện lúc 8:00 ngày 04/11 nên chữ "hôm nay" là đúng lúc người dùng đọc.
    expect(plan.single.body, contains('09:00 hôm nay'));
  });

  test('việc chỉ có ngày được nhắc lúc 8 giờ sáng ngày đó', () {
    final plan = planReminders([
      task('a', due: DateTime(2026, 11, 6, 23, 59), hasTime: false),
    ], now);
    expect(plan.single.at, DateTime(2026, 11, 6, 8));
  });

  test('việc ưu tiên Cao có thêm nhắc sớm', () {
    final timed = planReminders([
      task('a', due: DateTime(2026, 11, 5, 17), priority: Priority.high),
    ], now);
    expect(timed.map((r) => r.at), [
      DateTime(2026, 11, 4, 17),
      DateTime(2026, 11, 5, 16),
    ]);
    final dateOnly = planReminders([
      task(
        'b',
        due: DateTime(2026, 11, 6, 23, 59),
        hasTime: false,
        priority: Priority.high,
      ),
    ], now);
    expect(dateOnly.map((r) => r.at), [
      DateTime(2026, 11, 5, 20),
      DateTime(2026, 11, 6, 8),
    ]);
  });

  test('bỏ việc đã xong, không có hạn và mốc đã qua', () {
    final plan = planReminders([
      task('done', due: DateTime(2026, 11, 4, 9), done: true),
      task('none'),
      // Hạn 14:30 hôm nay thì mốc nhắc 13:30 đã qua.
      task('late', due: DateTime(2026, 11, 3, 14, 30)),
      // Việc chỉ có ngày của hôm nay: 8:00 sáng đã qua.
      task('today', due: DateTime(2026, 11, 3, 23, 59), hasTime: false),
    ], now);
    expect(plan, isEmpty);
  });

  test('sắp theo thời gian và giới hạn số lượng', () {
    final tasks = [
      for (var i = 0; i < 10; i++)
        task('t$i', due: DateTime(2026, 11, 10 - i, 12)),
    ];
    final plan = planReminders(tasks, now, limit: 3);
    expect(plan, hasLength(3));
    expect(plan.first.at.isBefore(plan.last.at), isTrue);
    expect(plan.first.taskId, 't6');
  });
}

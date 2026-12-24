import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mobile/main.dart';
import 'package:mobile/services/capture_api.dart';

class _TestApi extends CaptureApi {
  _TestApi() : super(baseUrl: '');

  final tasks = <Task>[];
  bool multiple = false;

  @override
  Future<Task> updateTask(Task task) async {
    tasks[tasks.indexWhere((t) => t.id == task.id)] = task;
    return task;
  }

  @override
  Future<void> deleteTask(String id) async {
    tasks.removeWhere((t) => t.id == id);
  }

  static const draft = {
    'id': 'draft-1',
    'title': 'Gửi slide',
    'due': null,
    'hasTime': false,
    'priority': 'medium',
  };

  @override
  Future<Capture> create(String text, {bool fromVoice = false}) async =>
      Capture.fromJson({'id': 'capture-1', 'status': 'draft', 'drafts': []});

  @override
  Future<Capture> parse(String id) async => Capture.fromJson({
    'id': id,
    'status': 'review',
    'drafts': [
      draft,
      if (multiple) {...draft, 'id': 'draft-2', 'title': 'Mua sách'},
    ],
  });

  @override
  Future<void> confirm(Capture capture) async =>
      tasks.addAll(capture.drafts.where((task) => task.selected));

  @override
  Future<List<Task>> listTasks({bool ranked = false}) async =>
      tasks.where((task) => !ranked || !task.isDone).toList();

  @override
  Future<void> setCompleted(String id, bool value) async {
    tasks.singleWhere((task) => task.id == id).isDone = value;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Calendar filters tasks and updates after completion', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = _TestApi();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 18);
    api.tasks.addAll([
      Task.fromJson({
        ..._TestApi.draft,
        'due': today.toUtc().toIso8601String(),
        'hasTime': true,
      }),
      Task.fromJson({..._TestApi.draft, 'id': 'other', 'title': 'Mua bút'}),
      Task.fromJson({
        ..._TestApi.draft,
        'id': 'late',
        'title': 'Việc cũ',
        'due': '2020-01-01T16:59:00Z',
      }),
    ]);
    await tester.pumpWidget(ThreeNextApp(api: api));
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(find.text('VIỆC CỦA TÔI'));
    await tap(find.byTooltip('Lịch'));
    await tester.drag(find.byType(ListView), const Offset(0, -320));
    await tester.pumpAndSettle();
    expect(find.text('Gửi slide'), findsOneWidget);
    expect(find.text('Mua bút'), findsNothing);
    await tap(find.text('Chưa có hạn (1)'));
    expect(find.text('Mua bút'), findsOneWidget);
    await tap(find.textContaining('Quá hạn ('));
    expect(find.text('Việc cũ'), findsOneWidget);
    await tap(find.byTooltip('Hoàn thành Việc cũ'));
    expect(find.text('Việc cũ'), findsNothing);
    await tap(find.text('Hôm nay'));
    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(-220, 0));
    await tester.pumpAndSettle();
    final nextMonth = DateTime(now.year, now.month + 1);
    expect(
      find.text('Tháng ${nextMonth.month} / ${nextMonth.year}'),
      findsOneWidget,
    );
    await tap(find.byTooltip('Danh sách'));
    expect(find.text('Top 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('All task indicators stay centered inside the rounded bar', (
    tester,
  ) async {
    await tester.pumpWidget(ThreeNextApp(api: _TestApi()));
    await tester.tap(find.text('VIỆC CỦA TÔI'));
    await tester.pumpAndSettle();
    for (final width in [320.0, 390.0, 600.0]) {
      await tester.binding.setSurfaceSize(Size(width, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpAndSettle();
      for (final label in ['Top 3', 'Chưa xong', 'Đã xong']) {
        final tab = find
            .ancestor(
              of: find.text(label).first,
              matching: find.byType(InkWell),
            )
            .first;
        await tester.tap(tab);
        await tester.pumpAndSettle();
        final marker = find.byKey(const ValueKey('task-tab-indicator'));
        expect(find.descendant(of: tab, matching: marker), findsOneWidget);
        final bounds = tester.getRect(tab);
        final line = tester.getRect(marker);
        expect(line.center.dx, closeTo(bounds.center.dx, 0.1));
        expect(bounds.bottom - line.bottom, 4);
        expect(line.width, closeTo(40, 0.01));
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('Review an edited draft, save, and complete from Top 3', (
    tester,
  ) async {
    final api = _TestApi();
    await tester.pumpWidget(ThreeNextApp(api: api));
    await tester.enterText(find.byType(TextField), 'Hôm nay gửi slide');
    await tester.pump();
    await tester.ensureVisible(find.text('Tách công việc'));
    await tester.tap(find.text('Tách công việc'));
    await tester.pumpAndSettle();
    expect(find.text('Xác nhận 1 việc'), findsOneWidget);
    await tester.tap(find.text('Xem lời nhắn gốc'));
    await tester.pumpAndSettle();
    expect(find.text('Hôm nay gửi slide'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Chỉnh sửa Gửi slide'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Gửi slide cho nhóm');
    final slider = tester.widget<Slider>(find.byType(Slider));
    slider.onChanged!(2);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu thay đổi'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lưu 1 việc'));
    await tester.pumpAndSettle();
    expect(find.text('1 việc tiếp theo'), findsOneWidget);
    expect(find.text('Gửi slide cho nhóm'), findsOneWidget);
    expect(api.tasks.single.priority, Priority.high);

    await tester.tap(find.byTooltip('Hoàn thành Gửi slide cho nhóm'));
    await tester.pumpAndSettle();
    expect(find.text('Không còn việc đang mở.'), findsOneWidget);
    await tester.tap(find.text('Đã xong').first);
    await tester.pumpAndSettle();
    expect(find.text('Gửi slide cho nhóm'), findsOneWidget);
    expect(api.tasks.single.isDone, isTrue);

    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có việc nào hoàn thành.'), findsOneWidget);
    expect(api.tasks.single.isDone, isFalse);
  });

  testWidgets('Remove, undo and omit a draft from confirmation', (
    tester,
  ) async {
    final api = _TestApi()..multiple = true;
    await tester.pumpWidget(ThreeNextApp(api: api));
    await tester.enterText(find.byType(TextField), 'Gửi slide, mua sách');
    await tester.pump();
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Tách công việc'));
    await tap(find.text('Bỏ việc này').first);
    expect(find.text('Gửi slide'), findsNothing);
    await tap(find.text('Hoàn tác bỏ việc (1)'));
    expect(find.text('Lưu 2 việc'), findsOneWidget);
    await tap(find.text('Bỏ việc này').first);
    await tap(find.text('Lưu 1 việc'));
    expect(api.tasks.single.title, 'Mua sách');
  });

  testWidgets(
    'Open filter, edit after save, cancel and delete a completed task',
    (tester) async {
      final api = _TestApi();
      api.tasks.addAll([
        Task.fromJson({
          ..._TestApi.draft,
          'id': 'd',
          'status': 'done',
          'title': 'Việc cũ',
        }),
        Task.fromJson({
          ..._TestApi.draft,
          'due': DateTime(2026, 12, 22, 10, 45).toUtc().toIso8601String(),
          'hasTime': true,
        }),
      ]);
      await tester.pumpWidget(ThreeNextApp(api: api));
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(find.text('VIỆC CỦA TÔI'));
      await tap(find.text('Chưa xong'));
      expect(find.text('Việc cũ'), findsNothing);
      await tap(find.text('Gửi slide'));
      expect(find.text('10:45'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'Gửi tài liệu');
      await tap(find.text('Xóa hạn'));
      await tap(find.text('Lưu thay đổi'));
      expect(api.tasks.last.due, isNull);
      expect(find.text('Gửi tài liệu'), findsOneWidget);
      await tap(find.text('Đã xong').first);
      await tap(find.byTooltip('Tùy chọn Việc cũ'));
      await tap(find.text('Xóa'));
      await tap(find.text('Hủy'));
      expect(api.tasks.length, 2);
      await tap(find.byTooltip('Tùy chọn Việc cũ'));
      await tap(find.text('Xóa'));
      await tap(find.text('Xóa việc'));
      expect(api.tasks.single.title, 'Gửi tài liệu');
      expect(find.text('Chưa có việc nào hoàn thành.'), findsOneWidget);
    },
  );
}

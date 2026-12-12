import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mobile/main.dart';
import 'package:mobile/services/capture_api.dart';

class _TestApi extends CaptureApi {
  _TestApi() : super(baseUrl: '');

  final tasks = <Task>[];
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
    'drafts': [draft],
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
}

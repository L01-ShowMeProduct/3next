import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/main.dart';
import 'package:mobile/services/capture_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Api extends CaptureApi {
  _Api() : super(baseUrl: '');

  final tasks = <Task>[
    Task.fromJson({
      'id': 'a',
      'title': 'Gửi slide cho nhóm',
      'due': DateTime.now()
          .add(const Duration(hours: 5))
          .toUtc()
          .toIso8601String(),
      'hasTime': true,
      'priority': 'high',
      'status': 'open',
    }),
    Task.fromJson({
      'id': 'b',
      'title': 'Mua bút',
      'due': null,
      'hasTime': false,
      'priority': 'low',
      'status': 'done',
    }),
  ];

  @override
  Future<List<Task>> listTasks({bool ranked = false}) async =>
      tasks.where((t) => !ranked || !t.isDone).toList();
}

Future<void> _openTasks(WidgetTester tester) async {
  await tester.pumpWidget(ThreeNextApp(api: _Api()));
  await tester.pumpAndSettle();
  await tester.tap(find.text('VIỆC CỦA TÔI'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Màn hình ghi việc', () {
    testWidgets('vùng chạm đủ lớn và có nhãn', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(ThreeNextApp(api: _Api()));
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('độ tương phản chữ đạt', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(ThreeNextApp(api: _Api()));
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    testWidgets('chữ phóng to 200% không bị tràn', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
          child: ThreeNextApp(api: _Api()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('Màn hình việc của tôi', () {
    testWidgets('vùng chạm đủ lớn và có nhãn', (tester) async {
      final handle = tester.ensureSemantics();
      await _openTasks(tester);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('độ tương phản chữ đạt', (tester) async {
      final handle = tester.ensureSemantics();
      await _openTasks(tester);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    testWidgets('chữ phóng to 200% không bị tràn', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
          child: ThreeNextApp(api: _Api()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('VIỆC CỦA TÔI'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/services/capture_api.dart';
import 'package:mobile/services/offline_store.dart';

class _FakeApi extends CaptureApi {
  _FakeApi(this.behavior) : super(baseUrl: 'http://test');
  final Future<void> Function(String id, bool done) behavior;
  final calls = <String>[];

  @override
  Future<void> setCompleted(String id, bool value) {
    calls.add('$id:$value');
    return behavior(id, value);
  }
}

Task _task(
  String id, {
  bool done = false,
  DateTime? due,
  String priority = 'medium',
}) => Task.fromJson({
  'id': id,
  'title': 'Việc $id',
  'due': due?.toUtc().toIso8601String(),
  'hasTime': due != null,
  'priority': priority,
  'status': done ? 'done' : 'open',
});

void main() {
  reasonTests();
  late OfflineStore store;
  setUp(() => store = OfflineStore(MemoryStore()));

  test('luu va doc lai danh sach viec giu nguyen noi dung', () async {
    final due = DateTime.utc(2026, 12, 20, 2);
    await store.saveTasks(
      [_task('a', due: due, priority: 'high'), _task('b', done: true)],
      [_task('a', due: due, priority: 'high')],
    );
    final snap = (await store.loadTasks())!;
    expect(snap.all.map((t) => t.id), ['a', 'b']);
    expect(snap.all[0].priority, Priority.high);
    expect(snap.all[0].hasTime, isTrue);
    expect(snap.all[0].due!.toUtc(), due);
    expect(snap.all[1].isDone, isTrue);
    expect(snap.ranked.map((t) => t.id), ['a']);
  });

  test('chua co ban luu thi loadTasks tra ve null', () async {
    expect(await store.loadTasks(), isNull);
  });

  test('moi viec chi giu thao tac hoan thanh cuoi cung', () async {
    await store.queueCompletion('a', true);
    await store.queueCompletion('a', false);
    await store.queueCompletion('b', true);
    expect(await store.pendingCompletions(), {'a': false, 'b': true});
  });

  test('flush gui het khi co mang va xoa hang doi', () async {
    await store.queueCompletion('a', true);
    await store.queueCompletion('b', false);
    final api = _FakeApi((_, _) async {});
    expect(await store.flushCompletions(api), 0);
    expect(api.calls, ['a:true', 'b:false']);
    expect(await store.pendingCompletions(), isEmpty);
  });

  test('flush dung lai khi mat mang va giu nguyen hang doi', () async {
    await store.queueCompletion('a', true);
    await store.queueCompletion('b', true);
    final api = _FakeApi((_, _) async => throw const SocketException('x'));
    expect(await store.flushCompletions(api), 2);
    expect(api.calls, ['a:true']);
    expect(await store.pendingCompletions(), {'a': true, 'b': true});
  });

  test('flush bo thao tac bi may chu tu choi 404 nhung giu loi 500', () async {
    await store.queueCompletion('gone', true);
    await store.queueCompletion('broken', true);
    final api = _FakeApi((id, _) async {
      throw ApiException('loi', id == 'gone' ? 404 : 500);
    });
    expect(await store.flushCompletions(api), 1);
    expect(await store.pendingCompletions(), {'broken': true});
  });

  test('ghi chu chua tach duoc luu, doc va xoa dung cai', () async {
    await store.queueNote('mua bút');
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await store.queueNote('họp nhóm', fromVoice: true);
    var notes = await store.pendingNotes();
    expect(notes.map((n) => n.text), ['mua bút', 'họp nhóm']);
    expect(notes[1].fromVoice, isTrue);
    await store.removeNote(notes.first);
    notes = await store.pendingNotes();
    expect(notes.map((n) => n.text), ['họp nhóm']);
  });

  test('applyPending giu thu tu xep hang khi danh dau xong', () {
    final a = _task('a'), b = _task('b'), c = _task('c');
    final (all, ranked) = applyPending([a, b, c], [c, a, b], {'a': true});
    expect(all.firstWhere((t) => t.id == 'a').isDone, isTrue);
    expect(ranked.map((t) => t.id), ['c', 'b']);
  });

  test('applyPending dua viec mo lai vao danh sach theo han', () {
    final soon = DateTime.utc(2026, 12, 14);
    final later = DateTime.utc(2026, 12, 20);
    final a = _task('a', done: true, due: soon);
    final b = _task('b', due: later);
    final (_, ranked) = applyPending([a, b], [b], {'a': false});
    expect(ranked.map((t) => t.id), ['a', 'b']);
    expect(a.isDone, isFalse);
  });

  test('isOffline chi nhan loi mang va qua thoi gian', () {
    expect(isOffline(const SocketException('x')), isTrue);
    expect(isOffline(TimeoutException('x')), isTrue);
    expect(isOffline(const ApiException('x', 500)), isFalse);
  });
}

void reasonTests() {
  test('ly do xep hang duoc doc va luu lai trong ban cache', () async {
    final task = Task.fromJson({
      'id': 'r',
      'title': 'Viec',
      'due': null,
      'hasTime': false,
      'priority': 'high',
      'status': 'open',
      'reason': 'Hạn trong 6 giờ tới, ưu tiên cao',
    });
    expect(task.reason, 'Hạn trong 6 giờ tới, ưu tiên cao');
    final store = OfflineStore(MemoryStore());
    await store.saveTasks([task], [task]);
    expect((await store.loadTasks())!.ranked.single.reason, task.reason);
  });
}

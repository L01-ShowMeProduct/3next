import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import 'capture_api.dart';

/// Nơi lưu chuỗi trên máy. Tách ra để test không cần plugin.
abstract class KeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class PrefsStore implements KeyValueStore {
  @override
  Future<String?> read(String key) async =>
      (await SharedPreferences.getInstance()).getString(key);

  @override
  Future<void> write(String key, String value) async {
    await (await SharedPreferences.getInstance()).setString(key, value);
  }
}

class MemoryStore implements KeyValueStore {
  final Map<String, String> data = {};

  @override
  Future<String?> read(String key) async => data[key];

  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

/// Lỗi do không có mạng hoặc máy chủ không phản hồi, khác với lỗi do máy chủ từ chối.
bool isOffline(Object error) =>
    error is SocketException || error is TimeoutException;

class TaskSnapshot {
  const TaskSnapshot({
    required this.all,
    required this.ranked,
    required this.savedAt,
  });
  final List<Task> all;
  final List<Task> ranked;
  final DateTime savedAt;
}

/// Một ghi chú đã nhập khi không có mạng, chưa được tách thành việc.
class PendingNote {
  const PendingNote({
    required this.text,
    required this.fromVoice,
    required this.at,
  });
  final String text;
  final bool fromVoice;
  final DateTime at;

  Map<String, dynamic> toJson() => {
    'text': text,
    'voice': fromVoice,
    'at': at.millisecondsSinceEpoch,
  };

  factory PendingNote.fromJson(Map<String, dynamic> json) => PendingNote(
    text: json['text'] as String,
    fromVoice: json['voice'] as bool? ?? false,
    at: DateTime.fromMillisecondsSinceEpoch(json['at'] as int),
  );
}

/// Lưu danh sách việc gần nhất và hàng đợi thao tác chưa gửi được.
///
/// Hàng đợi có hai loại. Đánh dấu hoàn thành được gửi lại tự động, mỗi việc
/// chỉ giữ thao tác cuối cùng. Ghi chú chưa tách thì giữ nguyên văn để người
/// dùng tự xem và sửa sau khi có mạng, vì app luôn cho xem trước khi lưu.
class OfflineStore {
  OfflineStore(this._store);

  static final OfflineStore instance = OfflineStore(PrefsStore());

  static const _tasksKey = 'tasks.cache.v2';
  static const _queueKey = 'queue.v2';

  final KeyValueStore _store;

  Future<void> saveTasks(List<Task> all, List<Task> ranked) async {
    await _store.write(
      _tasksKey,
      jsonEncode({
        'savedAt': DateTime.now().millisecondsSinceEpoch,
        'all': all.map((task) => task.toCache()).toList(),
        'ranked': ranked.map((task) => task.toCache()).toList(),
      }),
    );
  }

  Future<TaskSnapshot?> loadTasks() async {
    final raw = await _store.read(_tasksKey);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      List<Task> read(String key) => (json[key] as List)
          .map((entry) => Task.fromJson(entry as Map<String, dynamic>))
          .toList();
      return TaskSnapshot(
        all: read('all'),
        ranked: read('ranked'),
        savedAt: DateTime.fromMillisecondsSinceEpoch(json['savedAt'] as int),
      );
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> _readQueue() async {
    final raw = await _store.read(_queueKey);
    if (raw == null) return _emptyQueue();
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return {
        'completions': Map<String, dynamic>.from(
          json['completions'] as Map? ?? {},
        ),
        'notes': List<dynamic>.from(json['notes'] as List? ?? []),
      };
    } catch (_) {
      return _emptyQueue();
    }
  }

  Map<String, dynamic> _emptyQueue() => <String, dynamic>{
    'completions': <String, dynamic>{},
    'notes': <dynamic>[],
  };

  Future<void> _writeQueue(Map<String, dynamic> queue) =>
      _store.write(_queueKey, jsonEncode(queue));

  Future<void> queueCompletion(String taskId, bool done) async {
    final queue = await _readQueue();
    (queue['completions'] as Map<String, dynamic>)[taskId] = done;
    await _writeQueue(queue);
  }

  /// Trả về `id -> đã xong hay chưa` của các thao tác chưa gửi.
  Future<Map<String, bool>> pendingCompletions() async {
    final queue = await _readQueue();
    return (queue['completions'] as Map<String, dynamic>).map(
      (id, value) => MapEntry(id, value == true),
    );
  }

  /// Gửi lại các thao tác hoàn thành. Dừng ngay khi mất mạng.
  /// Việc bị máy chủ từ chối vì không còn tồn tại hoặc sai dữ liệu thì bỏ đi.
  /// Trả về số thao tác còn lại.
  Future<int> flushCompletions(CaptureApi api) async {
    final queue = await _readQueue();
    final completions = queue['completions'] as Map<String, dynamic>;
    for (final id in completions.keys.toList()) {
      try {
        await api.setCompleted(id, completions[id] == true);
        completions.remove(id);
      } on ApiException catch (error) {
        final status = error.status ?? 500;
        // 429 chỉ là gọi quá nhanh: giữ lại để gửi sau.
        if (status >= 400 && status < 500 && status != 429) {
          completions.remove(id);
        }
      } catch (error) {
        if (isOffline(error)) break;
      }
    }
    await _writeQueue(queue);
    return completions.length;
  }

  Future<void> queueNote(String text, {bool fromVoice = false}) async {
    final queue = await _readQueue();
    (queue['notes'] as List).add(
      PendingNote(
        text: text,
        fromVoice: fromVoice,
        at: DateTime.now(),
      ).toJson(),
    );
    await _writeQueue(queue);
  }

  Future<List<PendingNote>> pendingNotes() async {
    final queue = await _readQueue();
    return (queue['notes'] as List)
        .map((entry) => PendingNote.fromJson(entry as Map<String, dynamic>))
        .toList();
  }

  Future<void> removeNote(PendingNote note) async {
    final queue = await _readQueue();
    (queue['notes'] as List).removeWhere(
      (entry) =>
          (entry as Map<String, dynamic>)['at'] ==
          note.at.millisecondsSinceEpoch,
    );
    await _writeQueue(queue);
  }
}

/// Áp các thao tác chưa gửi lên danh sách để màn hình hiện đúng trạng thái.
/// Trả về danh sách tất cả và danh sách xếp hạng mới.
(List<Task>, List<Task>) applyPending(
  List<Task> all,
  List<Task> ranked,
  Map<String, bool> pending,
) {
  if (pending.isEmpty) return (all, ranked);
  for (final task in all) {
    final done = pending[task.id];
    if (done != null) task.isDone = done;
  }
  final open = all.where((task) => !task.isDone).toList();
  final byId = {for (final task in ranked) task.id: task};
  final result = <Task>[];
  for (final task in ranked) {
    if (!(pending[task.id] ?? false)) result.add(task);
  }
  // Việc mở lại khi mất mạng chưa có trong danh sách xếp hạng: thêm vào theo hạn.
  for (final task in open) {
    if (!byId.containsKey(task.id) && pending[task.id] == false) {
      result.add(task);
    }
  }
  if (result.length == ranked.where((t) => !(pending[t.id] ?? false)).length) {
    return (all, result);
  }
  result.sort((a, b) {
    final da = a.due;
    final db = b.due;
    if (da == null && db == null) return b.priority.index - a.priority.index;
    if (da == null) return 1;
    if (db == null) return -1;
    final byDue = da.compareTo(db);
    return byDue != 0 ? byDue : b.priority.index - a.priority.index;
  });
  return (all, result);
}

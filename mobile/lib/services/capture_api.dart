import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

enum Priority {
  low('Thấp'),
  medium('Vừa'),
  high('Cao');

  const Priority(this.label);
  final String label;
}

class Task {
  Task.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      title = json['title'] as String,
      due = DateTime.tryParse(json['due'] as String? ?? '')?.toLocal(),
      hasTime = json['hasTime'] as bool,
      priority = Priority.values.byName(json['priority'] as String),
      isDone = json['status'] == 'done',
      warning = json['warning'] as String?,
      reason = json['reason'] as String?,
      selected = json['selected'] as bool? ?? true;

  final String id;
  String title;
  DateTime? due;
  bool hasTime;
  Priority priority;
  bool isDone;
  final String? warning;

  /// Lý do máy chủ xếp việc này ở vị trí hiện tại, chỉ có trong danh sách xếp hạng.
  final String? reason;
  bool selected;

  Map<String, dynamic> toEdit() => {
    'id': id,
    'title': title,
    'due': due?.toUtc().toIso8601String(),
    'hasTime': hasTime,
    'priority': priority.name,
  };

  /// Dạng JSON giống phản hồi của máy chủ, để lưu trên máy rồi đọc lại bằng fromJson.
  Map<String, dynamic> toCache() => {
    ...toEdit(),
    'status': isDone ? 'done' : 'open',
    'reason': reason,
  };
}

class Capture {
  Capture.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      text = json['text'] as String? ?? '',
      status = json['status'] as String,
      drafts = (json['drafts'] as List)
          .map((entry) => Task.fromJson(entry as Map<String, dynamic>))
          .toList();

  final String id;
  final String text;
  final String status;
  final List<Task> drafts;
}

class ApiException implements Exception {
  const ApiException(this.message, [this.status]);
  final String message;
  final int? status;
}

String requestError(Object error) => switch (error) {
  ApiException() => error.message,
  TimeoutException() => 'Máy chủ phản hồi quá lâu. Hãy thử lại.',
  SocketException() => 'Không kết nối được máy chủ. Hãy kiểm tra kết nối.',
  _ => 'Chưa xử lý được yêu cầu. Hãy thử lại.',
};

class CaptureApi {
  CaptureApi({required this.baseUrl});

  final String baseUrl;

  static const _channel = MethodChannel('3next/widget');

  Future<String> _authorization() async {
    final token = await _channel.invokeMethod<String>('installationToken');
    if (token == null || !RegExp(r'^[a-f0-9]{64}$').hasMatch(token)) {
      throw const ApiException('Không thể mở phiên riêng trên thiết bị này.');
    }
    return 'Bearer $token';
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      return await (() async {
        final root = baseUrl.replaceFirst(RegExp(r'/+$'), '');
        final auth = await _authorization();
        final request = await client.openUrl(
          method,
          Uri.parse('$root/v2$path'),
        );
        request.followRedirects = false;
        request.headers.set(HttpHeaders.authorizationHeader, auth);
        if (body != null) {
          request.headers.contentType = ContentType.json;
          request.write(jsonEncode(body));
        }
        final response = await request.close();
        final text = await response.transform(utf8.decoder).join();
        if (response.statusCode == 404 &&
            (path == '/tasks' || path == '/captures')) {
          throw const ApiException(
            'Máy chủ chưa hỗ trợ bản riêng tư. Hãy cập nhật máy chủ.',
            404,
          );
        }
        Map<String, dynamic> result;
        try {
          result = jsonDecode(text) as Map<String, dynamic>;
        } on FormatException {
          throw const ApiException('Máy chủ trả về phản hồi không hợp lệ.');
        } on TypeError {
          throw const ApiException('Máy chủ trả về phản hồi không hợp lệ.');
        }
        if (response.statusCode < 200 || response.statusCode >= 300) {
          final message = result['message'];
          throw ApiException(
            message is List
                ? message.join('\n')
                : message?.toString() ?? 'Yêu cầu chưa thành công.',
            response.statusCode,
          );
        }
        return result;
      })().timeout(const Duration(seconds: 65));
    } finally {
      client.close(force: true);
    }
  }

  Future<Capture> create(String text, {bool fromVoice = false}) async =>
      Capture.fromJson(
        await _request('POST', '/captures', {
          'text': text,
          'mode': fromVoice ? 'voice' : 'text',
        }),
      );

  Future<Capture> getCapture(String id) async =>
      Capture.fromJson(await _request('GET', '/captures/$id'));

  /// Mặc định tách bằng bộ quy tắc. Build với --dart-define=PARSE_ENGINE=gemini để
  /// thử Gemini trước (nội dung ghi chú sẽ được máy chủ gửi tới Google); lỗi thì
  /// quay về bộ quy tắc.
  static const _engine = String.fromEnvironment(
    'PARSE_ENGINE',
    defaultValue: 'local',
  );

  Future<Capture> parse(String id) async {
    Future<Capture> run(String engine) async => Capture.fromJson(
      await _request('POST', '/captures/$id/parse', {'engine': engine}),
    );
    if (_engine != 'gemini') return run('local');
    try {
      return await run('gemini');
    } on ApiException {
      return run('local');
    }
  }

  Future<void> discard(String id) async {
    await _request('DELETE', '/captures/$id');
  }

  Future<void> confirm(Capture capture) async {
    final selected = capture.drafts.where((task) => task.selected);
    await _request('POST', '/captures/${capture.id}/confirm', {
      'selectedIds': selected.map((task) => task.id).toList(),
      'edits': selected.map((task) => task.toEdit()).toList(),
    });
  }

  Future<List<Task>> listTasks({bool ranked = false}) async {
    final result = await _request(
      'GET',
      ranked ? '/tasks?status=open&ranked=true' : '/tasks',
    );
    return (result['tasks'] as List)
        .map((entry) => Task.fromJson(entry as Map<String, dynamic>))
        .toList();
  }

  Future<Task> updateTask(Task task) async {
    final fields = task.toEdit()..remove('id');
    return Task.fromJson(await _request('PATCH', '/tasks/${task.id}', fields));
  }

  Future<void> deleteTask(String id) async {
    await _request('DELETE', '/tasks/$id');
  }

  Future<void> setCompleted(String id, bool value) async {
    await _request('PATCH', '/tasks/$id/status', {
      'status': value ? 'done' : 'open',
    });
  }
}

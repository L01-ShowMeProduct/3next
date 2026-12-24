import 'package:flutter/material.dart';

import '../services/capture_api.dart';
import '../services/offline_store.dart';
import '../services/reminder_service.dart';
import '../services/widget_bridge.dart';
import '../widgets/design.dart';
import 'task_editor.dart';
import 'task_calendar.dart';

enum _TaskTab {
  next('Top 3'),
  open('Chưa xong'),
  done('Đã xong');

  const _TaskTab(this.label);
  final String label;
}

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key, required this.api, this.reminders = false});
  final CaptureApi api;
  final bool reminders;

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  List<Task> _all = [];
  List<Task> _ranked = [];
  _TaskTab _tab = _TaskTab.next;
  bool _calendar = false;
  DateTime _selected = DateUtils.dateOnly(DateTime.now());
  late bool _reminders = widget.reminders;
  bool _busy = true;
  bool _loaded = false;
  bool _offline = false;
  DateTime? _savedAt;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = OfflineStore.instance;
    try {
      await store.flushCompletions(widget.api);
      final result = await Future.wait([
        widget.api.listTasks(),
        widget.api.listTasks(ranked: true),
      ]);
      final (all, ranked) = applyPending(
        result[0],
        result[1],
        await store.pendingCompletions(),
      );
      await store.saveTasks(all, ranked);
      if (!mounted) return;
      setState(() {
        _all = all;
        _ranked = ranked;
        _loaded = true;
        _offline = false;
        _error = null;
      });
      _syncDevice(all);
    } catch (error) {
      if (!mounted) return;
      final snapshot = isOffline(error) ? await store.loadTasks() : null;
      if (snapshot == null) {
        if (mounted) setState(() => _error = requestError(error));
        return;
      }
      final (all, ranked) = applyPending(
        snapshot.all,
        snapshot.ranked,
        await store.pendingCompletions(),
      );
      if (!mounted) return;
      setState(() {
        _all = all;
        _ranked = ranked;
        _loaded = true;
        _offline = true;
        _savedAt = snapshot.savedAt;
      });
      ReminderService.instance.sync(all);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Cập nhật widget màn hình chính và hẹn lại thông báo nhắc việc theo danh sách mới.
  /// Chạy nền, lỗi không ảnh hưởng màn hình.
  Future<void> _syncDevice(List<Task> tasks) async {
    await WidgetBridge.setApiBaseUrl(widget.api.baseUrl);
    await WidgetBridge.refresh();
    await ReminderService.instance.sync(tasks);
  }

  Future<void> _addWidget() async {
    final supported = await WidgetBridge.pin();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            supported
                ? 'Hãy xác nhận để thêm widget.'
                : 'Nhấn giữ màn hình chính, chọn Widget rồi chọn 3Next.',
          ),
        ),
      );
  }

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    await _load();
  }

  Future<void> _edit(Task original) async {
    if (_busy) return;
    final copy = Task.fromJson(original.toCache());
    if (await showTaskEditor(context, copy) != true || !mounted || _busy) {
      return;
    }
    await _changeTask(original.id, replacement: copy);
  }

  Future<void> _delete(Task task) async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa công việc?'),
        content: Text(
          '“${task.title}” sẽ bị xóa cùng các lời nhắc. Không thể hoàn tác.',
        ),
        scrollable: true,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: NextColors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa việc'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted && !_busy) await _changeTask(task.id);
  }

  Future<void> _changeTask(String id, {Task? replacement}) async {
    final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      Task? saved;
      if (replacement == null) {
        await widget.api.deleteTask(id);
      } else {
        saved = await widget.api.updateTask(replacement);
      }
      // Preserve the confirmed change even if the subsequent ranking request fails.
      List<Task> updated(List<Task> tasks) => [
        for (final t in tasks)
          if (t.id != id) t else ?saved,
      ];
      final all = updated(_all);
      final ranked = updated(_ranked);
      await OfflineStore.instance.saveTasks(all, ranked);
      if (!mounted) {
        _syncDevice(all);
        return;
      }
      setState(() {
        _all = all;
        _ranked = ranked;
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text(saved == null ? 'Đã xóa việc' : 'Đã lưu thay đổi'),
        ),
      );
      await _load();
      if (mounted && (_offline || _error != null)) _syncDevice(all);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text(requestError(error)),
          action: SnackBarAction(
            label: 'Thử lại',
            onPressed: () {
              if (mounted && !_busy) _changeTask(id, replacement: replacement);
            },
          ),
        ),
      );
    }
  }

  Future<void> _setCompleted(
    Task task,
    bool value, {
    bool showUndo = true,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.setCompleted(task.id, value);
      if (!mounted) return;
      setState(() {
        for (final item in _all) {
          if (item.id == task.id) item.isDone = value;
        }
        if (value) {
          _ranked = _ranked.where((item) => item.id != task.id).toList();
        }
      });
      await _load();
      if (!mounted || !showUndo) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(value ? 'Đã hoàn thành' : 'Đã mở lại công việc'),
            action: SnackBarAction(
              label: 'Hoàn tác',
              onPressed: () {
                _setCompleted(task, !value, showUndo: false);
              },
            ),
          ),
        );
    } catch (error) {
      if (!mounted) return;
      if (isOffline(error)) {
        await _completeOffline(task, value);
        return;
      }
      setState(() {
        _busy = false;
        _error = requestError(error);
      });
    }
  }

  /// Không có mạng: ghi nhận trên máy, gửi lại khi có kết nối.
  Future<void> _completeOffline(Task task, bool value) async {
    final store = OfflineStore.instance;
    await store.queueCompletion(task.id, value);
    final (all, ranked) = applyPending(_all, _ranked, {task.id: value});
    await store.saveTasks(all, ranked);
    if (!mounted) return;
    setState(() {
      _all = all;
      _ranked = ranked;
      _offline = true;
      _busy = false;
    });
    ReminderService.instance.sync(all);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Chưa có mạng. Đã lưu trên máy, sẽ gửi khi có kết nối.',
          ),
        ),
      );
  }

  List<Task> get _upcoming {
    final cutoff = DateTime.now().add(const Duration(hours: 24));
    return _ranked
        .where((task) => task.due?.isBefore(cutoff) ?? false)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final next = _ranked.take(3).toList();
    final done = _all.where((task) => task.isDone).toList();
    final pendingCount = _all.length - done.length;
    final calendar = _calendar && !_reminders;
    final now = DateTime.now();
    final rows = calendar
        ? (_all.where((task) {
            if (_selected == overdueDay) {
              return !task.isDone && (task.due?.isBefore(now) ?? false);
            }
            if (_selected == undatedDay) {
              return task.due == null && !task.isDone;
            }
            return DateUtils.isSameDay(taskDay(task), _selected);
          }).toList()..sort((a, b) {
            if (a.isDone != b.isDone) return a.isDone ? 1 : -1;
            if (a.hasTime != b.hasTime) return a.hasTime ? -1 : 1;
            return a.due?.compareTo(b.due!) ?? 0;
          }))
        : _reminders
        ? _upcoming
        : switch (_tab) {
            _TaskTab.next => next,
            _TaskTab.open => _ranked,
            _TaskTab.done => done,
          };
    final (title, subtitle) = _reminders
        ? (
            'Nhắc việc',
            'Các việc đang mở đến hạn trong 24 giờ tới hoặc đã quá hạn',
          )
        : switch (_tab) {
            _TaskTab.next => (
              '${next.length} việc tiếp theo',
              'Thứ tự theo hạn và mức ưu tiên',
            ),
            _TaskTab.open => (
              'Việc chưa xong',
              '$pendingCount việc đang chờ hoàn thành',
            ),
            _TaskTab.done => (
              'Đã hoàn thành',
              '${done.length} việc đã hoàn thành',
            ),
          };
    final empty = _reminders
        ? 'Không có việc sắp đến hạn.'
        : switch (_tab) {
            _TaskTab.next => 'Không còn việc đang mở.',
            _TaskTab.open => 'Không còn việc nào chưa xong.',
            _TaskTab.done => 'Chưa có việc nào hoàn thành.',
          };
    return NextScaffold(
      showingTasks: true,
      headerAction: _reminders
          ? null
          : IconButton(
              tooltip: calendar ? 'Danh sách' : 'Lịch',
              style: IconButton.styleFrom(
                backgroundColor: NextColors.soft,
                foregroundColor: NextColors.blue,
                side: const BorderSide(color: NextColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                minimumSize: const Size.square(44),
              ),
              icon: Icon(
                calendar ? Icons.list_rounded : Icons.calendar_month_outlined,
              ),
              onPressed: () => setState(() {
                _calendar = !calendar;
                _selected = DateUtils.dateOnly(DateTime.now());
              }),
            ),
      onCapture: () => Navigator.pop(context),
      onTasks: _reminders ? () => setState(() => _reminders = false) : null,
      onReminders: () => setState(() => _reminders = !_reminders),
      body: Column(
        children: [
          const SizedBox(height: 16),
          if (!_reminders && !calendar) ...[
            DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  _tabItem(_TaskTab.next, next.length),
                  _tabItem(_TaskTab.open, pendingCount),
                  _tabItem(_TaskTab.done, done.length),
                ],
              ),
            ),
          ],
          if (_busy) const LinearProgressIndicator(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 22, 16, 24),
                children: [
                  if (calendar) ...[
                    TaskCalendar(
                      tasks: _all,
                      selected: _selected,
                      onSelect: (day) => setState(() => _selected = day),
                    ),
                    const SizedBox(height: 16),
                    NextHeading(
                      _selected == overdueDay
                          ? 'Việc quá hạn'
                          : _selected == undatedDay
                          ? 'Việc chưa có hạn'
                          : 'Ngày ${_selected.day}/${_selected.month}/${_selected.year}',
                      '${rows.length} việc · Số trên lịch là việc chưa xong',
                      large: false,
                    ),
                  ] else
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: NextHeading(title, subtitle, large: false),
                    ),
                  const SizedBox(height: 12),
                  if (_error case final message?) ...[
                    NextError(message, retry: _refresh),
                    const SizedBox(height: 12),
                  ],
                  if (_offline) ...[
                    NextCard(
                      child: Text(
                        _savedAt == null
                            ? 'Chưa kết nối được máy chủ. Thao tác của bạn được lưu trên máy và sẽ gửi khi có mạng. Kéo xuống để thử lại.'
                            : 'Chưa kết nối được máy chủ. Đang hiện bản lưu lúc ${_savedAt!.hour.toString().padLeft(2, '0')}:${_savedAt!.minute.toString().padLeft(2, '0')} ngày ${_savedAt!.day}/${_savedAt!.month}. Thao tác của bạn được lưu trên máy và sẽ gửi khi có mạng. Kéo xuống để thử lại.',
                        style: const TextStyle(color: NextColors.navy),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_reminders) ...[
                    NextCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Thông báo nhắc việc được hẹn trước hạn 1 giờ, hoặc 8:00 sáng với việc chỉ có ngày. Việc ưu tiên Cao được nhắc thêm một lần sớm hơn.',
                            style: TextStyle(color: NextColors.navy),
                          ),
                          if (ReminderService.instance.permissionGranted ==
                              false) ...[
                            const SizedBox(height: 8),
                            const Text(
                              'Bạn đã tắt quyền thông báo. Bật lại trong Cài đặt, Ứng dụng, 3Next, Thông báo.',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ],
                          const SizedBox(height: 12),
                          NextButton(
                            'Thêm widget Top 3 vào màn hình chính',
                            primary: false,
                            onPressed: _addWidget,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_loaded && rows.isEmpty && _error == null && !_busy) ...[
                    NextCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            calendar ? 'Không có việc trong mục này.' : empty,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: NextColors.navy,
                            ),
                          ),
                          if (!calendar &&
                              !_reminders &&
                              _tab != _TaskTab.done) ...[
                            const SizedBox(height: 12),
                            NextButton(
                              'Ghi việc',
                              primary: false,
                              onPressed: () => Navigator.pop(context),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  for (final (index, task) in rows.indexed) ...[
                    _TaskRow(
                      task: task,
                      rank: !calendar && !_reminders && _tab == _TaskTab.next
                          ? index + 1
                          : null,
                      onEdit: _busy ? null : () => _edit(task),
                      onDelete: _busy ? null : () => _delete(task),
                      onToggle: _busy
                          ? null
                          : () => _setCompleted(task, !task.isDone),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabItem(_TaskTab item, int count) {
    final selected = _tab == item;
    final active = item == _TaskTab.done ? NextColors.teal : NextColors.blue;
    final color = selected ? active : NextColors.muted;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: () => setState(() => _tab = item),
          borderRadius: BorderRadius.circular(18),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 9,
                    horizontal: 3,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          item.label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: color,
                            fontSize: 13,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        constraints: const BoxConstraints(minWidth: 20),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? active : NextColors.soft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$count',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: selected ? Colors.white : NextColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  Positioned(
                    bottom: 4,
                    child: Container(
                      key: const ValueKey('task-tab-indicator'),
                      width: 40,
                      height: 3,
                      decoration: BoxDecoration(
                        color: active,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    required this.task,
    required this.rank,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });
  final Task task;
  final int? rank;
  final VoidCallback? onToggle;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  Widget _menu() => PopupMenuButton<String>(
    tooltip: 'Tùy chọn ${task.title}',
    enabled: onEdit != null,
    icon: const Icon(Icons.more_horiz_rounded, color: NextColors.navy),
    onSelected: (action) =>
        action == 'edit' ? onEdit?.call() : onDelete?.call(),
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'edit', child: Text('Chỉnh sửa')),
      PopupMenuItem(
        value: 'delete',
        child: Text('Xóa', style: TextStyle(color: NextColors.red)),
      ),
    ],
  );

  Widget _checkbox() => IconButton(
    tooltip: task.isDone ? 'Mở lại ${task.title}' : 'Hoàn thành ${task.title}',
    onPressed: onToggle,
    icon: Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: task.isDone ? NextColors.teal : Colors.white,
        border: Border.all(
          color: task.isDone ? NextColors.teal : NextColors.border,
        ),
        borderRadius: BorderRadius.circular(5),
      ),
      child: task.isDone
          ? const NextIcon('check', size: 14, color: Colors.white)
          : null,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final title = InkWell(
      onTap: onEdit,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            task.title,
            style: TextStyle(
              color: NextColors.navy,
              fontWeight: FontWeight.w700,
              fontSize: 16,
              decoration: task.isDone
                  ? TextDecoration.lineThrough
                  : TextDecoration.none,
            ),
          ),
        ),
      ),
    );
    final deadline = Text(
      deadlineLabel(context, task),
      style: const TextStyle(
        color: NextColors.muted,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
    );
    if (rank case final number?) {
      return Row(
        children: [
          SizedBox(width: 48, child: _checkbox()),
          Expanded(
            child: NextCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    alignment: Alignment.center,
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: NextColors.soft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$number',
                      style: const TextStyle(
                        color: NextColors.blue,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        title,
                        const SizedBox(height: 7),
                        Text(
                          task.reason ?? 'Theo điểm hạn và ưu tiên',
                          style: const TextStyle(
                            color: NextColors.blue,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 8),
                        deadline,
                      ],
                    ),
                  ),
                  _menu(),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: NextCard(
            padding: const EdgeInsets.fromLTRB(6, 6, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _checkbox(),
                    Expanded(child: title),
                    _menu(),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          NextIcon(
                            'calendar',
                            size: 14,
                            color: task.isDone ? NextColors.teal : null,
                          ),
                          const SizedBox(width: 6),
                          Flexible(child: deadline),
                        ],
                      ),
                      PriorityPill(task.priority),
                      NextPill(
                        task.isDone ? 'Đã xong' : 'Chưa làm',
                        background: task.isDone
                            ? NextColors.teal
                            : NextColors.soft,
                        color: task.isDone ? Colors.white : NextColors.muted,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

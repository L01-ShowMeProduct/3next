import 'package:flutter/material.dart';

import '../services/capture_api.dart';
import '../widgets/design.dart';
import 'task_editor.dart';

class ReviewCapture extends StatefulWidget {
  const ReviewCapture({
    super.key,
    required this.api,
    required this.capture,
    required this.source,
    required this.openTasks,
    required this.openReminders,
  });

  final CaptureApi api;
  final Capture capture;
  final String source;
  final VoidCallback openTasks;
  final VoidCallback openReminders;

  @override
  State<ReviewCapture> createState() => _ReviewCaptureState();
}

class _ReviewCaptureState extends State<ReviewCapture> {
  bool _saving = false;
  final _removed = <Task>[];
  final _previous = <Task, bool>{};

  @override
  void dispose() {
    for (final task in _removed) {
      task.selected = _previous[task]!;
    }
    super.dispose();
  }

  void _remove(Task task) {
    setState(() {
      _previous[task] = task.selected;
      task.selected = false;
      _removed.add(task);
    });
  }

  void _restore() {
    setState(() {
      final task = _removed.removeLast();
      task.selected = _previous.remove(task)!;
    });
  }

  String? _error;

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.api.confirm(widget.capture);
      if (!mounted) return;
      setState(() => _saving = false);
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = requestError(error);
      });
    }
  }

  Future<void> _edit(Task task) async {
    final edited = await showTaskEditor(context, task);
    if (edited == true && mounted) setState(() {});
  }

  void _showSource() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text(
          'Lời nhắn gốc',
          style: TextStyle(color: NextColors.navy, fontWeight: FontWeight.w800),
        ),
        content: SingleChildScrollView(child: SelectableText(widget.source)),
        actions: [
          NextButton(
            'Đóng',
            primary: false,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final drafts = widget.capture.drafts
        .where((task) => !_removed.contains(task))
        .toList();
    final count = drafts.where((task) => task.selected).length;
    return PopScope(
      canPop: !_saving,
      child: NextScaffold(
        showingTasks: false,
        onCapture: _saving ? null : () => Navigator.of(context).pop(false),
        onTasks: _saving ? null : widget.openTasks,
        onReminders: _saving ? null : widget.openReminders,
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
                children: [
                  NextHeading(
                    'Xác nhận ${drafts.length} việc',
                    'Bạn đã chọn $count việc để lưu. Xem lại hạn và ưu tiên trước khi xác nhận.',
                  ),
                  const SizedBox(height: 16),
                  if (_removed.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        icon: const Icon(Icons.undo_rounded),
                        label: Text('Hoàn tác bỏ việc (${_removed.length})'),
                        onPressed: _saving ? null : _restore,
                      ),
                    ),
                  if (drafts.isEmpty)
                    NextButton(
                      'Quay lại ghi việc',
                      primary: false,
                      onPressed: () {
                        Navigator.pop(context, false);
                      },
                    ),
                  for (final task in drafts) ...[
                    _DraftCard(
                      task: task,
                      onSelected: _saving
                          ? null
                          : (value) =>
                                setState(() => task.selected = value ?? false),
                      onRemove: _saving ? null : () => _remove(task),
                      onEdit: _saving ? null : () => _edit(task),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_error case final message?) NextError(message),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NextButton(
                    'Xem lời nhắn gốc',
                    primary: false,
                    onPressed: _saving ? null : _showSource,
                  ),
                  const SizedBox(height: 12),
                  NextButton(
                    _saving ? 'Đang lưu…' : 'Lưu $count việc',
                    arrow: true,
                    onPressed: _saving || count == 0 ? null : _save,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DraftCard extends StatelessWidget {
  const _DraftCard({
    required this.task,
    required this.onSelected,
    required this.onEdit,
    required this.onRemove,
  });
  final Task task;
  final ValueChanged<bool?>? onSelected;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => NextCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox(
              width: 36,
              child: Checkbox(
                semanticLabel: 'Chọn ${task.title}',
                activeColor: NextColors.teal,
                value: task.selected,
                onChanged: onSelected,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                task.title,
                style: const TextStyle(
                  color: NextColors.navy,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Chỉnh sửa ${task.title}',
              onPressed: onEdit,
              style: IconButton.styleFrom(
                backgroundColor: NextColors.soft,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const NextIcon('edit'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(child: _DraftDeadline(text: deadlineLabel(context, task))),
            const SizedBox(width: 8),
            NextPill(
              task.selected ? 'Đã chọn' : 'Chưa chọn',
              background: task.selected ? NextColors.teal : NextColors.soft,
              color: task.selected ? Colors.white : NextColors.muted,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            PriorityPill(task.priority),
            const Spacer(),
            TextButton.icon(
              onPressed: onRemove,
              style: TextButton.styleFrom(foregroundColor: NextColors.red),
              icon: const Icon(Icons.remove_circle_outline, size: 18),
              label: const Text('Bỏ việc này'),
            ),
          ],
        ),
        if (task.warning case final warning?) ...[
          const SizedBox(height: 8),
          Text(
            warning,
            style: const TextStyle(color: NextColors.red, fontSize: 12),
          ),
        ],
      ],
    ),
  );
}

class _DraftDeadline extends StatelessWidget {
  const _DraftDeadline({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const NextIcon('calendar', size: 14),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          text,
          style: const TextStyle(
            color: NextColors.muted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );
}

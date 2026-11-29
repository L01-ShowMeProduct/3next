import 'package:flutter/material.dart';

import '../services/capture_api.dart';
import '../widgets/design.dart';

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
    final edited = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      barrierColor: NextColors.navy.withValues(alpha: .40),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _EditDraft(task: task),
    );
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
    final drafts = widget.capture.drafts;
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
                  for (final task in drafts) ...[
                    _DraftCard(
                      task: task,
                      onSelected: _saving
                          ? null
                          : (value) =>
                                setState(() => task.selected = value ?? false),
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
  });
  final Task task;
  final ValueChanged<bool?>? onSelected;
  final VoidCallback? onEdit;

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
        PriorityPill(task.priority),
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

class _EditDraft extends StatefulWidget {
  const _EditDraft({required this.task});
  final Task task;

  @override
  State<_EditDraft> createState() => _EditDraftState();
}

class _EditDraftState extends State<_EditDraft> {
  late final _title = TextEditingController(text: widget.task.title);
  late DateTime? _due = widget.task.due;
  late bool _hasTime = widget.task.hasTime;
  late Priority _priority = widget.task.priority;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final current = _due ?? now;
    final day = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(
        current.year < now.year ? current.year : now.year - 1,
      ),
      lastDate: DateTime(
        current.year > now.year + 10 ? current.year : now.year + 10,
        12,
        31,
      ),
      helpText: 'Chọn ngày hạn',
    );
    if (day == null || !mounted) return;
    setState(
      () => _due = DateTime(
        day.year,
        day.month,
        day.day,
        _hasTime ? current.hour : 23,
        _hasTime ? current.minute : 59,
      ),
    );
  }

  Future<void> _pickTime() async {
    final day = _due;
    if (day == null) return;
    final time = await showTimePicker(
      context: context,
      helpText: 'Chọn giờ hạn',
      initialEntryMode: TimePickerEntryMode.input,
      initialTime: _hasTime
          ? TimeOfDay.fromDateTime(day)
          : const TimeOfDay(hour: 17, minute: 0),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (time == null || !mounted) return;
    setState(() {
      _due = DateTime(day.year, day.month, day.day, time.hour, time.minute);
      _hasTime = true;
    });
  }

  void _save() {
    widget.task
      ..title = _title.text.trim()
      ..due = _due
      ..hasTime = _hasTime
      ..priority = _priority;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final due = _due;
    const fieldStyle = TextStyle(
      color: NextColors.muted,
      fontSize: 12,
      fontWeight: FontWeight.w600,
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          18,
          16,
          18 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Chỉnh sửa việc',
              style: TextStyle(
                color: NextColors.navy,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 20),
            const Text('Tên công việc', style: fieldStyle),
            const SizedBox(height: 8),
            TextField(
              controller: _title,
              maxLength: 1000,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                filled: true,
                fillColor: NextColors.mist,
                counterText: '',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Ngày hạn', style: fieldStyle),
            const SizedBox(height: 8),
            _EditOption(
              label: due == null
                  ? 'Chọn ngày'
                  : '${due.day}/${due.month}/${due.year}',
              icon: 'calendar',
              action: _pickDay,
            ),
            const SizedBox(height: 16),
            const Text('Giờ hạn', style: fieldStyle),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _EditOption(
                    label: _hasTime && due != null
                        ? 'Giờ  ${due.hour.toString().padLeft(2, '0')}'
                        : 'Giờ  —',
                    action: due == null ? null : _pickTime,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _EditOption(
                    label: _hasTime && due != null
                        ? 'Phút  ${due.minute.toString().padLeft(2, '0')}'
                        : 'Phút  —',
                    action: due == null ? null : _pickTime,
                  ),
                ),
              ],
            ),
            if (due != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(() {
                    _due = null;
                    _hasTime = false;
                  }),
                  child: const Text('Xóa hạn'),
                ),
              )
            else
              const SizedBox(height: 16),
            const Text('Ưu tiên', style: fieldStyle),
            Slider(
              value: _priority.index.toDouble(),
              max: 2,
              divisions: 2,
              label: _priority.label,
              activeColor: const Color(0xFF494DB6),
              semanticFormatterCallback: (value) =>
                  Priority.values[value.round()].label,
              onChanged: (value) =>
                  setState(() => _priority = Priority.values[value.round()]),
            ),
            Row(
              children: Priority.values
                  .map(
                    (value) => Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => _priority = value),
                        child: Text(
                          value.label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: NextColors.navy,
                            fontWeight: _priority == value
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: NextButton(
                    'Hủy',
                    primary: false,
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: NextButton(
                    'Lưu thay đổi',
                    arrow: true,
                    onPressed: _title.text.trim().isEmpty ? null : _save,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EditOption extends StatelessWidget {
  const _EditOption({required this.label, required this.action, this.icon});
  final String label;
  final VoidCallback? action;
  final String? icon;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: action,
    style: TextButton.styleFrom(
      minimumSize: const Size.fromHeight(48),
      foregroundColor: NextColors.navy,
      backgroundColor: icon == null ? NextColors.soft : NextColors.mist,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    child: Row(
      children: [
        if (icon case final name?) ...[
          NextIcon(name, size: 14),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            label,
            textAlign: icon == null ? TextAlign.center : TextAlign.start,
          ),
        ),
      ],
    ),
  );
}

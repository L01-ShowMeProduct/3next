import 'package:flutter/material.dart';

import '../services/capture_api.dart';
import '../widgets/design.dart';

Future<bool?> showTaskEditor(BuildContext context, Task task) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    barrierColor: NextColors.navy.withValues(alpha: .40),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _TaskEditor(task: task),
  );
}

class _TaskEditor extends StatefulWidget {
  const _TaskEditor({required this.task});
  final Task task;

  @override
  State<_TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends State<_TaskEditor> {
  late final _title = TextEditingController(text: widget.task.title);
  late DateTime? _due = widget.task.displayDue;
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
      ..due = _due == null || _hasTime
          ? _due
          : DateTime.utc(_due!.year, _due!.month, _due!.day, 16, 59).toLocal()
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
              maxLines: 3,
              minLines: 1,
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
            _EditOption(
              label: _hasTime && due != null
                  ? '${due.hour.toString().padLeft(2, '0')}:${due.minute.toString().padLeft(2, '0')}'
                  : due == null
                  ? 'Chọn ngày trước'
                  : 'Chọn giờ',
              action: due == null ? null : _pickTime,
            ),
            if (due != null)
              Wrap(
                children: [
                  if (_hasTime)
                    TextButton(
                      onPressed: () => setState(() {
                        _due = DateTime(due.year, due.month, due.day, 23, 59);
                        _hasTime = false;
                      }),
                      child: const Text('Chỉ giữ ngày'),
                    ),
                  TextButton(
                    onPressed: () => setState(() {
                      _due = null;
                      _hasTime = false;
                    }),
                    child: const Text('Xóa hạn'),
                  ),
                ],
              ),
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
        ] else
          const Icon(Icons.schedule_rounded, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
        const Icon(Icons.expand_more_rounded, size: 20),
      ],
    ),
  );
}

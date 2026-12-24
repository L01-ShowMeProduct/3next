import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/capture_api.dart';
import '../services/offline_store.dart';
import '../widgets/design.dart';
import 'review_capture.dart';
import 'tasks_screen.dart';

class QuickCaptureFlow extends StatefulWidget {
  const QuickCaptureFlow({super.key, required this.api});

  final CaptureApi api;

  @override
  State<QuickCaptureFlow> createState() => _QuickCaptureFlowState();
}

class _QuickCaptureFlowState extends State<QuickCaptureFlow> {
  static const _sample =
      'Hôm nay trước 18h gửi slide cho nhóm. Ngày mai lúc 9h họp nhóm. Ngày kia nộp báo cáo. Mua bút khi rảnh, không gấp.';
  static const _speech = MethodChannel('3next/speech');

  final _input = TextEditingController();
  final _field = FocusNode();
  Capture? _pending;
  String? _pendingText;
  String? _error;
  bool _busy = false;
  bool _listening = false;
  bool _fromVoice = false;
  List<PendingNote> _notes = const [];

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  Future<void> _loadNotes() async {
    final notes = await OfflineStore.instance.pendingNotes();
    if (mounted) setState(() => _notes = notes);
  }

  /// Đưa ghi chú đã lưu khi mất mạng trở lại ô nhập để tách việc.
  Future<void> _reuse(PendingNote note) async {
    await OfflineStore.instance.removeNote(note);
    if (!mounted) return;
    setState(() {
      _input.text = note.text;
      _fromVoice = note.fromVoice;
      _error = null;
    });
    await _loadNotes();
  }

  @override
  void dispose() {
    _input.dispose();
    _field.dispose();
    super.dispose();
  }

  Future<void> _openTasks({bool reminders = false}) async {
    _field.unfocus();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        // Keep task actions on this route: Undo must not outlive TasksScreen.
        builder: (_) => ScaffoldMessenger(
          child: TasksScreen(api: widget.api, reminders: reminders),
        ),
      ),
    );
  }

  Future<void> _listen() async {
    if (_busy || _listening) return;
    _field.unfocus();
    setState(() {
      _listening = true;
      _error = null;
    });
    try {
      final text = await _speech.invokeMethod<String>('recognize');
      if (!mounted || text == null || text.trim().isEmpty) return;
      setState(() {
        _input.text = text.trim();
        _fromVoice = true;
      });
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _error = error.message ?? 'Không nhận dạng được giọng nói.',
        );
      }
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => _error = 'Thiết bị này chưa hỗ trợ nhập bằng giọng nói.',
        );
      }
    } finally {
      if (mounted) setState(() => _listening = false);
    }
  }

  Future<void> _extract() async {
    final text = _input.text.trim();
    if (_busy || _listening || text.isEmpty) return;
    _field.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_pending != null && _pendingText != text) {
        try {
          await widget.api.discard(_pending!.id);
        } on ApiException catch (error) {
          if (error.status != 404) rethrow;
        }
        _pending = null;
      }
      var capture = _pending;
      if (capture != null) {
        try {
          final latest = await widget.api.getCapture(capture.id);
          if (capture.status != 'review' || latest.status != 'review') {
            capture = latest;
          }
        } on ApiException catch (error) {
          if (error.status != 404) rethrow;
          capture = null;
        }
      }
      capture ??= await widget.api.create(text, fromVoice: _fromVoice);
      _pending = capture;
      _pendingText = text;
      if (capture.status != 'review') {
        capture = await widget.api.parse(capture.id);
      }
      _pending = capture;
      if (!mounted) return;
      if (capture.drafts.isEmpty) {
        setState(
          () =>
              _error = 'Chưa tìm thấy việc. Hãy ghi rõ hành động rồi thử lại.',
        );
        return;
      }
      final review = capture;
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => ReviewCapture(
            api: widget.api,
            capture: review,
            source: text,
            openTasks: () => _openTasks(),
            openReminders: () => _openTasks(reminders: true),
          ),
        ),
      );
      if (saved == true && mounted) {
        _pending = null;
        _pendingText = null;
        _input.clear();
        _fromVoice = false;
        await _openTasks();
      }
    } catch (error) {
      if (_pending == null && isOffline(error)) {
        await OfflineStore.instance.queueNote(text, fromVoice: _fromVoice);
        await _loadNotes();
        if (mounted) {
          setState(() {
            _input.clear();
            _fromVoice = false;
            _error = 'Chưa có mạng. Đã lưu ghi chú trên máy, khi có mạng hãy bấm Dùng lại rồi Tách công việc.';
          });
        }
      } else if (mounted) {
        setState(() => _error = requestError(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _fillSample() {
    _field.unfocus();
    setState(() {
      _input.text = _sample;
      _fromVoice = false;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isEmpty = _input.text.trim().isEmpty;
    final locked = _busy || _listening;
    return NextScaffold(
      showingTasks: false,
      onCapture: null,
      onTasks: locked ? null : () => _openTasks(),
      onReminders: locked ? null : () => _openTasks(reminders: true),
      body: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const NextHeading(
                    'Ghi nhanh, nhẹ đầu hơn.',
                    'Cứ ghi những gì bạn đang nghĩ. Mình sẽ giúp bạn tách thành từng việc.',
                  ),
                  const SizedBox(height: 24),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: NextColors.soft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Row(
                        children: [
                          _InputOption(
                            label: 'Nhập văn bản',
                            icon: 'keyboard',
                            selected: !_fromVoice,
                            onTap: locked
                                ? null
                                : () {
                                    setState(() => _fromVoice = false);
                                    _field.requestFocus();
                                  },
                          ),
                          const SizedBox(width: 4),
                          _InputOption(
                            label: _listening ? 'Đang nghe…' : 'Giọng nói',
                            icon: 'mic',
                            selected: _fromVoice,
                            onTap: locked ? null : _listen,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  NextCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Bạn cần làm gì?',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            color: NextColors.navy,
                          ),
                        ),
                        TextField(
                          controller: _input,
                          focusNode: _field,
                          enabled: !locked,
                          minLines: 1,
                          maxLines: 7,
                          maxLength: 12000,
                          style: const TextStyle(
                            color: NextColors.navy,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            height: 1.55,
                          ),
                          onChanged: (_) => setState(() => _error = null),
                          decoration: const InputDecoration(
                            hintText: 'Nhập hoặc nói để tạo việc mới',
                            hintStyle: TextStyle(
                              color: NextColors.muted,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                            border: InputBorder.none,
                            constraints: BoxConstraints(minHeight: 48),
                            counterText: '',
                            contentPadding: EdgeInsets.symmetric(vertical: 12),
                            isDense: true,
                          ),
                        ),
                        if (!isEmpty)
                          const Text(
                            'Có thể ghi nhiều việc trong một lần.',
                            style: TextStyle(
                              fontSize: 12,
                              color: NextColors.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: NextIcon('hint', size: 17),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Thêm mốc thời gian như “chiều nay”, “8 giờ sáng mai” để dễ kiểm tra hơn.',
                          style: TextStyle(
                            color: NextColors.muted,
                            fontSize: 12,
                            height: 1.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_notes.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    NextCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_notes.length} ghi chú đang chờ tách việc',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: NextColors.navy,
                            ),
                          ),
                          for (final note in _notes) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    note.text,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: NextColors.muted,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: locked ? null : () => _reuse(note),
                                  child: const Text('Dùng lại'),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (_error case final message?) ...[
                    const SizedBox(height: 16),
                    NextError(message),
                  ],
                ],
              ),
            ),
          ),
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_busy) const LinearProgressIndicator(),
                  if (_busy) const SizedBox(height: 8),
                  NextButton(
                    _busy ? 'Đang tách công việc…' : 'Tách công việc',
                    arrow: true,
                    onPressed: locked || isEmpty ? null : _extract,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Bạn sẽ xem và sửa trước khi lưu.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: NextColors.muted, fontSize: 12),
                  ),
                  if (isEmpty && !locked) ...[
                    const SizedBox(height: 12),
                    NextButton(
                      'Thử với một câu ví dụ',
                      primary: false,
                      onPressed: _fillSample,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InputOption extends StatelessWidget {
  const _InputOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final String icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? NextColors.blue : NextColors.muted;
    return Expanded(
      child: Semantics(
        selected: selected,
        child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            foregroundColor: color,
            backgroundColor: Colors.white,
            minimumSize: const Size.fromHeight(44),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              NextIcon(icon, size: 17, color: color),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

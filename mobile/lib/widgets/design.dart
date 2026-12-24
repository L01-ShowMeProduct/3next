import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../services/capture_api.dart';

abstract final class NextColors {
  static const blue = Color(0xFF2563EB);
  static const navy = Color(0xFF152F57);
  static const muted = Color(0xFF60738D);
  static const mist = Color(0xFFF4F8FF);
  static const soft = Color(0xFFE8F1FC);
  static const border = Color(0xFF8BAADD);
  static const teal = Color(0xFF168075);
  static const red = Color(0xFFAB3131);
}

class NextIcon extends StatelessWidget {
  const NextIcon(this.name, {super.key, this.size = 20, this.color});

  final String name;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/figma/$name.svg',
    width: size,
    height: size,
    excludeFromSemantics: true,
    colorFilter: color == null
        ? null
        : ColorFilter.mode(color!, BlendMode.srcIn),
  );
}

class NextScaffold extends StatelessWidget {
  const NextScaffold({
    super.key,
    required this.body,
    required this.showingTasks,
    required this.onCapture,
    required this.onTasks,
    required this.onReminders,
    this.headerAction,
  });

  final Widget body;
  final bool showingTasks;
  final VoidCallback? onCapture;
  final VoidCallback? onTasks;
  final VoidCallback? onReminders;
  final Widget? headerAction;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: Scaffold(
      backgroundColor: NextColors.mist,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: SizedBox(
                height: 56,
                child: Row(
                  children: [
                    const SizedBox(width: 16),
                    ClipRect(
                      child: SizedBox(
                        width: 48,
                        height: 33,
                        child: Stack(
                          children: [
                            Positioned(
                              left: -15,
                              top: -22.5,
                              width: 78,
                              height: 78,
                              child: Image.asset(
                                'assets/figma/logo.png',
                                fit: BoxFit.fill,
                                cacheWidth: 240,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Expanded(
                      child: Text(
                        '3Next',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF172132),
                        ),
                      ),
                    ),
                    if (headerAction != null) headerAction!,
                    IconButton(
                      tooltip: 'Nhắc việc',
                      onPressed: onReminders,
                      icon: const NextIcon('bell'),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ExcludeSemantics(
                    child: SvgPicture.asset(
                      'assets/figma/waves.svg',
                      width: 412,
                      height: 728,
                      fit: BoxFit.fill,
                    ),
                  ),
                  body,
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: ColoredBox(
        color: Colors.white,
        child: SafeArea(
          top: false,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: NextColors.border, width: 2),
            ),
            child: Row(
              children: [
                _BottomItem(
                  icon: 'capture',
                  label: 'GHI LẠI',
                  selected: !showingTasks,
                  action: onCapture,
                ),
                _BottomItem(
                  icon: 'tasks',
                  label: 'VIỆC CỦA TÔI',
                  selected: showingTasks,
                  action: onTasks,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _BottomItem extends StatelessWidget {
  const _BottomItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.action,
  });

  final String icon;
  final String label;
  final bool selected;
  final VoidCallback? action;

  @override
  Widget build(BuildContext context) {
    final color = selected ? NextColors.blue : NextColors.muted;
    return Expanded(
      child: Semantics(
        selected: selected,
        child: InkWell(
          onTap: action,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? NextColors.soft : Colors.transparent,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: NextIcon(icon, color: color),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: color,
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

class NextHeading extends StatelessWidget {
  const NextHeading(
    this.title,
    this.description, {
    super.key,
    this.large = true,
  });
  final String title;
  final String description;
  final bool large;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        header: true,
        child: Text(
          title,
          style: TextStyle(
            color: NextColors.navy,
            fontSize: large ? 28 : 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -.6,
            height: 1.2,
          ),
        ),
      ),
      SizedBox(height: large ? 12 : 5),
      Text(
        description,
        style: const TextStyle(
          color: NextColors.muted,
          fontSize: 14,
          height: 1.5,
        ),
      ),
    ],
  );
}

class NextButton extends StatelessWidget {
  const NextButton(
    this.label, {
    super.key,
    this.onPressed,
    this.primary = true,
    this.arrow = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final bool arrow;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null;
    final foreground = disabled
        ? NextColors.muted
        : primary
        ? Colors.white
        : NextColors.blue;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: disabled ? const Color(0xFFE2E8F0) : const Color(0xFFDBEAFE),
        gradient: primary && !disabled
            ? const LinearGradient(colors: [NextColors.blue, NextColors.navy])
            : null,
        border: primary && !disabled
            ? null
            : Border.all(color: foreground, width: 2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: foreground,
          disabledForegroundColor: foreground,
          minimumSize: const Size.fromHeight(48),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: Row(
          children: [
            if (arrow) NextIcon('arrow', size: 18, color: foreground),
            Expanded(child: Text(label, textAlign: TextAlign.center)),
            if (arrow) const SizedBox(width: 18),
          ],
        ),
      ),
    );
  }
}

class NextCard extends StatelessWidget {
  const NextCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFFFEFEFF),
      border: Border.all(color: NextColors.border, width: 2),
      borderRadius: BorderRadius.circular(16),
      boxShadow: const [
        BoxShadow(
          color: Color(0x14152F57),
          blurRadius: 7,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Padding(padding: padding, child: child),
  );
}

class NextPill extends StatelessWidget {
  const NextPill(
    this.label, {
    super.key,
    this.background = NextColors.soft,
    this.color = NextColors.muted,
  });
  final String label;
  final Color background;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Text(
      label,
      style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );
}

class PriorityPill extends StatelessWidget {
  const PriorityPill(this.priority, {super.key});
  final Priority priority;

  @override
  Widget build(BuildContext context) => NextPill(
    priority.label,
    color: switch (priority) {
      Priority.high => NextColors.red,
      Priority.medium => NextColors.blue,
      Priority.low => NextColors.teal,
    },
    background: priority == Priority.high
        ? const Color(0xFFFEE2E2)
        : NextColors.soft,
  );
}

String deadlineLabel(BuildContext context, Task task) {
  final due = task.displayDue;
  if (due == null) return 'Chưa có hạn';
  final now = DateTime.now();
  final day = DateTime(due.year, due.month, due.day);
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  final afterTomorrow = DateTime(now.year, now.month, now.day + 2);
  final date = day == today
      ? 'Hôm nay'
      : day == tomorrow
      ? 'Ngày mai'
      : day == afterTomorrow
      ? 'Ngày kia'
      : '${due.day}/${due.month}/${due.year}';
  if (!task.hasTime) return '$date · Không đặt giờ';
  final time = MaterialLocalizations.of(
    context,
  ).formatTimeOfDay(TimeOfDay.fromDateTime(due), alwaysUse24HourFormat: true);
  return '$date · $time';
}

class NextError extends StatelessWidget {
  const NextError(this.message, {super.key, this.retry});
  final String message;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) => NextCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(message, style: const TextStyle(color: NextColors.red)),
        if (retry != null)
          TextButton(onPressed: retry, child: const Text('Thử lại')),
      ],
    ),
  );
}

import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';

import '../services/capture_api.dart';
import '../widgets/design.dart';

DateTime? taskDay(Task task) {
  final due = task.displayDue;
  if (due == null) return null;
  return DateTime.utc(due.year, due.month, due.day);
}

class TaskCalendar extends StatelessWidget {
  const TaskCalendar({
    super.key,
    required this.tasks,
    required this.selected,
    required this.onSelect,
  });
  final List<Task> tasks;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final counts = <DateTime, int>{};
    var overdue = 0;
    var undated = 0;
    final now = DateTime.now();
    for (final task in tasks) {
      if (task.isDone) continue;
      final day = taskDay(task);
      if (day == null) {
        undated++;
        continue;
      }
      counts[day] = (counts[day] ?? 0) + 1;
      if (task.due!.isBefore(now)) overdue++;
    }
    return NextCard(
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          TableCalendar<Task>(
            firstDay: DateTime.utc(1900),
            lastDay: DateTime.utc(9999, 12, 31),
            focusedDay: selected.year == 1 ? today : selected,
            selectedDayPredicate: (day) => isSameDay(day, selected),
            startingDayOfWeek: StartingDayOfWeek.monday,
            availableGestures: AvailableGestures.horizontalSwipe,
            rowHeight: 52,
            daysOfWeekHeight: 28,
            headerStyle: const HeaderStyle(
              formatButtonVisible: false,
              titleCentered: true,
            ),
            calendarStyle: CalendarStyle(
              outsideDaysVisible: false,
              cellMargin: EdgeInsets.fromLTRB(4, 2, 4, 13),
              selectedDecoration: BoxDecoration(
                color: NextColors.blue,
                borderRadius: BorderRadius.circular(12),
              ),
              todayDecoration: BoxDecoration(
                color: NextColors.soft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: NextColors.border),
              ),
              todayTextStyle: TextStyle(
                color: NextColors.blue,
                fontWeight: FontWeight.bold,
              ),
            ),
            calendarBuilders: CalendarBuilders(
              headerTitleBuilder: (_, day) => Text(
                'Tháng ${day.month} / ${day.year}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: NextColors.navy,
                ),
              ),
              dowBuilder: (_, day) => Center(
                child: Text(
                  day.weekday == 7 ? 'CN' : 'T${day.weekday + 1}',
                  style: const TextStyle(color: NextColors.muted, fontSize: 12),
                ),
              ),
              markerBuilder: (_, day, events) {
                final count =
                    counts[DateTime.utc(day.year, day.month, day.day)];
                if (count == null) return null;
                return Positioned(
                  bottom: 0,
                  child: Semantics(
                    label: '$count việc chưa xong',
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        color: NextColors.teal,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        count > 99 ? '99+' : '$count',
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            onDaySelected: (day, _) => onSelect(day),
            onPageChanged: (day) =>
                onSelect(DateTime.utc(day.year, day.month, 1)),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                onPressed: () => onSelect(today),
                child: const Text('Hôm nay'),
              ),
              TextButton(
                onPressed: () => onSelect(undatedDay),
                child: Text('Chưa có hạn ($undated)'),
              ),
              TextButton(
                onPressed: () => onSelect(overdueDay),
                child: Text(
                  'Quá hạn ($overdue)',
                  style: const TextStyle(color: NextColors.red),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

final undatedDay = DateTime.utc(1, 2);
final overdueDay = DateTime.utc(1);

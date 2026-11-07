import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/planner_item.dart';
import 'package:openreads/ui/planner_screen/widgets/planner_item_card.dart';

class PlannerCalendarView extends StatefulWidget {
  final List<PlannerItem> plannedItems;
  final Function(DateTime selectedDate) onAddForDate;
  final Function(PlannerItem item) onEditItem;
  final Function(PlannerItem item) onDeleteItem;
  final Function(PlannerItem item) onMoveToWishlist;
  final Function(PlannerItem item) onMarkFinished;

  const PlannerCalendarView({
    super.key,
    required this.plannedItems,
    required this.onAddForDate,
    required this.onEditItem,
    required this.onDeleteItem,
    required this.onMoveToWishlist,
    required this.onMarkFinished,
  });

  @override
  State<PlannerCalendarView> createState() => _PlannerCalendarViewState();
}

class _PlannerCalendarViewState extends State<PlannerCalendarView> {
  late DateTime _currentMonth;
  late DateTime _selectedDate;

  final List<Color> _spanColors = [
    Colors.blue.shade400,
    Colors.green.shade500,
    Colors.deepOrange.shade400,
    Colors.purple.shade400,
    Colors.teal.shade400,
    Colors.amber.shade700,
  ];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _currentMonth = DateTime(now.year, now.month, 1);
    _selectedDate = DateTime(now.year, now.month, now.day);
  }

  void _prevMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month - 1, 1);
    });
  }

  void _nextMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + 1, 1);
    });
  }

  List<PlannerItem> _getItemsForDay(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    return widget.plannedItems.where((item) {
      if (item.plannedStartDate == null || item.plannedEndDate == null) return false;
      final start = DateTime(item.plannedStartDate!.year, item.plannedStartDate!.month, item.plannedStartDate!.day);
      final end = DateTime(item.plannedEndDate!.year, item.plannedEndDate!.month, item.plannedEndDate!.day);
      return !d.isBefore(start) && !d.isAfter(end);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final monthFormat = DateFormat('MMMM yyyy');
    final selectedDayItems = _getItemsForDay(_selectedDate);

    final daysInMonth = DateTime(_currentMonth.year, _currentMonth.month + 1, 0).day;
    final firstWeekday = DateTime(_currentMonth.year, _currentMonth.month, 1).weekday % 7; // 0 = Sunday

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final weekDayNames = ['D', 'S', 'T', 'Q', 'Q', 'S', 'S'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Month navigation header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: _prevMonth,
              ),
              Text(
                monthFormat.format(_currentMonth).toUpperCase(),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, letterSpacing: 0.5),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: _nextMonth,
              ),
            ],
          ),
        ),

        // Weekday header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: weekDayNames
                .map((day) => Expanded(
                      child: Center(
                        child: Text(
                          day,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: theme.textTheme.bodySmall?.color?.withOpacity(0.6),
                          ),
                        ),
                      ),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 6),

        // Calendar grid
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 42,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: 1.15,
            ),
            itemBuilder: (context, index) {
              final dayOffset = index - firstWeekday;
              if (dayOffset < 0 || dayOffset >= daysInMonth) {
                return const SizedBox();
              }

              final dayNum = dayOffset + 1;
              final dayDate = DateTime(_currentMonth.year, _currentMonth.month, dayNum);
              final isToday = dayDate.isAtSameMomentAs(today);
              final isSelected = dayDate.isAtSameMomentAs(_selectedDate);
              final itemsOnDay = _getItemsForDay(dayDate);

              return InkWell(
                onTap: () {
                  setState(() {
                    _selectedDate = dayDate;
                  });
                },
                borderRadius: BorderRadius.circular(cornerRadius / 2),
                child: Container(
                  margin: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? theme.colorScheme.primary.withOpacity(0.2)
                        : (isToday ? theme.colorScheme.primaryContainer.withOpacity(0.2) : null),
                    borderRadius: BorderRadius.circular(cornerRadius / 2),
                    border: Border.all(
                      color: isSelected
                          ? theme.colorScheme.primary
                          : (isToday ? theme.colorScheme.primary.withOpacity(0.6) : Colors.transparent),
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      const SizedBox(height: 3),
                      Text(
                        '$dayNum',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isToday || isSelected ? FontWeight.bold : FontWeight.normal,
                          color: isSelected
                              ? theme.colorScheme.primary
                              : (isToday ? theme.colorScheme.primary : null),
                        ),
                      ),
                      const Spacer(),
                      if (itemsOnDay.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: itemsOnDay.take(3).map((item) {
                              final color = _spanColors[(item.id ?? 0) % _spanColors.length];
                              return Container(
                                width: 5,
                                height: 5,
                                margin: const EdgeInsets.symmetric(horizontal: 1),
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 10),
        Divider(color: dividerColor, height: 1),

        // Day details and action
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Planos em ${dateFormat.format(_selectedDate)} (${selectedDayItems.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              TextButton.icon(
                onPressed: () => widget.onAddForDate(_selectedDate),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Planejar', style: TextStyle(fontSize: 13)),
              ),
            ],
          ),
        ),

        // Scheduled books for selected day
        if (selectedDayItems.isEmpty)
          Padding(
            padding: const EdgeInsets.all(28),
            child: Center(
              child: Text(
                'Nenhum livro planejado para este dia.',
                style: TextStyle(
                  fontSize: 13,
                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                ),
              ),
            ),
          )
        else
          ...selectedDayItems.map((item) => PlannerItemCard(
                item: item,
                onEdit: () => widget.onEditItem(item),
                onDelete: () => widget.onDeleteItem(item),
                onMoveToWishlist: () => widget.onMoveToWishlist(item),
                onMarkFinished: () => widget.onMarkFinished(item),
              )),
      ],
    );
  }
}

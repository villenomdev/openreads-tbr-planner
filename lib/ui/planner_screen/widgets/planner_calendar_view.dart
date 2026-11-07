import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/planner_item.dart';
import 'package:openreads/ui/planner_screen/widgets/planner_item_card.dart';

class PlannerCalendarView extends StatefulWidget {
  final List<PlannerItem> plannedItems;
  final List<PlannerItem> finishedItems;
  final Function(DateTime selectedDate)? onAddForDate;
  final Function(PlannerItem item)? onEditItem;
  final Function(PlannerItem item)? onDeleteItem;
  final Function(PlannerItem item)? onMoveToWishlist;
  final Function(PlannerItem item)? onMarkFinished;

  const PlannerCalendarView({
    super.key,
    required this.plannedItems,
    this.finishedItems = const [],
    this.onAddForDate,
    this.onEditItem,
    this.onDeleteItem,
    this.onMoveToWishlist,
    this.onMarkFinished,
  });

  @override
  State<PlannerCalendarView> createState() => _PlannerCalendarViewState();
}

class _PlannerCalendarViewState extends State<PlannerCalendarView> {
  late DateTime _currentMonth;
  late DateTime _selectedDate;

  final List<Color> _spanColors = [
    const Color(0xFF1976D2), // Blue
    const Color(0xFF2E7D32), // Green
    const Color(0xFFD84315), // Deep Orange
    const Color(0xFF6A1B9A), // Purple
    const Color(0xFF00838F), // Teal
    const Color(0xFFC2185B), // Pink
    const Color(0xFFF57F17), // Amber Dark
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
    final allItems = [...widget.plannedItems, ...widget.finishedItems];
    return allItems.where((item) {
      if (item.plannedStartDate == null) return false;
      final start = DateTime(
        item.plannedStartDate!.year,
        item.plannedStartDate!.month,
        item.plannedStartDate!.day,
      );
      final end = item.plannedEndDate != null
          ? DateTime(
              item.plannedEndDate!.year,
              item.plannedEndDate!.month,
              item.plannedEndDate!.day,
            )
          : start;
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

    final weekDayNames = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];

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
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: weekDayNames
                .map((day) => Expanded(
                      child: Center(
                        child: Text(
                          day,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                            color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                          ),
                        ),
                      ),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 6),

        // Calendar grid: blocks with book titles!
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 42,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: 0.62,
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
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  margin: const EdgeInsets.all(1.5),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? theme.colorScheme.primary.withOpacity(0.14)
                        : (isToday
                            ? theme.colorScheme.primaryContainer.withOpacity(0.2)
                            : theme.colorScheme.surfaceVariant.withOpacity(0.22)),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isSelected
                          ? theme.colorScheme.primary
                          : (isToday
                              ? theme.colorScheme.primary.withOpacity(0.6)
                              : dividerColor.withOpacity(0.7)),
                      width: isSelected ? 1.8 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header of block: Day number
                      Padding(
                        padding: const EdgeInsets.only(top: 3, left: 3, right: 3),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: isToday
                                  ? const EdgeInsets.symmetric(horizontal: 4, vertical: 1)
                                  : EdgeInsets.zero,
                              decoration: isToday
                                  ? BoxDecoration(
                                      color: theme.colorScheme.primary,
                                      borderRadius: BorderRadius.circular(4),
                                    )
                                  : null,
                              child: Text(
                                '$dayNum',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: isToday || isSelected ? FontWeight.bold : FontWeight.w600,
                                  color: isToday
                                      ? Colors.white
                                      : (isSelected ? theme.colorScheme.primary : null),
                                ),
                              ),
                            ),
                            if (itemsOnDay.isNotEmpty)
                              Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? theme.colorScheme.primary
                                      : theme.colorScheme.primary.withOpacity(0.7),
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 2),

                      // Block Content: Titles of books planned for this day
                      Expanded(
                        child: itemsOnDay.isEmpty
                            ? const SizedBox()
                            : Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    ...itemsOnDay.take(2).map((item) {
                                      final color = _spanColors[(item.id ?? item.title.hashCode) % _spanColors.length];
                                      return Container(
                                        margin: const EdgeInsets.only(bottom: 2),
                                        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1.5),
                                        decoration: BoxDecoration(
                                          color: color.withOpacity(0.9),
                                          borderRadius: BorderRadius.circular(3),
                                        ),
                                        child: Text(
                                          item.status == 'finished' ? '✓ ${item.title}' : item.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                            height: 1.1,
                                          ),
                                        ),
                                      );
                                    }),
                                    if (itemsOnDay.length > 2)
                                      Padding(
                                        padding: const EdgeInsets.only(left: 2),
                                        child: Text(
                                          '+${itemsOnDay.length - 2} mais',
                                          style: TextStyle(
                                            fontSize: 8,
                                            fontWeight: FontWeight.bold,
                                            color: theme.colorScheme.primary,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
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
              if (widget.onAddForDate != null)
                TextButton.icon(
                  onPressed: () => widget.onAddForDate!(_selectedDate),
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
                onEdit: widget.onEditItem != null ? () => widget.onEditItem!(item) : () {},
                onDelete: widget.onDeleteItem != null ? () => widget.onDeleteItem!(item) : () {},
                onMoveToWishlist: widget.onMoveToWishlist != null ? () => widget.onMoveToWishlist!(item) : null,
                onMarkFinished: widget.onMarkFinished != null ? () => widget.onMarkFinished!(item) : null,
              )),
      ],
    );
  }
}

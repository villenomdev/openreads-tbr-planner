import 'dart:io';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/planner_item.dart';

class PlannerItemCard extends StatelessWidget {
  final PlannerItem item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onPlan;
  final VoidCallback? onMoveToWishlist;
  final VoidCallback? onMarkFinished;

  const PlannerItemCard({
    super.key,
    required this.item,
    required this.onEdit,
    required this.onDelete,
    this.onPlan,
    this.onMoveToWishlist,
    this.onMarkFinished,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isOverdue = item.isOverdue;
    final isToday = item.isTodayActive;

    Color? cardColor;
    if (isOverdue) {
      cardColor = theme.colorScheme.errorContainer.withOpacity(0.2);
    } else if (isToday) {
      cardColor = theme.colorScheme.primaryContainer.withOpacity(0.2);
    }

    File? coverFile;
    if (item.bookId != null) {
      for (final ext in ['.jpg', '.jpeg', '.png', '.webp']) {
        final f = File('${appDocumentsDirectory.path}/${item.bookId}$ext');
        if (f.existsSync()) {
          coverFile = f;
          break;
        }
      }
    }
    final hasCover = coverFile != null && coverFile.existsSync();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      child: Card(
        color: cardColor,
        shadowColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: isToday
                ? theme.colorScheme.primary.withOpacity(0.6)
                : isOverdue
                    ? theme.colorScheme.error.withOpacity(0.6)
                    : dividerColor,
            width: isToday || isOverdue ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(cornerRadius),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(cornerRadius),
          child: InkWell(
            onTap: onEdit,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasCover)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: SizedBox(
                        width: 65,
                        height: 65 * 1.5,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: Image.file(
                            coverFile,
                            width: 65,
                            height: 65 * 1.5,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                item.title,
                                softWrap: true,
                                overflow: TextOverflow.clip,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 28,
                              height: 28,
                              child: PopupMenuButton<String>(
                                padding: EdgeInsets.zero,
                                icon: Icon(
                                  Icons.more_vert,
                                  size: 20,
                                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                                ),
                                onSelected: (val) {
                                  switch (val) {
                                    case 'edit':
                                      onEdit();
                                      break;
                                    case 'plan':
                                      onPlan?.call();
                                      break;
                                    case 'wishlist':
                                      onMoveToWishlist?.call();
                                      break;
                                    case 'finish':
                                      onMarkFinished?.call();
                                      break;
                                    case 'delete':
                                      onDelete();
                                      break;
                                  }
                                },
                                itemBuilder: (context) => [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Row(
                                      children: [
                                        const Icon(Icons.edit_outlined, size: 18),
                                        const SizedBox(width: 10),
                                        Text('tbr_edit'.tr()),
                                      ],
                                    ),
                                  ),
                                  if (onPlan != null)
                                    PopupMenuItem(
                                      value: 'plan',
                                      child: Row(
                                        children: [
                                          const Icon(Icons.calendar_month_outlined, size: 18),
                                          const SizedBox(width: 10),
                                          Text('tbr_plan_dates'.tr()),
                                        ],
                                      ),
                                    ),
                                  if (onMoveToWishlist != null)
                                    PopupMenuItem(
                                      value: 'wishlist',
                                      child: Row(
                                        children: [
                                          const Icon(Icons.bookmark_outline, size: 18),
                                          const SizedBox(width: 10),
                                          Text('tbr_move_to_wishlist'.tr()),
                                        ],
                                      ),
                                    ),
                                  if (onMarkFinished != null)
                                    PopupMenuItem(
                                      value: 'finish',
                                      child: Row(
                                        children: [
                                          const Icon(Icons.check_circle_outline, size: 18),
                                          const SizedBox(width: 10),
                                          Text('tbr_move_to_finished'.tr()),
                                        ],
                                      ),
                                    ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Row(
                                      children: [
                                        const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                                        const SizedBox(width: 10),
                                        Text('tbr_delete'.tr(), style: const TextStyle(color: Colors.red)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (item.author != null && item.author!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            item.author!,
                            softWrap: true,
                            overflow: TextOverflow.clip,
                            style: TextStyle(
                              fontSize: 14,
                              color: theme.colorScheme.onSurface.withOpacity(0.8),
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        if (item.plannedStartDate != null || (item.totalPages != null && item.totalPages! > 0)) ...[
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (item.plannedStartDate != null && item.plannedEndDate != null)
                                Text(
                                  '${dateFormat.format(item.plannedStartDate!)} - ${dateFormat.format(item.plannedEndDate!)} (${item.durationDays}d)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: theme.colorScheme.onSurface.withOpacity(0.7),
                                  ),
                                ),
                              if (item.dailyPages != null && item.dailyPages! > 0) ...[
                                if (item.plannedStartDate != null)
                                  Text(
                                    ' • ',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: theme.colorScheme.onSurface.withOpacity(0.4),
                                    ),
                                  ),
                                Text(
                                  'tbr_pages_per_day'.tr(namedArgs: {'pages': item.dailyPages.toString()}),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: theme.colorScheme.onSurface.withOpacity(0.7),
                                  ),
                                ),
                              ],
                              if (item.totalPages != null && item.totalPages! > 0)
                                Text(
                                  'tbr_total_pages_value'.tr(namedArgs: {'pages': item.totalPages.toString()}),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: theme.colorScheme.onSurface.withOpacity(0.5),
                                  ),
                                ),
                            ],
                          ),
                        ],
                        if (isToday || isOverdue || item.priority > 0) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              if (isToday)
                                Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.primary.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(cornerRadius / 2),
                                    border: Border.all(
                                      color: theme.colorScheme.primary,
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    'tbr_reading_today'.tr(),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                ),
                              if (isOverdue)
                                Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.error.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(cornerRadius / 2),
                                    border: Border.all(
                                      color: theme.colorScheme.error,
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    'tbr_overdue'.tr(),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.error,
                                    ),
                                  ),
                                ),
                              if (item.priority > 0)
                                Text(
                                  'tbr_priority_value'.tr(namedArgs: {'priority': item.priority.toString()}),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                                  ),
                                ),
                            ],
                          ),
                        ],
                        if (item.tags != null && item.tags!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: item.tags!
                                .split(item.tags!.contains('|||||') ? '|||||' : ',')
                                .map((t) => t.trim())
                                .where((t) => t.isNotEmpty)
                                .map(
                                  (tag) => FilterChip(
                                    backgroundColor: theme.colorScheme.secondary,
                                    padding: const EdgeInsets.all(4),
                                    side: BorderSide(color: dividerColor, width: 1),
                                    label: Text(
                                      tag,
                                      style: TextStyle(
                                        color: theme.colorScheme.onSecondary,
                                        fontSize: 11,
                                      ),
                                    ),
                                    onSelected: (_) {},
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

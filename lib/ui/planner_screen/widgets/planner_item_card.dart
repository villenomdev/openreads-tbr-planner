import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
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
    final dateFormat = DateFormat('dd/MM/yyyy');

    final isOverdue = item.isOverdue;
    final isToday = item.isTodayActive;

    Color? cardColor;
    if (isOverdue) {
      cardColor = theme.colorScheme.errorContainer.withOpacity(0.35);
    } else if (isToday) {
      cardColor = theme.colorScheme.primaryContainer.withOpacity(0.35);
    }

    return Card(
      elevation: 0,
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isToday
              ? theme.colorScheme.primary
              : isOverdue
                  ? theme.colorScheme.error
                  : theme.dividerColor.withOpacity(0.2),
          width: isToday || isOverdue ? 1.5 : 1,
        ),
      ),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (isOverdue) ...[
                            Icon(Icons.warning_amber_rounded, color: theme.colorScheme.error, size: 18),
                            const SizedBox(width: 4),
                          ],
                          Expanded(
                            child: Text(
                              item.title,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: isOverdue ? theme.colorScheme.error : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (item.author != null && item.author!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          item.author!,
                          style: TextStyle(fontSize: 14, color: theme.textTheme.bodyMedium?.color?.withOpacity(0.75)),
                        ),
                      ],
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, size: 20),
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
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, size: 18),
                          SizedBox(width: 8),
                          Text('Editar'),
                        ],
                      ),
                    ),
                    if (onPlan != null)
                      const PopupMenuItem(
                        value: 'plan',
                        child: Row(
                          children: [
                            Icon(Icons.calendar_month, size: 18),
                            SizedBox(width: 8),
                            Text('Planejar datas'),
                          ],
                        ),
                      ),
                    if (onMoveToWishlist != null)
                      const PopupMenuItem(
                        value: 'wishlist',
                        child: Row(
                          children: [
                            Icon(Icons.bookmark_outline, size: 18),
                            SizedBox(width: 8),
                            Text('Mover para a wishlist'),
                          ],
                        ),
                      ),
                    if (onMarkFinished != null)
                      const PopupMenuItem(
                        value: 'finish',
                        child: Row(
                          children: [
                            Icon(Icons.check_circle_outline, size: 18),
                            SizedBox(width: 8),
                            Text('Mover para concluídos'),
                          ],
                        ),
                      ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline, size: 18, color: Colors.red),
                          SizedBox(width: 8),
                          Text('Excluir', style: TextStyle(color: Colors.red)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (isToday)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Lendo hoje',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: theme.colorScheme.onPrimary),
                    ),
                  ),
                if (isOverdue)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.error,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Atrasado',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: theme.colorScheme.onError),
                    ),
                  ),
                if (item.priority > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceVariant,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Prioridade ${item.priority}',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                if (item.plannedStartDate != null && item.plannedEndDate != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceVariant.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.date_range, size: 13),
                        const SizedBox(width: 4),
                        Text(
                          '${dateFormat.format(item.plannedStartDate!)} - ${dateFormat.format(item.plannedEndDate!)} (${item.durationDays}d)',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                if (item.dailyPages != null && item.dailyPages! > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceVariant.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${item.dailyPages} págs/dia',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
              ],
            ),
            if (item.tags != null && item.tags!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 4,
                children: item.tags!
                    .split(',')
                    .map((t) => t.trim())
                    .where((t) => t.isNotEmpty)
                    .map(
                      (tag) => Text(
                        '#$tag',
                        style: TextStyle(fontSize: 12, color: theme.colorScheme.primary),
                      ),
                    )
                    .toList(),
              ),
            ],
            if (item.note != null && item.note!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                item.note!,
                style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: theme.textTheme.bodySmall?.color),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

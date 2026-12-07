import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:openreads/core/helpers/backup/tbr_backup_helper.dart';
import 'package:openreads/database/planner_controller.dart';
import 'package:openreads/model/planner_item.dart';
import 'package:openreads/ui/planner_screen/widgets/plan_book_dialog.dart';
import 'package:openreads/ui/planner_screen/widgets/planner_calendar_view.dart';
import 'package:openreads/ui/planner_screen/widgets/planner_item_card.dart';

class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key});

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final PlannerController _plannerController = PlannerController();

  List<PlannerItem> _plannedItems = [];
  List<PlannerItem> _wishlistItems = [];
  List<PlannerItem> _finishedItems = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadItems();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    setState(() => _isLoading = true);
    try {
      final planned = await _plannerController.getPlannedItems();
      final wishlist = await _plannerController.getWishlistItems();
      final finished = await _plannerController.getArchiveItems();
      if (mounted) {
        setState(() {
          _plannedItems = planned;
          _wishlistItems = wishlist;
          _finishedItems = finished;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openPlanDialog({
    PlannerItem? item,
    DateTime? initialStartDate,
    bool isPlanning = false,
    String? initialStatus,
    bool isWishlistOnly = false,
  }) async {
    final result = await showDialog<PlannerItem>(
      context: context,
      builder: (context) => PlanBookDialog(
        item: item,
        initialStartDate: initialStartDate,
        isPlanningFromWishlist: isPlanning,
        initialStatus: initialStatus,
        isWishlistOnly: isWishlistOnly,
      ),
    );

    if (result != null) {
      if (result.id != null) {
        await _plannerController.updatePlannerItem(result);
      } else {
        await _plannerController.createPlannerItem(result);
      }
      _loadItems();
      final wasWishlist = item != null && item.status == 'wishlist';
      if ((isPlanning || wasWishlist) && result.status == 'planned' && mounted) {
        _tabController.animateTo(1);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('tbr_moved_to_planned'.tr(namedArgs: {'title': result.title}))),
        );
      }
    }
  }

  void _showPlannerActionSheet() {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Material(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 10, 0, 10),
                  child: Container(
                    height: 5,
                    width: 40,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.onSurfaceVariant.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(50),
                    ),
                  ),
                ),
                ListTile(
                  leading: FaIcon(
                    FontAwesomeIcons.calendarPlus,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text('tbr_new_plan'.tr(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('tbr_new_plan_subtitle'.tr()),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openPlanDialog(initialStatus: 'planned', isPlanning: true);
                  },
                ),
                ListTile(
                  leading: FaIcon(
                    FontAwesomeIcons.database,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text('tbr_backup'.tr(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('tbr_backup_subtitle'.tr()),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showBackupOptionsSheet();
                  },
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showBackupOptionsSheet() {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Material(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 10, 0, 10),
                  child: Container(
                    height: 5,
                    width: 40,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.onSurfaceVariant.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(50),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      FaIcon(FontAwesomeIcons.database, size: 16, color: theme.colorScheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        'tbr_backup_title'.tr(),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: FaIcon(
                    FontAwesomeIcons.fileArrowDown,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text('tbr_backup_import'.tr(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('tbr_backup_import_subtitle'.tr()),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final count = await TbrBackupHelper.importTbrBackup(context);
                    if (count > 0) {
                      _loadItems();
                    }
                  },
                ),
                ListTile(
                  leading: FaIcon(
                    FontAwesomeIcons.fileArrowUp,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text('tbr_backup_export'.tr(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('tbr_backup_export_subtitle'.tr()),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await TbrBackupHelper.exportTbrBackup(context);
                  },
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _deleteItem(PlannerItem item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('tbr_delete_plan'.tr()),
        content: Text('tbr_delete_plan_confirm'.tr(namedArgs: {'title': item.title})),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('cancel'.tr()),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text('tbr_delete'.tr()),
          ),
        ],
      ),
    );

    if (confirm == true && item.id != null) {
      await _plannerController.deletePlannerItem(item.id!);
      _loadItems();
    }
  }

  Future<void> _moveToWishlist(PlannerItem item) async {
    if (item.id != null) {
      await _plannerController.moveToWishlist(item.id!);
      _loadItems();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('tbr_moved_to_wishlist'.tr(namedArgs: {'title': item.title}))),
        );
      }
    }
  }

  Future<void> _markFinished(PlannerItem item) async {
    if (item.id != null) {
      await _plannerController.setStatus(item.id!, 'finished');
      _loadItems();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('tbr_moved_to_finished'.tr(namedArgs: {'title': item.title}))),
        );
      }
    }
  }

  Widget _buildEmptyState(String text) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(50),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            letterSpacing: 1.5,
            fontSize: 16,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'planner'.tr(),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: theme.colorScheme.primary,
          labelColor: theme.colorScheme.primary,
          unselectedLabelColor: theme.colorScheme.onSurface.withOpacity(0.6),
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.normal, fontSize: 13),
          tabs: [
            Tab(text: 'tbr_wishlist'.tr()),
            Tab(text: 'tbr_planned'.tr()),
            Tab(text: 'tbr_calendar'.tr()),
            Tab(text: 'tbr_finished'.tr()),
          ],
        ),
      ),
      floatingActionButton: _tabController.index == 3
          ? null
          : FloatingActionButton(
              key: const ValueKey('tbr-add'),
              onPressed: () {
                final currentIdx = _tabController.index;
                if (currentIdx == 0) {
                  _openPlanDialog(initialStatus: 'wishlist', isWishlistOnly: true);
                } else if (currentIdx == 1 || currentIdx == 2) {
                  _showPlannerActionSheet();
                }
              },
              child: const FaIcon(FontAwesomeIcons.plus),
            ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                // Tab 0: Wishlist
                _wishlistItems.isEmpty
                    ? _buildEmptyState('tbr_empty_wishlist'.tr())
                    : RefreshIndicator(
                        onRefresh: _loadItems,
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
                          itemCount: _wishlistItems.length,
                          itemBuilder: (context, index) {
                            final item = _wishlistItems[index];
                            return PlannerItemCard(
                              item: item,
                              onEdit: () => _openPlanDialog(item: item, initialStatus: 'wishlist', isWishlistOnly: true),
                              onDelete: () => _deleteItem(item),
                              onPlan: () => _openPlanDialog(item: item, isPlanning: true, isWishlistOnly: false),
                              onMarkFinished: () => _markFinished(item),
                            );
                          },
                        ),
                      ),

                // Tab 1: Planejado
                _plannedItems.isEmpty
                    ? _buildEmptyState('tbr_empty_planned'.tr())
                    : RefreshIndicator(
                        onRefresh: _loadItems,
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
                          itemCount: _plannedItems.length,
                          itemBuilder: (context, index) {
                            final item = _plannedItems[index];
                            return PlannerItemCard(
                              item: item,
                              onEdit: () => _openPlanDialog(item: item),
                              onDelete: () => _deleteItem(item),
                              onMoveToWishlist: () => _moveToWishlist(item),
                              onMarkFinished: () => _markFinished(item),
                            );
                          },
                        ),
                      ),

                // Tab 2: Calendário
                RefreshIndicator(
                  onRefresh: _loadItems,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: PlannerCalendarView(
                      plannedItems: [
                        ..._plannedItems,
                        ..._wishlistItems.where((item) => item.plannedStartDate != null || item.plannedEndDate != null),
                      ],
                      finishedItems: _finishedItems,
                      onAddForDate: (date) => _openPlanDialog(initialStartDate: date, isPlanning: true),
                      onEditItem: (item) => _openPlanDialog(item: item),
                      onDeleteItem: (item) => _deleteItem(item),
                      onMoveToWishlist: (item) => _moveToWishlist(item),
                      onMarkFinished: (item) => _markFinished(item),
                    ),
                  ),
                ),

                // Tab 3: Concluído
                _finishedItems.isEmpty
                    ? _buildEmptyState('tbr_empty_finished'.tr())
                    : RefreshIndicator(
                        onRefresh: _loadItems,
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
                          itemCount: _finishedItems.length,
                          itemBuilder: (context, index) {
                            final item = _finishedItems[index];
                            return PlannerItemCard(
                              item: item,
                              onEdit: () => _openPlanDialog(item: item),
                              onDelete: () => _deleteItem(item),
                              onMoveToWishlist: () => _moveToWishlist(item),
                              onPlan: () => _openPlanDialog(item: item, isPlanning: true),
                            );
                          },
                        ),
                      ),
              ],
            ),
    );
  }
}

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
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

  Future<void> _openPlanDialog({PlannerItem? item, DateTime? initialStartDate, bool isPlanning = false}) async {
    final result = await showDialog<PlannerItem>(
      context: context,
      builder: (context) => PlanBookDialog(
        item: item,
        initialStartDate: initialStartDate,
        isPlanningFromWishlist: isPlanning,
      ),
    );

    if (result != null) {
      if (result.id != null) {
        await _plannerController.updatePlannerItem(result);
      } else {
        await _plannerController.createPlannerItem(result);
      }
      _loadItems();
    }
  }

  Future<void> _deleteItem(PlannerItem item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir item'),
        content: Text('Deseja excluir "${item.title}" do planejador?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Excluir'),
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
          SnackBar(content: Text('"${item.title}" movido para a Lista de Desejos.')),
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
          SnackBar(content: Text('"${item.title}" movido para Concluídos.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Planejador',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: [
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Planejados'),
                  if (_plannedItems.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    CircleAvatar(
                      radius: 9,
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      child: Text(
                        '${_plannedItems.length}',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Wishlist'),
                  if (_wishlistItems.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    CircleAvatar(
                      radius: 9,
                      backgroundColor: Theme.of(context).colorScheme.surfaceVariant,
                      child: Text(
                        '${_wishlistItems.length}',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Tab(text: 'Calendário'),
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Concluídos'),
                  if (_finishedItems.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    CircleAvatar(
                      radius: 9,
                      backgroundColor: Colors.green.shade600,
                      child: Text(
                        '${_finishedItems.length}',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openPlanDialog(),
        child: const FaIcon(FontAwesomeIcons.plus),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                // Tab 1: Planned
                _plannedItems.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.event_note, size: 64, color: Theme.of(context).dividerColor),
                              const SizedBox(height: 16),
                              const Text(
                                'Nenhuma leitura planejada',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Defina metas com datas de início e término ou converta itens da Wishlist.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 14),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadItems,
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(vertical: 12),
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

                // Tab 2: Wishlist (TBR)
                _wishlistItems.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.bookmark_border, size: 64, color: Theme.of(context).dividerColor),
                              const SizedBox(height: 16),
                              const Text(
                                'Wishlist vazia',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Adicione aqui os livros que você pretende ler no futuro sem data definida.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 14),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadItems,
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          itemCount: _wishlistItems.length,
                          itemBuilder: (context, index) {
                            final item = _wishlistItems[index];
                            return PlannerItemCard(
                              item: item,
                              onEdit: () => _openPlanDialog(item: item),
                              onDelete: () => _deleteItem(item),
                              onPlan: () => _openPlanDialog(item: item, isPlanning: true),
                              onMarkFinished: () => _markFinished(item),
                            );
                          },
                        ),
                      ),

                // Tab 3: Calendar
                RefreshIndicator(
                  onRefresh: _loadItems,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: PlannerCalendarView(
                      plannedItems: _plannedItems,
                      onAddForDate: (date) => _openPlanDialog(initialStartDate: date),
                      onEditItem: (item) => _openPlanDialog(item: item),
                      onDeleteItem: (item) => _deleteItem(item),
                      onMoveToWishlist: (item) => _moveToWishlist(item),
                      onMarkFinished: (item) => _markFinished(item),
                    ),
                  ),
                ),

                // Tab 4: Finished
                _finishedItems.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.check_circle_outline, size: 64, color: Colors.green.shade400),
                              const SizedBox(height: 16),
                              const Text(
                                'Nenhum livro concluído ainda',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Quando terminar uma leitura planejada, use a opção "Mover para concluídos".',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 14),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadItems,
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(vertical: 12),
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

import 'package:flutter/material.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/database/database_controler.dart';
import 'package:openreads/database/planner_controller.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/planner_item.dart';
import 'package:openreads/model/reading.dart';
import 'package:openreads/ui/planner_screen/widgets/plan_book_dialog.dart';
import 'package:openreads/ui/planner_screen/widgets/planner_calendar_view.dart';

class CalendarFinishedCatalogScreen extends StatefulWidget {
  const CalendarFinishedCatalogScreen({super.key});

  @override
  State<CalendarFinishedCatalogScreen> createState() => _CalendarFinishedCatalogScreenState();
}

class _CalendarFinishedCatalogScreenState extends State<CalendarFinishedCatalogScreen> {
  final PlannerController _plannerController = PlannerController();
  final DatabaseController _databaseController = DatabaseController();

  List<PlannerItem> _finishedItems = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadFinishedBooks();
  }

  Future<void> _loadFinishedBooks() async {
    setState(() => _isLoading = true);
    try {
      // 1. Carrega todos os livros concluídos do banco de dados (restaurados do backup do Openreads)
      final readBooks = await _databaseController.getBooks(status: 0);
      final allNotDeleted = await _databaseController.getAllNotDeletedBooks();

      final Map<int, Book> finishedBooksMap = {};

      for (final book in readBooks) {
        if (book.id != null) {
          finishedBooksMap[book.id!] = book;
        }
      }

      for (final book in allNotDeleted) {
        if (book.status == BookStatus.read ||
            book.readings.any((r) => r.finishDate != null)) {
          if (book.id != null) {
            finishedBooksMap[book.id!] = book;
          }
        }
      }

      // 2. Carrega itens concluídos do planejador (se houver)
      final finishedItems = await _plannerController.getFinishedItems();
      for (final item in finishedItems) {
        if (item.bookId != null && finishedBooksMap.containsKey(item.bookId!)) {
          continue;
        }
        final syntheticBook = Book(
          id: item.bookId ?? -(item.id ?? 1),
          title: item.title,
          author: item.author ?? '',
          status: BookStatus.read,
          pages: item.totalPages,
          tags: item.tags,
          notes: item.note,
          readings: [
            if (item.plannedStartDate != null || item.plannedEndDate != null)
              Reading(
                startDate: item.plannedStartDate,
                finishDate: item.plannedEndDate ?? item.plannedStartDate,
              ),
          ],
          dateAdded: item.createdAt,
          dateModified: item.updatedAt,
        );
        if (syntheticBook.id != null) {
          finishedBooksMap[syntheticBook.id!] = syntheticBook;
        }
      }

      final List<Book> books = finishedBooksMap.values.toList();

      // 3. Monta a lista de PlannerItem para renderizar os blocos no Calendário exclusivamente para leituras concluídas
      final List<PlannerItem> calendarFinishedItems = [];
      for (final book in books) {
        final finishedReadings = book.readings.where((r) => r.finishDate != null).toList();
        for (final reading in finishedReadings) {
          final finish = reading.finishDate!;
          final start = reading.startDate ?? finish;
          calendarFinishedItems.add(PlannerItem(
            id: book.id != null ? -(book.id!) : null,
            bookId: book.id,
            title: book.title,
            author: book.author,
            status: 'finished',
            priority: 0,
            plannedStartDate: start,
            plannedEndDate: finish,
            totalPages: book.pages,
            tags: book.tags,
            note: book.notes,
            createdAt: book.dateAdded,
            updatedAt: finish,
          ));
        }
      }

      // Adiciona itens do planejador que possuem datas e não estavam associados a um livro
      for (final item in finishedItems) {
        if (item.bookId == null && (item.plannedStartDate != null || item.plannedEndDate != null)) {
          final finish = item.plannedEndDate ?? item.plannedStartDate!;
          final start = item.plannedStartDate ?? finish;
          calendarFinishedItems.add(PlannerItem(
            id: item.id,
            bookId: item.bookId,
            title: item.title,
            author: item.author,
            status: 'finished',
            priority: item.priority,
            plannedStartDate: start,
            plannedEndDate: finish,
            totalPages: item.totalPages,
            tags: item.tags,
            note: item.note,
            createdAt: item.createdAt,
            updatedAt: item.updatedAt,
          ));
        }
      }

      if (mounted) {
        setState(() {
          _finishedItems = calendarFinishedItems;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openPlanDialog({PlannerItem? item}) async {
    final result = await showDialog<PlannerItem>(
      context: context,
      builder: (context) => PlanBookDialog(
        item: item,
      ),
    );

    if (result != null) {
      if (result.id != null && result.id! > 0) {
        await _plannerController.updatePlannerItem(result);
      }
      _loadFinishedBooks();
    }
  }

  Future<void> _deleteItem(PlannerItem item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir'),
        content: Text('Deseja excluir "${item.title}" das leituras concluídas?'),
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

    if (confirm == true && item.id != null && item.id! > 0) {
      await _plannerController.deletePlannerItem(item.id!);
      _loadFinishedBooks();
    }
  }

  Future<void> _moveToWishlist(PlannerItem item) async {
    if (item.id != null && item.id! > 0) {
      await _plannerController.moveToWishlist(item.id!);
      _loadFinishedBooks();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${item.title}" movido para a wishlist.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Catálogo',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadFinishedBooks,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: PlannerCalendarView(
                  plannedItems: const [],
                  finishedItems: _finishedItems,
                  onEditItem: (item) => _openPlanDialog(item: item),
                  onDeleteItem: (item) => _deleteItem(item),
                  onMoveToWishlist: (item) => _moveToWishlist(item),
                ),
              ),
            ),
    );
  }
}

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/database/database_controler.dart';
import 'package:openreads/logic/cubit/current_book_cubit.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/planner_item.dart';
import 'package:openreads/ui/book_screen/book_screen.dart';
import 'package:openreads/ui/planner_screen/widgets/planner_calendar_view.dart';

class CalendarFinishedCatalogScreen extends StatefulWidget {
  const CalendarFinishedCatalogScreen({super.key});

  @override
  State<CalendarFinishedCatalogScreen> createState() => _CalendarFinishedCatalogScreenState();
}

class _CalendarFinishedCatalogScreenState extends State<CalendarFinishedCatalogScreen> {
  final DatabaseController _databaseController = DatabaseController();

  Map<int, Book> _finishedBooksMap = {};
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
      // Loads only the finished books from the Openreads library (never mixed with the Planner)
      final readBooks = await _databaseController.getBooks(status: 0);
      final allNotDeleted = await _databaseController.getAllNotDeletedBooks();

      final Map<int, Book> booksMap = {};

      for (final book in readBooks) {
        if (book.id != null) {
          booksMap[book.id!] = book;
        }
      }

      for (final book in allNotDeleted) {
        if (book.status == BookStatus.read ||
            book.readings.any((r) => r.finishDate != null)) {
          if (book.id != null) {
            booksMap[book.id!] = book;
          }
        }
      }

      // Builds the list only from readings with a confirmed finish date
      final List<PlannerItem> calendarFinishedItems = [];
      final Set<String> seenEntries = {};

      for (final book in booksMap.values) {
        final finishedReadings = book.readings.where((r) => r.finishDate != null).toList();
        for (final reading in finishedReadings) {
          final finish = reading.finishDate!;
          final start = reading.startDate ?? finish;
          final key = '${book.id}_${start.year}_${start.month}_${start.day}_${finish.year}_${finish.month}_${finish.day}';
          if (seenEntries.contains(key)) continue;
          seenEntries.add(key);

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

      if (mounted) {
        setState(() {
          _finishedBooksMap = booksMap;
          _finishedItems = calendarFinishedItems;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _openBookDetails(PlannerItem item) {
    final bookId = item.bookId ?? (item.id != null && item.id! < 0 ? -item.id! : null);
    if (bookId != null && _finishedBooksMap.containsKey(bookId)) {
      final book = _finishedBooksMap[bookId]!;
      context.read<CurrentBookCubit>().setBook(book);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => BookScreen(heroTag: 'calendar_book_${book.id}'),
        ),
      ).then((_) => _loadFinishedBooks());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'tbr_catalog'.tr(),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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
                  onEditItem: (item) => _openBookDetails(item),
                ),
              ),
            ),
    );
  }
}

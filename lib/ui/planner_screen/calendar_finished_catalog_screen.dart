import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/database/database_controler.dart';
import 'package:openreads/database/planner_controller.dart';
import 'package:openreads/logic/bloc/display_bloc/display_bloc.dart';
import 'package:openreads/logic/cubit/current_book_cubit.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/planner_item.dart';
import 'package:openreads/model/reading.dart';
import 'package:openreads/ui/book_screen/book_screen.dart';
import 'package:openreads/ui/books_screen/widgets/book_card.dart';
import 'package:openreads/ui/books_screen/widgets/book_grid_card.dart';
import 'package:openreads/ui/books_screen/widgets/this_list_is_empty.dart';

class CalendarFinishedCatalogScreen extends StatefulWidget {
  const CalendarFinishedCatalogScreen({super.key});

  @override
  State<CalendarFinishedCatalogScreen> createState() => _CalendarFinishedCatalogScreenState();
}

class _CalendarFinishedCatalogScreenState extends State<CalendarFinishedCatalogScreen> {
  final PlannerController _plannerController = PlannerController();
  final DatabaseController _databaseController = DatabaseController();

  List<Book> _allBooks = [];
  List<Book> _filteredBooks = [];
  bool _isLoading = true;
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadFinishedBooks();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFinishedBooks() async {
    setState(() => _isLoading = true);
    try {
      final finishedItems = await _plannerController.getFinishedItems();
      final List<Book> books = [];

      for (final item in finishedItems) {
        Book? existingBook;
        if (item.bookId != null) {
          existingBook = await _databaseController.getBook(item.bookId!);
        }

        if (existingBook != null) {
          books.add(existingBook);
        } else {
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
                  finishDate: item.plannedEndDate ?? item.updatedAt,
                ),
            ],
            dateAdded: item.createdAt,
            dateModified: item.updatedAt,
          );
          books.add(syntheticBook);
        }
      }

      if (mounted) {
        setState(() {
          _allBooks = books;
          _filterBooks();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _filterBooks() {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) {
      _filteredBooks = List.from(_allBooks);
    } else {
      _filteredBooks = _allBooks.where((book) {
        final title = book.title.toLowerCase();
        final author = book.author.toLowerCase();
        final tags = book.tags?.toLowerCase() ?? '';
        return title.contains(query) || author.contains(query) || tags.contains(query);
      }).toList();
    }
  }

  void _changeDisplayType() {
    final state = context.read<DisplayBloc>().state;
    if (state is GridDisplayState) {
      BlocProvider.of<DisplayBloc>(context).add(
        const ChangeDisplayEvent(displayAsGrid: false),
      );
    } else {
      BlocProvider.of<DisplayBloc>(context).add(
        const ChangeDisplayEvent(displayAsGrid: true),
      );
    }
  }

  void _onBookPressed(Book book, String heroTag) {
    context.read<CurrentBookCubit>().setBook(book);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => BookScreen(heroTag: heroTag),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Pesquisar concluídos...',
                  border: InputBorder.none,
                ),
                onChanged: (_) {
                  setState(() => _filterBooks());
                },
              )
            : const Text(
                'Catálogo',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(_isSearching ? Icons.close : Icons.search),
            onPressed: () {
              setState(() {
                if (_isSearching) {
                  _searchController.clear();
                  _filterBooks();
                  _isSearching = false;
                } else {
                  _isSearching = true;
                }
              });
            },
          ),
          IconButton(
            onPressed: _changeDisplayType,
            icon: BlocBuilder<DisplayBloc, DisplayState>(
              builder: (context, state) {
                if (state is GridDisplayState) {
                  return const Icon(Icons.list);
                } else {
                  return const Icon(Icons.apps);
                }
              },
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadFinishedBooks,
              child: _filteredBooks.isEmpty
                  ? const Center(child: ThisListIsEmpty())
                  : BlocBuilder<DisplayBloc, DisplayState>(
                      builder: (context, displayState) {
                        final isGrid = displayState is GridDisplayState;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text(
                                    '${_filteredBooks.length} ${_filteredBooks.length == 1 ? 'leitura concluída' : 'leituras concluídas'}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: isGrid
                                  ? GridView.builder(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                      physics: const AlwaysScrollableScrollPhysics(),
                                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 3,
                                        childAspectRatio: 0.65,
                                        crossAxisSpacing: 10,
                                        mainAxisSpacing: 10,
                                      ),
                                      itemCount: _filteredBooks.length,
                                      itemBuilder: (context, index) {
                                        final book = _filteredBooks[index];
                                        final heroTag = 'calendar_catalog_grid_${book.id}_$index';
                                        return BookGridCard(
                                          book: book,
                                          heroTag: heroTag,
                                          addBottomPadding: false,
                                          onPressed: () => _onBookPressed(book, heroTag),
                                        );
                                      },
                                    )
                                  : ListView.builder(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                      physics: const AlwaysScrollableScrollPhysics(),
                                      itemCount: _filteredBooks.length,
                                      itemBuilder: (context, index) {
                                        final book = _filteredBooks[index];
                                        final heroTag = 'calendar_catalog_list_${book.id}_$index';
                                        return BookCard(
                                          book: book,
                                          heroTag: heroTag,
                                          addBottomPadding: index != _filteredBooks.length - 1,
                                          onPressed: () => _onBookPressed(book, heroTag),
                                        );
                                      },
                                    ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
    );
  }
}

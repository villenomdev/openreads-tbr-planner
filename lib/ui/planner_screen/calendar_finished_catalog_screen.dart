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
import 'package:openreads/ui/planner_screen/widgets/plan_book_dialog.dart';
import 'package:openreads/ui/planner_screen/widgets/planner_calendar_view.dart';

class CalendarFinishedCatalogScreen extends StatefulWidget {
  const CalendarFinishedCatalogScreen({super.key});

  @override
  State<CalendarFinishedCatalogScreen> createState() => _CalendarFinishedCatalogScreenState();
}

class _CalendarFinishedCatalogScreenState extends State<CalendarFinishedCatalogScreen>
    with SingleTickerProviderStateMixin {
  final PlannerController _plannerController = PlannerController();
  final DatabaseController _databaseController = DatabaseController();

  late TabController _tabController;

  List<PlannerItem> _finishedItems = [];
  List<Book> _allBooks = [];
  List<Book> _filteredBooks = [];
  bool _isLoading = true;
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadFinishedBooks();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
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
                finishDate: item.plannedEndDate ?? item.updatedAt,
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
      books.sort((a, b) {
        DateTime getLatestFinish(Book bk) {
          if (bk.readings.isNotEmpty) {
            final withDate = bk.readings.where((r) => r.finishDate != null).toList();
            if (withDate.isNotEmpty) {
              return withDate.last.finishDate!;
            }
            if (bk.readings.last.startDate != null) {
              return bk.readings.last.startDate!;
            }
          }
          return bk.dateModified ?? bk.dateAdded;
        }

        return getLatestFinish(b).compareTo(getLatestFinish(a));
      });

      // 3. Monta a lista de PlannerItem para renderizar os blocos no Calendário exclusivamente para leituras concluídas
      final List<PlannerItem> calendarFinishedItems = [];
      for (final book in books) {
        final finishedReadings = book.readings.where((r) => r.finishDate != null).toList();
        if (finishedReadings.isNotEmpty) {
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
        } else if (book.status == BookStatus.read) {
          final finish = book.dateModified ?? book.dateAdded;
          calendarFinishedItems.add(PlannerItem(
            id: book.id != null ? -(book.id!) : null,
            bookId: book.id,
            title: book.title,
            author: book.author,
            status: 'finished',
            priority: 0,
            plannedStartDate: finish,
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
          calendarFinishedItems.add(item);
        }
      }

      if (mounted) {
        setState(() {
          _finishedItems = calendarFinishedItems;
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

  Future<void> _openPlanDialog({PlannerItem? item}) async {
    final result = await showDialog<PlannerItem>(
      context: context,
      builder: (context) => PlanBookDialog(
        item: item,
      ),
    );

    if (result != null) {
      if (result.id != null) {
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

    if (confirm == true && item.id != null) {
      await _plannerController.deletePlannerItem(item.id!);
      _loadFinishedBooks();
    }
  }

  Future<void> _moveToWishlist(PlannerItem item) async {
    if (item.id != null) {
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
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: theme.colorScheme.primary,
          labelColor: theme.colorScheme.primary,
          unselectedLabelColor: theme.colorScheme.onSurface.withOpacity(0.6),
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.normal, fontSize: 13),
          tabs: const [
            Tab(text: 'Calendário'),
            Tab(text: 'Catálogo'),
          ],
        ),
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
          : TabBarView(
              controller: _tabController,
              children: [
                // Tab 0: Calendário (Exact same style as Planejador!)
                RefreshIndicator(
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

                // Tab 1: Catálogo (Openreads style)
                RefreshIndicator(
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
              ],
            ),
    );
  }
}

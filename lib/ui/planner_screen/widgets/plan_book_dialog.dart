import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/database/database_controler.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/planner_item.dart';

class PlanBookDialog extends StatefulWidget {
  final PlannerItem? item;
  final DateTime? initialStartDate;
  final bool isPlanningFromWishlist;
  final String? initialStatus;
  final bool isWishlistOnly;

  const PlanBookDialog({
    super.key,
    this.item,
    this.initialStartDate,
    this.isPlanningFromWishlist = false,
    this.initialStatus,
    this.isWishlistOnly = false,
  });

  @override
  State<PlanBookDialog> createState() => _PlanBookDialogState();
}

class _PlanBookDialogState extends State<PlanBookDialog> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _titleController;
  late TextEditingController _authorController;
  late TextEditingController _priorityController;
  late TextEditingController _dailyPagesController;
  late TextEditingController _totalPagesController;
  late TextEditingController _tagsController;
  late TextEditingController _noteController;
  late TextEditingController _searchBookController;
  final FocusNode _searchFocusNode = FocusNode();
  bool _showBookSuggestions = false;

  DateTime? _startDate;
  DateTime? _endDate;
  int? _selectedBookId;

  List<Book> _userBooks = [];
  bool _isLoadingBooks = false;

  @override
  void initState() {
    super.initState();
    final item = widget.item;

    _titleController = TextEditingController(text: item?.title ?? '');
    _authorController = TextEditingController(text: item?.author ?? '');
    _priorityController = TextEditingController(text: item != null ? item.priority.toString() : '0');
    _dailyPagesController = TextEditingController(
      text: item?.dailyPages != null ? item!.dailyPages.toString() : '',
    );
    _totalPagesController = TextEditingController(
      text: item?.totalPages != null ? item!.totalPages.toString() : '',
    );
    _tagsController = TextEditingController(text: item?.tags ?? '');
    _noteController = TextEditingController(text: item?.note ?? '');

    _startDate = widget.initialStartDate ?? item?.plannedStartDate;
    _endDate = item?.plannedEndDate;
    _selectedBookId = item?.bookId;

    _searchBookController = TextEditingController(
      text: item?.bookId != null ? (item?.title ?? '') : '',
    );

    _loadUserBooks();
  }

  Future<void> _loadUserBooks() async {
    setState(() => _isLoadingBooks = true);
    try {
      final books = await DatabaseController().getAllNotDeletedBooks();
      if (mounted) {
        setState(() {
          _userBooks = books;
          _isLoadingBooks = false;
          if (_selectedBookId != null && _searchBookController.text.isEmpty) {
            final matched = books.where((b) => b.id == _selectedBookId);
            if (matched.isNotEmpty) {
              _searchBookController.text = matched.first.title;
            }
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingBooks = false);
    }
  }

  @override
  void dispose() {
    _searchBookController.dispose();
    _searchFocusNode.dispose();
    _titleController.dispose();
    _authorController.dispose();
    _priorityController.dispose();
    _dailyPagesController.dispose();
    _totalPagesController.dispose();
    _tagsController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _calculateEndDate() {
    final daily = int.tryParse(_dailyPagesController.text);
    final total = int.tryParse(_totalPagesController.text);

    if (_startDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('tbr_select_start_date_first'.tr())),
      );
      return;
    }

    if (total == null || total <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('tbr_total_pages_required_calc'.tr())),
      );
      return;
    }

    if (daily == null || daily <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('tbr_daily_pages_required'.tr())),
      );
      return;
    }

    final durationDays = (total / daily).ceil();
    setState(() {
      _endDate = _startDate!.add(Duration(days: durationDays > 0 ? durationDays - 1 : 0));
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('tbr_end_date_calculated'.tr(namedArgs: {'date': dateFormat.format(_endDate!), 'days': durationDays.toString()})),
      ),
    );
  }

  void _keepDuration() {
    if (widget.item?.plannedStartDate == null || widget.item?.plannedEndDate == null) return;
    if (_startDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('tbr_set_new_start_first'.tr())),
      );
      return;
    }

    final originalDuration = widget.item!.plannedEndDate!.difference(widget.item!.plannedStartDate!).inDays;
    if (originalDuration < 0) return;

    setState(() {
      _endDate = _startDate!.add(Duration(days: originalDuration));
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('tbr_duration_kept'.tr(namedArgs: {'days': (originalDuration + 1).toString(), 'date': dateFormat.format(_endDate!)})),
      ),
    );
  }

  Future<void> _selectDate({required bool isStart}) async {
    final initial = isStart ? (_startDate ?? DateTime.now()) : (_endDate ?? _startDate ?? DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
          if (_endDate != null && _endDate!.isBefore(_startDate!)) {
            _endDate = _startDate;
          }
        } else {
          _endDate = picked;
        }
      });
    }
  }

  void _selectManualEntry() {
    setState(() {
      _selectedBookId = null;
      _searchBookController.clear();
      _showBookSuggestions = false;
      if (widget.isWishlistOnly) {
        _titleController.clear();
        _authorController.clear();
      }
    });
    _searchFocusNode.unfocus();
  }

  void _onBookSelected(Book? book) {
    if (book == null) {
      _selectManualEntry();
      return;
    }
    setState(() {
      _selectedBookId = book.id;
      _searchBookController.text = book.title;
      _showBookSuggestions = false;
      _titleController.text = book.title;
      _authorController.text = book.author;
      if (book.pages != null && book.pages! > 0) {
        _totalPagesController.text = book.pages.toString();
      }
      if (book.tags != null && book.tags!.isNotEmpty) {
        _tagsController.text = book.tags!;
      }
    });
    _searchFocusNode.unfocus();
  }


  List<Book> get _filteredBooks {
    final query = _searchBookController.text.trim().toLowerCase();
    if (query.isEmpty) {
      return _userBooks.take(50).toList();
    }
    return _userBooks
        .where((b) {
          final titleMatch = b.title.toLowerCase().contains(query);
          final authorMatch = b.author.toLowerCase().contains(query);
          return titleMatch || authorMatch;
        })
        .take(50)
        .toList();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    if (widget.isPlanningFromWishlist || (widget.item != null && widget.item!.status == 'wishlist' && !widget.isWishlistOnly)) {
      if (_startDate == null || _endDate == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('tbr_dates_required'.tr())),
        );
        return;
      }
    }

    if (_startDate != null && _endDate != null && _startDate!.isAfter(_endDate!)) {
      final temp = _startDate;
      _startDate = _endDate;
      _endDate = temp;
    }

    final isPlanned = _startDate != null && _endDate != null;
    final item = PlannerItem(
      id: widget.item?.id,
      bookId: _selectedBookId,
      title: _titleController.text.trim(),
      author: _authorController.text.trim().isNotEmpty ? _authorController.text.trim() : null,
      status: widget.isWishlistOnly
          ? 'wishlist'
          : (widget.isPlanningFromWishlist
              ? 'planned'
              : (widget.item != null
                  ? (isPlanned && widget.item!.status == 'wishlist' ? 'planned' : widget.item!.status)
                  : (widget.initialStatus ?? (isPlanned ? 'planned' : 'wishlist')))),
      priority: widget.isWishlistOnly ? 0 : (int.tryParse(_priorityController.text) ?? 0),
      note: widget.isWishlistOnly ? null : (_noteController.text.trim().isNotEmpty ? _noteController.text.trim() : null),
      plannedStartDate: widget.isWishlistOnly ? null : _startDate,
      plannedEndDate: widget.isWishlistOnly ? null : _endDate,
      dailyPages: widget.isWishlistOnly ? null : int.tryParse(_dailyPagesController.text),
      totalPages: widget.isWishlistOnly ? null : int.tryParse(_totalPagesController.text),
      tags: widget.isWishlistOnly ? null : (_tagsController.text.trim().isNotEmpty ? _tagsController.text.trim() : null),
      createdAt: widget.item?.createdAt,
    );

    Navigator.of(context).pop(item);
  }

  Widget _buildStyledField({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.5),
        borderRadius: BorderRadius.circular(cornerRadius),
        border: Border.all(color: dividerColor),
      ),
      child: child,
    );
  }

  Widget _buildBookSuggestions(ThemeData theme) {
    final filtered = _filteredBooks;

    double containerHeight = 220;
    if (!_isLoadingBooks) {
      final count = filtered.length + 1;
      final calculatedHeight = 36.0 + (count * 48.0);
      containerHeight = calculatedHeight < 220 ? calculatedHeight : 220;
    }

    return SizedBox(
      height: containerHeight,
      child: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(cornerRadius),
          border: Border.all(color: dividerColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceVariant.withOpacity(0.4),
                border: Border(bottom: BorderSide(color: dividerColor)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _isLoadingBooks
                          ? 'tbr_loading_books'.tr()
                          : 'tbr_library_books'.tr(namedArgs: {'count': filtered.length.toString()}),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSurface.withOpacity(0.7),
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() => _showBookSuggestions = false),
                    borderRadius: BorderRadius.circular(12),
                    child: const Padding(
                      padding: EdgeInsets.all(2.0),
                      child: Icon(Icons.close, size: 16),
                    ),
                  ),
                ],
              ),
            ),
            if (_isLoadingBooks)
              const Expanded(
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              )
            else
              Expanded(
                child: ListView(
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.zero,
                  children: [
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.edit_note, size: 18),
                      title: const Text(
                        'tbr_manual_entry'.tr(),
                        style: TextStyle(fontSize: 13, fontStyle: FontStyle.italic),
                      ),
                      selected: _selectedBookId == null,
                      onTap: _selectManualEntry,
                    ),
                    if (filtered.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Text(
                          'tbr_no_books_found'.tr(),
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurface.withOpacity(0.6),
                          ),
                        ),
                      )
                    else
                      ...filtered.map((b) {
                        final isSelected = _selectedBookId == b.id;
                        return ListTile(
                          dense: true,
                          leading: FaIcon(
                            FontAwesomeIcons.book,
                            size: 14,
                            color: isSelected
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurface.withOpacity(0.6),
                          ),
                          title: Text(
                            b.title,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                          subtitle: b.author.isNotEmpty
                              ? Text(
                                  b.author,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11),
                                )
                              : null,
                          trailing: isSelected
                              ? Icon(Icons.check, size: 16, color: theme.colorScheme.primary)
                              : null,
                          selected: isSelected,
                          onTap: () => _onBookSelected(b),
                        );
                      }),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canKeepDuration = widget.item?.plannedStartDate != null && widget.item?.plannedEndDate != null;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(cornerRadius)),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500, maxHeight: 680),
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  FaIcon(
                    FontAwesomeIcons.calendarCheck,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.isWishlistOnly
                          ? (widget.item == null ? 'tbr_add_to_wishlist'.tr() : 'tbr_edit_wishlist'.tr())
                          : (widget.item == null
                              ? 'tbr_new_plan'.tr()
                              : (widget.isPlanningFromWishlist ? 'tbr_plan_reading'.tr() : 'tbr_edit_plan'.tr())),
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  children: [
                    // Campo 1: Barra de pesquisa / Livro do OpenReads
                    _buildStyledField(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                      child: TextField(
                        controller: _searchBookController,
                        focusNode: _searchFocusNode,
                        style: const TextStyle(fontSize: 13),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          isDense: true,
                          labelText: _selectedBookId != null
                              ? 'tbr_linked_book'.tr()
                              : 'tbr_search_library_book'.tr(),
                          labelStyle: TextStyle(
                            fontSize: 13,
                            color: _selectedBookId != null
                                ? theme.colorScheme.primary
                                : null,
                          ),
                          hintText: 'tbr_manual_entry'.tr(),
                          hintStyle: TextStyle(
                            fontSize: 13,
                            color: theme.colorScheme.onSurface.withOpacity(0.5),
                          ),
                          prefixIcon: Icon(
                            _selectedBookId != null ? Icons.bookmark_added : Icons.search,
                            size: 20,
                            color: _selectedBookId != null ? theme.colorScheme.primary : null,
                          ),
                          prefixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          suffixIconConstraints: const BoxConstraints(minHeight: 32),
                          suffixIcon: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_searchBookController.text.isNotEmpty || _selectedBookId != null)
                                IconButton(
                                  icon: const Icon(Icons.close, size: 18),
                                  tooltip: 'tbr_unlink_book'.tr(),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                  splashRadius: 16,
                                  onPressed: _selectManualEntry,
                                ),
                              IconButton(
                                icon: Icon(
                                  _showBookSuggestions ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                                  size: 22,
                                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                                ),
                                tooltip: _showBookSuggestions ? 'tbr_close_list'.tr() : 'tbr_open_list'.tr(),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                splashRadius: 16,
                                onPressed: () {
                                  setState(() {
                                    _showBookSuggestions = !_showBookSuggestions;
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                        onTap: () {
                          setState(() {
                            _showBookSuggestions = true;
                          });
                        },
                        onChanged: (val) {
                          setState(() {
                            _showBookSuggestions = true;
                            if (_selectedBookId != null) {
                              final matched = _userBooks.where((b) => b.id == _selectedBookId);
                              if (matched.isEmpty || matched.first.title.toLowerCase() != val.trim().toLowerCase()) {
                                _selectedBookId = null;
                              }
                            }
                          });
                        },
                      ),
                    ),
                    if (_showBookSuggestions) ...[
                      const SizedBox(height: 6),
                      _buildBookSuggestions(theme),
                    ],
                    const SizedBox(height: 10),
                    // Campo 2: Título
                    _buildStyledField(
                      child: TextFormField(
                        controller: _titleController,
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          labelText: '${'tbr_title'.tr()} *',
                          labelStyle: TextStyle(fontSize: 13),
                          isDense: true,
                        ),
                        validator: (value) => (value == null || value.trim().isEmpty) ? 'tbr_title_required'.tr() : null,
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Campo 3: Autor
                    _buildStyledField(
                      child: TextFormField(
                        controller: _authorController,
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          labelText: 'tbr_author'.tr(),
                          labelStyle: TextStyle(fontSize: 13),
                          isDense: true,
                        ),
                      ),
                    ),
                    if (!widget.isWishlistOnly) ...[
                      const SizedBox(height: 10),
                      Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(cornerRadius),
                            onTap: () => _selectDate(isStart: true),
                            child: _buildStyledField(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              child: Row(
                                children: [
                                  Icon(Icons.calendar_today_outlined, size: 16, color: theme.colorScheme.primary),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _startDate != null ? dateFormat.format(_startDate!) : 'tbr_start_date'.tr(),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: _startDate != null ? null : theme.colorScheme.onSurface.withOpacity(0.5),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (_startDate != null)
                                    GestureDetector(
                                      onTap: () => setState(() => _startDate = null),
                                      child: const Icon(Icons.close, size: 16),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(cornerRadius),
                            onTap: () => _selectDate(isStart: false),
                            child: _buildStyledField(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              child: Row(
                                children: [
                                  Icon(Icons.event_outlined, size: 16, color: theme.colorScheme.primary),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _endDate != null ? dateFormat.format(_endDate!) : 'tbr_end_date'.tr(),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: _endDate != null ? null : theme.colorScheme.onSurface.withOpacity(0.5),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (_endDate != null)
                                    GestureDetector(
                                      onTap: () => setState(() => _endDate = null),
                                      child: const Icon(Icons.close, size: 16),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildStyledField(
                            child: TextFormField(
                              controller: _totalPagesController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                labelText: 'tbr_total_pages'.tr(),
                                labelStyle: TextStyle(fontSize: 13),
                                isDense: true,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildStyledField(
                            child: TextFormField(
                              controller: _dailyPagesController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                labelText: 'tbr_daily_pages'.tr(),
                                labelStyle: TextStyle(fontSize: 13),
                                isDense: true,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        TextButton.icon(
                          onPressed: _calculateEndDate,
                          icon: const Icon(Icons.calculate_outlined, size: 16),
                          label: Text('tbr_calc_end_date'.tr(), style: const TextStyle(fontSize: 12)),
                        ),
                        if (canKeepDuration)
                          TextButton.icon(
                            onPressed: _keepDuration,
                            icon: const Icon(Icons.timelapse_outlined, size: 16),
                            label: Text('tbr_keep_duration'.tr(), style: const TextStyle(fontSize: 12)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          flex: 1,
                          child: _buildStyledField(
                            child: TextFormField(
                              controller: _priorityController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                labelText: 'tbr_priority'.tr(),
                                labelStyle: TextStyle(fontSize: 13),
                                isDense: true,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: _buildStyledField(
                            child: TextFormField(
                              controller: _tagsController,
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                labelText: 'tbr_tags'.tr(),
                                labelStyle: TextStyle(fontSize: 13),
                                isDense: true,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _buildStyledField(
                      child: TextFormField(
                        controller: _noteController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          labelText: 'tbr_note_label'.tr(),
                          labelStyle: TextStyle(fontSize: 13),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(LocaleKeys.cancel.tr()),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _save,
                    child: Text(LocaleKeys.save.tr()),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

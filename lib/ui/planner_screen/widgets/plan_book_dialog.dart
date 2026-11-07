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

    _startDate = widget.initialStartDate ?? item?.plannedStartDate ?? (widget.isPlanningFromWishlist ? DateTime.now() : null);
    _endDate = item?.plannedEndDate;
    _selectedBookId = item?.bookId;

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
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingBooks = false);
    }
  }

  @override
  void dispose() {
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
        const SnackBar(content: Text('Selecione primeiro a data de início.')),
      );
      return;
    }

    if (total == null || total <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe o total de páginas do livro para calcular.')),
      );
      return;
    }

    if (daily == null || daily <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe a meta de páginas por dia.')),
      );
      return;
    }

    final durationDays = (total / daily).ceil();
    setState(() {
      _endDate = _startDate!.add(Duration(days: durationDays > 0 ? durationDays - 1 : 0));
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Término calculado: ${dateFormat.format(_endDate!)} ($durationDays dias)'),
      ),
    );
  }

  void _keepDuration() {
    if (widget.item?.plannedStartDate == null || widget.item?.plannedEndDate == null) return;
    if (_startDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Defina uma nova data de início primeiro.')),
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
        content: Text('Duração mantida: ${originalDuration + 1} dias (Término: ${dateFormat.format(_endDate!)})'),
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

  void _onBookSelected(Book? book) {
    if (book == null) return;
    setState(() {
      _selectedBookId = book.id;
      _titleController.text = book.title;
      _authorController.text = book.author;
      if (book.pages != null && book.pages! > 0) {
        _totalPagesController.text = book.pages.toString();
      }
      if (book.tags != null && book.tags!.isNotEmpty) {
        _tagsController.text = book.tags!;
      }
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final isPlanned = _startDate != null && _endDate != null;
    final item = PlannerItem(
      id: widget.item?.id,
      bookId: _selectedBookId,
      title: _titleController.text.trim(),
      author: _authorController.text.trim().isNotEmpty ? _authorController.text.trim() : null,
      status: widget.isWishlistOnly
          ? 'wishlist'
          : (widget.item != null
              ? widget.item!.status
              : (widget.initialStatus ?? (isPlanned ? 'planned' : 'wishlist'))),
      priority: widget.isWishlistOnly ? 0 : (int.tryParse(_priorityController.text) ?? 0),
      note: widget.isWishlistOnly ? null : (_noteController.text.trim().isNotEmpty ? _noteController.text.trim() : null),
      plannedStartDate: widget.isWishlistOnly ? null : (isPlanned ? _startDate : null),
      plannedEndDate: widget.isWishlistOnly ? null : (isPlanned ? _endDate : null),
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
                          ? (widget.item == null ? 'Adicionar à Wishlist' : 'Editar Wishlist')
                          : (widget.item == null
                              ? 'Novo plano'
                              : (widget.isPlanningFromWishlist ? 'Planejar leitura' : 'Editar plano')),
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
                    // Campo 1: Nenhum (Entrada manual) / Livro do OpenReads
                    _buildStyledField(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          value: _selectedBookId,
                          isExpanded: true,
                          hint: const Text('Nenhum (Entrada manual)', style: TextStyle(fontSize: 13)),
                          items: [
                            const DropdownMenuItem<int>(
                              value: null,
                              child: Text('Nenhum (Entrada manual)', style: TextStyle(fontSize: 13)),
                            ),
                            ..._userBooks.map(
                              (b) => DropdownMenuItem<int>(
                                value: b.id,
                                child: Text(
                                  '${b.title}${b.author.isNotEmpty ? " — ${b.author}" : ""}',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            ),
                          ],
                          onChanged: (bookId) {
                            if (bookId == null) {
                              setState(() {
                                _selectedBookId = null;
                                if (widget.isWishlistOnly) {
                                  _titleController.clear();
                                  _authorController.clear();
                                }
                              });
                            } else {
                              final b = _userBooks.firstWhere((element) => element.id == bookId);
                              _onBookSelected(b);
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Campo 2: Título
                    _buildStyledField(
                      child: TextFormField(
                        controller: _titleController,
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          labelText: 'Título *',
                          labelStyle: TextStyle(fontSize: 13),
                          isDense: true,
                        ),
                        validator: (value) => (value == null || value.trim().isEmpty) ? 'O título é obrigatório.' : null,
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Campo 3: Autor
                    _buildStyledField(
                      child: TextFormField(
                        controller: _authorController,
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          labelText: 'Autor',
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
                                      _startDate != null ? dateFormat.format(_startDate!) : 'Data de início',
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
                                      _endDate != null ? dateFormat.format(_endDate!) : 'Data de fim',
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
                                labelText: 'Total de páginas',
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
                                labelText: 'Páginas por dia',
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
                          label: const Text('Calcular data de fim', style: TextStyle(fontSize: 12)),
                        ),
                        if (canKeepDuration)
                          TextButton.icon(
                            onPressed: _keepDuration,
                            icon: const Icon(Icons.timelapse_outlined, size: 16),
                            label: const Text('Manter duração', style: TextStyle(fontSize: 12)),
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
                                labelText: 'Prioridade',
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
                                labelText: 'Tags (vírgula)',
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
                          labelText: 'Anotações / Objetivo',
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

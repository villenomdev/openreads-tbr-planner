import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:openreads/database/database_controler.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/planner_item.dart';

class PlanBookDialog extends StatefulWidget {
  final PlannerItem? item;
  final DateTime? initialStartDate;
  final bool isPlanningFromWishlist;

  const PlanBookDialog({
    super.key,
    this.item,
    this.initialStartDate,
    this.isPlanningFromWishlist = false,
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

  final DateFormat _dateFormat = DateFormat('yyyy-MM-dd');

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

    _startDate = widget.initialStartDate ?? item?.plannedStartDate ?? DateTime.now();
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

    final daysNeeded = (total / daily).ceil();
    setState(() {
      _endDate = _startDate!.add(Duration(days: daysNeeded > 0 ? daysNeeded - 1 : 0));
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Término calculado: ${_dateFormat.format(_endDate!)} ($daysNeeded dias de leitura)'),
      ),
    );
  }

  void _keepDuration() {
    final original = widget.item;
    if (original?.plannedStartDate == null || original?.plannedEndDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não é possível manter duração: o item não possuía datas válidas anteriores.')),
      );
      return;
    }

    if (_startDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Defina a nova data de início para manter a duração.')),
      );
      return;
    }

    final originalDuration = original!.plannedEndDate!.difference(original.plannedStartDate!).inDays;
    if (originalDuration < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A duração original era inválida.')),
      );
      return;
    }

    setState(() {
      _endDate = _startDate!.add(Duration(days: originalDuration));
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Duração mantida: ${originalDuration + 1} dias (Término: ${_dateFormat.format(_endDate!)})'),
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
      status: isPlanned ? 'planned' : 'wishlist',
      priority: int.tryParse(_priorityController.text) ?? 0,
      note: _noteController.text.trim().isNotEmpty ? _noteController.text.trim() : null,
      plannedStartDate: isPlanned ? _startDate : null,
      plannedEndDate: isPlanned ? _endDate : null,
      dailyPages: int.tryParse(_dailyPagesController.text),
      totalPages: int.tryParse(_totalPagesController.text),
      tags: _tagsController.text.trim().isNotEmpty ? _tagsController.text.trim() : null,
      createdAt: widget.item?.createdAt,
    );

    Navigator.of(context).pop(item);
  }

  @override
  Widget build(BuildContext context) {
    final canKeepDuration = widget.item?.plannedStartDate != null && widget.item?.plannedEndDate != null;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                  const FaIcon(FontAwesomeIcons.calendarCheck, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.item == null
                          ? 'Adicionar ao Planejador'
                          : (widget.isPlanningFromWishlist ? 'Planejar Leitura' : 'Editar Planejamento'),
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(),
              Expanded(
                child: ListView(
                  children: [
                    if (_userBooks.isNotEmpty) ...[
                      DropdownButtonFormField<int>(
                        value: _selectedBookId,
                        decoration: const InputDecoration(
                          labelText: 'Vincular livro do Openreads (opcional)',
                          prefixIcon: Icon(Icons.book_outlined),
                          border: OutlineInputBorder(),
                        ),
                        isExpanded: true,
                        items: [
                          const DropdownMenuItem<int>(
                            value: null,
                            child: Text('Nenhum (Entrada manual)'),
                          ),
                          ..._userBooks.map(
                            (b) => DropdownMenuItem<int>(
                              value: b.id,
                              child: Text(
                                '${b.title}${b.author.isNotEmpty ? " — ${b.author}" : ""}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (bookId) {
                          if (bookId == null) {
                            setState(() => _selectedBookId = null);
                          } else {
                            final b = _userBooks.firstWhere((element) => element.id == bookId);
                            _onBookSelected(b);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: _titleController,
                      decoration: const InputDecoration(
                        labelText: 'Título do livro *',
                        prefixIcon: Icon(Icons.title),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) => (value == null || value.trim().isEmpty) ? 'Informe o título' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _authorController,
                      decoration: const InputDecoration(
                        labelText: 'Autor',
                        prefixIcon: Icon(Icons.person_outline),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => _selectDate(isStart: true),
                            borderRadius: BorderRadius.circular(8),
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Data Início',
                                prefixIcon: Icon(Icons.calendar_today, size: 18),
                                border: OutlineInputBorder(),
                              ),
                              child: Text(
                                _startDate != null ? _dateFormat.format(_startDate!) : 'Definir início',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            onTap: () => _selectDate(isStart: false),
                            borderRadius: BorderRadius.circular(8),
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Data Término',
                                prefixIcon: Icon(Icons.event, size: 18),
                                border: OutlineInputBorder(),
                              ),
                              child: Text(
                                _endDate != null ? _dateFormat.format(_endDate!) : 'Definir fim',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _totalPagesController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Total páginas',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: _dailyPagesController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Págs. por dia',
                              border: OutlineInputBorder(),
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
                        OutlinedButton.icon(
                          onPressed: _calculateEndDate,
                          icon: const Icon(Icons.calculate_outlined, size: 16),
                          label: const Text('Calcular término', style: TextStyle(fontSize: 12)),
                        ),
                        if (canKeepDuration)
                          OutlinedButton.icon(
                            onPressed: _keepDuration,
                            icon: const Icon(Icons.timelapse, size: 16),
                            label: const Text('Manter duração', style: TextStyle(fontSize: 12)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          flex: 1,
                          child: TextFormField(
                            controller: _priorityController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Prioridade',
                              prefixIcon: Icon(Icons.sort),
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: _tagsController,
                            decoration: const InputDecoration(
                              labelText: 'Tags (separadas por vírgula)',
                              prefixIcon: Icon(Icons.tag),
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _noteController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Anotações / Objetivo',
                        prefixIcon: Icon(Icons.note_alt_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(LocaleKeys.cancel.tr()),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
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

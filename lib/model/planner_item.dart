class PlannerItem {
  int? id;
  int? bookId;
  String title;
  String? author;
  String status; // 'wishlist', 'planned', 'finished', 'abandoned'
  int priority;
  String? note;
  DateTime? plannedStartDate;
  DateTime? plannedEndDate;
  int? dailyPages;
  int? totalPages;
  String? tags;
  DateTime createdAt;
  DateTime updatedAt;

  PlannerItem({
    this.id,
    this.bookId,
    required this.title,
    this.author,
    this.status = 'wishlist',
    this.priority = 0,
    this.note,
    this.plannedStartDate,
    this.plannedEndDate,
    this.dailyPages,
    this.totalPages,
    this.tags,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  bool get isPlanned => status == 'planned' && plannedStartDate != null && plannedEndDate != null;

  bool get isOverdue {
    if (status != 'planned' || plannedEndDate == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final end = DateTime(plannedEndDate!.year, plannedEndDate!.month, plannedEndDate!.day);
    return end.isBefore(today);
  }

  bool get isTodayActive {
    if (status != 'planned') return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    if (plannedStartDate != null && plannedEndDate != null) {
      final start = DateTime(plannedStartDate!.year, plannedStartDate!.month, plannedStartDate!.day);
      final end = DateTime(plannedEndDate!.year, plannedEndDate!.month, plannedEndDate!.day);
      return !today.isBefore(start) && !today.isAfter(end);
    } else if (plannedStartDate != null) {
      final start = DateTime(plannedStartDate!.year, plannedStartDate!.month, plannedStartDate!.day);
      return start.isAtSameMomentAs(today);
    }
    return false;
  }

  int get durationDays {
    if (plannedStartDate == null || plannedEndDate == null) return 0;
    return plannedEndDate!.difference(plannedStartDate!).inDays + 1;
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'book_id': bookId,
      'title': title,
      'author': author,
      'status': status,
      'priority': priority,
      'note': note,
      'planned_start_date': plannedStartDate?.toIso8601String(),
      'planned_end_date': plannedEndDate?.toIso8601String(),
      'daily_pages': dailyPages,
      'total_pages': totalPages,
      'tags': tags,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory PlannerItem.fromMap(Map<String, dynamic> map) {
    DateTime? parseRobustDate(dynamic val) {
      if (val == null) return null;
      if (val is int) {
        if (val <= 0) return null;
        return val > 10000000000
            ? DateTime.fromMillisecondsSinceEpoch(val)
            : DateTime.fromMillisecondsSinceEpoch(val * 1000);
      }
      final s = val.toString().trim();
      if (s.isEmpty || s.toLowerCase() == 'null') return null;

      final asInt = int.tryParse(s);
      if (asInt != null && asInt > 100000) {
        return asInt > 10000000000
            ? DateTime.fromMillisecondsSinceEpoch(asInt)
            : DateTime.fromMillisecondsSinceEpoch(asInt * 1000);
      }

      final iso = DateTime.tryParse(s);
      if (iso != null) return iso;

      final dmyMatch = RegExp(r'^(\d{1,2})[/\-](\d{1,2})[/\-](\d{4})').firstMatch(s);
      if (dmyMatch != null) {
        final d = int.tryParse(dmyMatch.group(1)!);
        final m = int.tryParse(dmyMatch.group(2)!);
        final y = int.tryParse(dmyMatch.group(3)!);
        if (d != null && m != null && y != null) {
          return DateTime(y, m, d);
        }
      }

      final ymdMatch = RegExp(r'^(\d{4})[/\-](\d{1,2})[/\-](\d{1,2})').firstMatch(s);
      if (ymdMatch != null) {
        final y = int.tryParse(ymdMatch.group(1)!);
        final m = int.tryParse(ymdMatch.group(2)!);
        final d = int.tryParse(ymdMatch.group(3)!);
        if (d != null && m != null && y != null) {
          return DateTime(y, m, d);
        }
      }

      return null;
    }

    dynamic findField(List<String> keys) {
      for (final key in keys) {
        for (final entry in map.entries) {
          if (entry.key.toLowerCase() == key.toLowerCase()) {
            final val = entry.value;
            if (val != null && val.toString().trim().isNotEmpty && val.toString().trim().toLowerCase() != 'null') {
              return val;
            }
          }
        }
      }
      return null;
    }

    final rawStatus = (findField(['status']) ?? 'wishlist').toString();
    String status = rawStatus;
    if (status == 'started' || status == 'paused' || status == 'inProgress' || status == '1') {
      status = 'planned';
    } else if (status == 'read' || status == '0') {
      status = 'finished';
    } else if (status == 'forLater' || status == '2') {
      status = 'wishlist';
    } else if (status == 'unfinished' || status == '3') {
      status = 'abandoned';
    }

    final plannedStart = parseRobustDate(findField(['planned_start_date', 'planned_start', 'plannedStartDate', 'plan_start']));
    final plannedEnd = parseRobustDate(findField(['planned_end_date', 'planned_end', 'plannedEndDate', 'plan_end']));
    final actualStart = parseRobustDate(findField(['actual_start_date', 'actual_start', 'actualStartDate', 'start_date', 'startDate', 'start']));
    final actualEnd = parseRobustDate(findField(['actual_end_date', 'actual_end', 'actualEndDate', 'finish_date', 'finishDate', 'end_date', 'endDate', 'finish', 'end']));
    final createdAt = parseRobustDate(findField(['created_at', 'date_added', 'createdAt', 'dateAdded']));
    final updatedAt = parseRobustDate(findField(['updated_at', 'date_modified', 'updatedAt', 'dateModified']));

    DateTime? startDate;
    DateTime? endDate;

    if (status == 'finished' || status == 'abandoned') {
      startDate = actualStart ?? plannedStart;
      endDate = actualEnd ?? plannedEnd;
      if (startDate != null && endDate == null && updatedAt != null && updatedAt.isAfter(startDate)) {
        endDate = updatedAt;
      } else if (startDate == null && endDate != null && createdAt != null && createdAt.isBefore(endDate)) {
        startDate = createdAt;
      } else if (startDate == null && endDate == null) {
        if (createdAt != null && updatedAt != null && !createdAt.isAtSameMomentAs(updatedAt)) {
          startDate = createdAt;
          endDate = updatedAt;
        } else {
          startDate = updatedAt ?? createdAt;
          endDate = updatedAt ?? createdAt;
        }
      }
    } else {
      startDate = plannedStart ?? actualStart;
      endDate = plannedEnd ?? actualEnd;
      if (startDate == null && endDate == null && status == 'planned') {
        if (createdAt != null && updatedAt != null && !createdAt.isAtSameMomentAs(updatedAt)) {
          startDate = createdAt;
          endDate = updatedAt;
        } else {
          startDate = createdAt ?? updatedAt;
          endDate = updatedAt ?? createdAt;
        }
      }
    }

    if (startDate != null && endDate == null) {
      endDate = startDate;
    } else if (startDate == null && endDate != null) {
      startDate = endDate;
    }

    if (startDate != null && endDate != null && startDate.isAfter(endDate)) {
      final temp = startDate;
      startDate = endDate;
      endDate = temp;
    }

    return PlannerItem(
      id: findField(['id']) as int?,
      bookId: findField(['book_id', 'bookId']) as int?,
      title: findField(['title'])?.toString() ?? '',
      author: findField(['author'])?.toString(),
      status: status,
      priority: (findField(['priority']) is int) ? (findField(['priority']) as int) : 0,
      note: findField(['note', 'notes'])?.toString(),
      plannedStartDate: startDate,
      plannedEndDate: endDate,
      dailyPages: findField(['daily_pages', 'dailyPages']) as int?,
      totalPages: (findField(['total_pages', 'totalPages', 'pages']) is int) ? (findField(['total_pages', 'totalPages', 'pages']) as int) : null,
      tags: findField(['tags'])?.toString(),
      createdAt: createdAt ?? DateTime.now(),
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  PlannerItem copyWith({
    int? id,
    int? bookId,
    String? title,
    String? author,
    String? status,
    int? priority,
    String? note,
    DateTime? plannedStartDate,
    DateTime? plannedEndDate,
    int? dailyPages,
    int? totalPages,
    String? tags,
  }) {
    return PlannerItem(
      id: id ?? this.id,
      bookId: bookId ?? this.bookId,
      title: title ?? this.title,
      author: author ?? this.author,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      note: note ?? this.note,
      plannedStartDate: plannedStartDate ?? this.plannedStartDate,
      plannedEndDate: plannedEndDate ?? this.plannedEndDate,
      dailyPages: dailyPages ?? this.dailyPages,
      totalPages: totalPages ?? this.totalPages,
      tags: tags ?? this.tags,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }
}

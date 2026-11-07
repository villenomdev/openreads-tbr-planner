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
    DateTime parseDate(dynamic val) {
      if (val == null) return DateTime.now();
      if (val is int) {
        // Unix epoch timestamp in seconds or milliseconds
        if (val > 10000000000) {
          return DateTime.fromMillisecondsSinceEpoch(val);
        } else {
          return DateTime.fromMillisecondsSinceEpoch(val * 1000);
        }
      }
      return DateTime.tryParse(val.toString()) ?? DateTime.now();
    }

    DateTime? parseNullableDate(dynamic val) {
      if (val == null) return null;
      if (val is int) {
        if (val > 10000000000) {
          return DateTime.fromMillisecondsSinceEpoch(val);
        } else {
          return DateTime.fromMillisecondsSinceEpoch(val * 1000);
        }
      }
      return DateTime.tryParse(val.toString());
    }

    return PlannerItem(
      id: map['id'] as int?,
      bookId: map['book_id'] as int?,
      title: map['title'] as String? ?? '',
      author: map['author'] as String?,
      status: map['status'] as String? ?? 'wishlist',
      priority: (map['priority'] is int) ? (map['priority'] as int) : 0,
      note: map['note'] as String?,
      plannedStartDate: parseNullableDate(map['planned_start_date']),
      plannedEndDate: parseNullableDate(map['planned_end_date']),
      dailyPages: map['daily_pages'] as int?,
      totalPages: map['total_pages'] as int?,
      tags: map['tags'] as String?,
      createdAt: parseDate(map['created_at']),
      updatedAt: parseDate(map['updated_at']),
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

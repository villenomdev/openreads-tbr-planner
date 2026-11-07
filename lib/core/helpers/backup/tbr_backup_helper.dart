import 'dart:io';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:openreads/core/helpers/backup/backup_general.dart';
import 'package:openreads/database/database_provider.dart';
import 'package:openreads/database/planner_controller.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/planner_item.dart';
import 'package:saf_stream/saf_stream.dart';
import 'package:saf_util/saf_util.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';

class TbrBackupHelper {
  static const String tbrFileName = 'tbr_planner.db';

  /// Exporta todos os planos para o arquivo tbr_planner.db (formato SQLite compatível com KOReader e Openreads)
  static Future<bool> exportTbrBackup(BuildContext context) async {
    try {
      final dbClient = DatabaseProvider.dbProvider;
      final currentDb = await dbClient.db;

      // Ensure planner table exists
      final plannerController = PlannerController();
      final planned = await plannerController.getPlannedItems();
      final wishlist = await plannerController.getWishlistItems();
      final finished = await plannerController.getArchiveItems();

      final allItems = [...planned, ...wishlist, ...finished];

      // Prepare temp SQLite file
      final tempExportFile = File('${appTempDirectory.path}/$tbrFileName');
      if (tempExportFile.existsSync()) {
        tempExportFile.deleteSync();
      }

      final exportDb = await openDatabase(tempExportFile.path, version: 1, onCreate: (db, version) async {
        // KOReader tbr_planner schema
        await db.execute('''
          CREATE TABLE IF NOT EXISTS tbr_items (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            author TEXT,
            doc_path TEXT,
            status TEXT NOT NULL,
            priority INTEGER NOT NULL DEFAULT 0,
            note TEXT,
            created_at INTEGER NOT NULL DEFAULT (strftime('%s','now')),
            updated_at INTEGER NOT NULL DEFAULT (strftime('%s','now')),
            planned_start_date TEXT,
            planned_end_date TEXT,
            actual_start_date TEXT,
            actual_end_date TEXT,
            source TEXT,
            snoozed_until_date TEXT,
            is_hidden INTEGER NOT NULL DEFAULT 0 CHECK(is_hidden IN (0,1)),
            CHECK (status IN ('wishlist','planned','started','paused','finished','abandoned'))
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS tbr_tags (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL UNIQUE
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS tbr_item_tags (
            item_id INTEGER NOT NULL REFERENCES tbr_items(id) ON DELETE CASCADE,
            tag_id INTEGER NOT NULL REFERENCES tbr_tags(id) ON DELETE CASCADE,
            PRIMARY KEY (item_id, tag_id)
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS tbr_settings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');

        // Openreads plannerTable schema
        await db.execute('''
          CREATE TABLE IF NOT EXISTS plannerTable (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            book_id INTEGER,
            title TEXT NOT NULL,
            author TEXT,
            status TEXT NOT NULL,
            priority INTEGER NOT NULL DEFAULT 0,
            note TEXT,
            planned_start_date TEXT,
            planned_end_date TEXT,
            daily_pages INTEGER,
            total_pages INTEGER,
            tags TEXT,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
      });

      // Insert all items
      for (final item in allItems) {
        // Insert into plannerTable
        await exportDb.insert('plannerTable', item.toMap());

        // Insert into tbr_items
        final createdSeconds = item.createdAt != null
            ? (item.createdAt!.millisecondsSinceEpoch ~/ 1000)
            : (DateTime.now().millisecondsSinceEpoch ~/ 1000);
        final updatedSeconds = item.updatedAt != null
            ? (item.updatedAt!.millisecondsSinceEpoch ~/ 1000)
            : (DateTime.now().millisecondsSinceEpoch ~/ 1000);

        final startDateStr = item.plannedStartDate != null
            ? dateFormat.format(item.plannedStartDate!)
            : null;
        final endDateStr = item.plannedEndDate != null
            ? dateFormat.format(item.plannedEndDate!)
            : null;

        String koreaderStatus = item.status;
        if (!['wishlist', 'planned', 'started', 'paused', 'finished', 'abandoned'].contains(koreaderStatus)) {
          koreaderStatus = 'planned';
        }

        final tbrItemId = await exportDb.insert('tbr_items', {
          'title': item.title,
          'author': item.author,
          'doc_path': null,
          'status': koreaderStatus,
          'priority': item.priority,
          'note': item.note,
          'created_at': createdSeconds,
          'updated_at': updatedSeconds,
          'planned_start_date': startDateStr,
          'planned_end_date': endDateStr,
          'actual_start_date': startDateStr,
          'actual_end_date': item.status == 'finished' ? endDateStr : null,
          'source': 'openreads',
          'is_hidden': 0,
        });

        if (item.tags != null && item.tags!.trim().isNotEmpty) {
          final tagNames = item.tags!.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty);
          for (final tagName in tagNames) {
            await exportDb.rawInsert(
              'INSERT OR IGNORE INTO tbr_tags (name) VALUES (?)',
              [tagName],
            );
            final tagRows = await exportDb.query('tbr_tags', where: 'name = ?', whereArgs: [tagName], limit: 1);
            if (tagRows.isNotEmpty) {
              final tagId = tagRows.first['id'] as int;
              await exportDb.rawInsert(
                'INSERT OR IGNORE INTO tbr_item_tags (item_id, tag_id) VALUES (?, ?)',
                [tbrItemId, tagId],
              );
            }
          }
        }
      }

      await exportDb.close();

      // Offer saving via SAF or share
      bool savedToDir = false;
      if (Platform.isAndroid) {
        try {
          final safUtil = SafUtil();
          final safStream = SafStream();
          final selectedDir = await safUtil.pickDirectory(writePermission: true);

          if (selectedDir != null) {
            final bytes = tempExportFile.readAsBytesSync();
            await safStream.writeFileBytes(
              selectedDir.uri,
              tbrFileName,
              'application/x-sqlite3',
              bytes,
            );
            savedToDir = true;
          }
        } catch (_) {}
      }

      if (!savedToDir) {
        await SharePlus.instance.share(ShareParams(
          files: [XFile(tempExportFile.path)],
          subject: tbrFileName,
        ));
      }

      BackupGeneral.showInfoSnackbar('Backup exportado com sucesso ($tbrFileName)!');
      return true;
    } catch (e) {
      BackupGeneral.showInfoSnackbar('Erro ao exportar backup: $e');
      return false;
    }
  }

  /// Importa planos a partir de um arquivo tbr_planner.db selecionado pelo usuário
  static Future<int> importTbrBackup(BuildContext context) async {
    try {
      File? importedFile;

      if (Platform.isAndroid) {
        try {
          final safUtil = SafUtil();
          final picked = await safUtil.pickFile();
          if (picked != null) {
            final safStream = SafStream();
            final tempImportFile = File('${appTempDirectory.path}/temp_imported_tbr.db');
            if (tempImportFile.existsSync()) {
              tempImportFile.deleteSync();
            }

            // 1. Lê bytes diretamente (mais estável para URIs de arquivo/content provider)
            try {
              final bytes = await safStream.readFileBytes(picked.uri);
              if (bytes.isNotEmpty) {
                tempImportFile.writeAsBytesSync(bytes);
              }
            } catch (_) {}

            // 2. Fallback com stream caso readFileBytes não retorne bytes
            if (!tempImportFile.existsSync() || tempImportFile.lengthSync() == 0) {
              final sink = tempImportFile.openWrite();
              try {
                final stream = await safStream.readFileStream(picked.uri);
                await for (final chunk in stream) {
                  sink.add(chunk);
                }
              } finally {
                await sink.flush();
                await sink.close();
              }
            }

            if (tempImportFile.existsSync() && tempImportFile.lengthSync() > 0) {
              importedFile = tempImportFile;
            }
          }
        } catch (_) {}
      }

      if (importedFile == null) {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.any,
          withData: true,
        );
        if (result != null && result.files.isNotEmpty) {
          final picked = result.files.single;
          if (picked.bytes != null && picked.bytes!.isNotEmpty) {
            final tempImportFile = File('${appTempDirectory.path}/temp_imported_tbr.db');
            tempImportFile.writeAsBytesSync(picked.bytes!);
            importedFile = tempImportFile;
          } else if (picked.path != null) {
            final f = File(picked.path!);
            if (f.existsSync() && f.lengthSync() > 0) {
              importedFile = f;
            }
          }
        }
      }

      if (importedFile == null || !importedFile.existsSync() || importedFile.lengthSync() == 0) {
        return 0;
      }

      final importDb = await openDatabase(importedFile.path, readOnly: true);

      final tablesResult = await importDb.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'",
      );
      final tableNames = tablesResult.map((r) => r['name'] as String).toSet();

      // Localização insensível a maiúsculas/minúsculas das tabelas suportadas
      String? plannerTableName;
      String? tbrTableName;
      String? booksTableName;
      String? genericTableWithTitle;

      for (final table in tableNames) {
        final lower = table.toLowerCase();
        if (lower == 'plannertable' || lower == 'planner_table' || lower == 'planner' || lower == 'plans') {
          plannerTableName = table;
          break;
        }
      }

      for (final table in tableNames) {
        final lower = table.toLowerCase();
        if (lower == 'tbr_items' || lower == 'tbr_item' || lower == 'tbr' || lower == 'tbrs') {
          tbrTableName = table;
          break;
        }
      }

      for (final table in tableNames) {
        final lower = table.toLowerCase();
        if (lower == 'bookstable' || lower == 'books_table' || lower == 'books') {
          booksTableName = table;
          break;
        }
      }

      // Se não encontrou pelo nome exato, inspeciona as colunas de cada tabela
      if (plannerTableName == null && tbrTableName == null && booksTableName == null) {
        for (final table in tableNames) {
          if (table.startsWith('sqlite_') || table == 'android_metadata') continue;
          try {
            final cols = (await importDb.rawQuery('PRAGMA table_info("$table")'))
                .map((c) => c['name']?.toString().toLowerCase())
                .toSet();
            if (cols.contains('title')) {
              if (cols.contains('planned_start_date') || cols.contains('daily_pages') || cols.contains('total_pages')) {
                plannerTableName = table;
                break;
              } else if (cols.contains('actual_start_date') || cols.contains('doc_path')) {
                tbrTableName = table;
                break;
              } else if (cols.contains('author') || cols.contains('status')) {
                genericTableWithTitle = table;
                break;
              }
            }
          } catch (_) {}
        }
      }

      DateTime? parseTbrDate(dynamic val) {
        if (val == null) return null;
        if (val is int) {
          return val > 10000000000
              ? DateTime.fromMillisecondsSinceEpoch(val)
              : DateTime.fromMillisecondsSinceEpoch(val * 1000);
        }
        final s = val.toString().trim();
        final asInt = int.tryParse(s);
        if (asInt != null && asInt > 100000) {
          return asInt > 10000000000
              ? DateTime.fromMillisecondsSinceEpoch(asInt)
              : DateTime.fromMillisecondsSinceEpoch(asInt * 1000);
        }
        return DateTime.tryParse(s);
      }

      int count = 0;
      final plannerController = PlannerController();

      if (plannerTableName != null) {
        final rows = await importDb.query(plannerTableName);
        for (final row in rows) {
          final item = PlannerItem.fromMap(row);
          if (item.title.trim().isEmpty) continue;

          DateTime? start = item.plannedStartDate;
          DateTime? end = item.plannedEndDate;
          if (start == null && end == null) {
            if (item.status == 'planned' || item.status == 'finished') {
              start = item.updatedAt;
              end = item.updatedAt;
            }
          } else {
            start = start ?? end;
            end = end ?? start;
          }

          await plannerController.createPlannerItem(PlannerItem(
            bookId: item.bookId,
            title: item.title,
            author: item.author,
            status: item.status,
            priority: item.priority,
            note: item.note,
            plannedStartDate: start,
            plannedEndDate: end,
            dailyPages: item.dailyPages,
            totalPages: item.totalPages,
            tags: item.tags,
          ));
          count++;
        }
      } else if (tbrTableName != null) {
        // Mapeamento de tags se as tabelas existirem
        final Map<int, List<String>> itemTagsMap = {};
        final lowerTables = tableNames.map((t) => t.toLowerCase()).toSet();
        if (lowerTables.contains('tbr_item_tags') && lowerTables.contains('tbr_tags')) {
          try {
            final tagRows = await importDb.rawQuery('''
              SELECT it.item_id, t.name
              FROM tbr_item_tags it
              JOIN tbr_tags t ON it.tag_id = t.id
            ''');
            for (final r in tagRows) {
              final itemId = r['item_id'] as int?;
              final tagName = r['name']?.toString();
              if (itemId != null && tagName != null) {
                itemTagsMap.putIfAbsent(itemId, () => []).add(tagName);
              }
            }
          } catch (_) {}
        }

        final rows = await importDb.query(tbrTableName);
        for (final row in rows) {
          final title = row['title']?.toString() ?? '';
          if (title.trim().isEmpty) continue;

          final author = row['author']?.toString();
          String status = row['status']?.toString() ?? 'wishlist';
          if (status == 'started' || status == 'paused') {
            status = 'planned';
          }

          final priority = (row['priority'] is int) ? (row['priority'] as int) : 0;
          final note = row['note']?.toString();

          final createdDate = parseTbrDate(row['created_at']);
          final updatedDate = parseTbrDate(row['updated_at']);

          DateTime? startDate = parseTbrDate(row['planned_start_date'] ?? row['actual_start_date']);
          DateTime? endDate = parseTbrDate(row['planned_end_date'] ?? row['actual_end_date']);

          if (startDate == null && endDate == null) {
            final fallbackDate = updatedDate ?? createdDate;
            if (status == 'planned' || status == 'finished') {
              startDate = fallbackDate;
              endDate = fallbackDate;
            }
          } else {
            startDate = startDate ?? endDate;
            endDate = endDate ?? startDate;
          }

          if (status == 'wishlist' && (startDate != null || endDate != null)) {
            status = 'planned';
          }

          final itemId = row['id'] as int?;
          String? tagsStr;
          if (itemId != null && itemTagsMap.containsKey(itemId)) {
            tagsStr = itemTagsMap[itemId]!.join(', ');
          }

          await plannerController.createPlannerItem(PlannerItem(
            title: title,
            author: author,
            status: status,
            priority: priority,
            note: note,
            plannedStartDate: startDate,
            plannedEndDate: endDate,
            tags: tagsStr,
          ));
          count++;
        }
      } else if (booksTableName != null || genericTableWithTitle != null) {
        final target = booksTableName ?? genericTableWithTitle!;
        final rows = await importDb.query(target);
        for (final row in rows) {
          final title = row['title']?.toString() ?? '';
          if (title.trim().isEmpty) continue;

          final author = row['author']?.toString();
          final note = row['notes']?.toString() ?? row['note']?.toString();
          final tags = row['tags']?.toString();
          final pages = row['pages'] as int? ?? row['total_pages'] as int?;

          String status = 'wishlist';
          final rawStatus = row['status'];
          if (rawStatus == 0 || rawStatus == '0' || rawStatus == 'read' || rawStatus == 'finished') {
            status = 'finished';
          } else if (rawStatus == 1 || rawStatus == '1' || rawStatus == 'inProgress' || rawStatus == 'planned') {
            status = 'planned';
          } else if (rawStatus == 2 || rawStatus == '2' || rawStatus == 'forLater' || rawStatus == 'wishlist') {
            status = 'wishlist';
          } else if (rawStatus == 3 || rawStatus == '3' || rawStatus == 'unfinished' || rawStatus == 'abandoned') {
            status = 'abandoned';
          }

          final bookId = row['id'] as int?;

          await plannerController.createPlannerItem(PlannerItem(
            bookId: bookId,
            title: title,
            author: author,
            status: status,
            priority: 0,
            note: note,
            totalPages: pages,
            tags: tags,
          ));
          count++;
        }
      } else {
        await importDb.close();
        final foundTables = tableNames.where((t) => !t.startsWith('sqlite_')).join(', ');
        BackupGeneral.showInfoSnackbar(
          foundTables.isEmpty
              ? 'Arquivo de banco vazio ou corrompido (nenhuma tabela encontrada).'
              : 'Nenhuma tabela compatível encontrada (tabelas encontradas: $foundTables).',
        );
        return 0;
      }

      await importDb.close();
      try {
        if (importedFile.path.contains('temp_imported_tbr')) {
          importedFile.deleteSync();
        }
      } catch (_) {}

      BackupGeneral.showInfoSnackbar('$count planos importados com sucesso!');
      return count;
    } catch (e) {
      BackupGeneral.showInfoSnackbar('Erro ao importar backup: $e');
      return 0;
    }
  }
}

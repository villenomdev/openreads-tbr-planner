import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:archive/archive_io.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/constants/constants.dart';
import 'package:openreads/logic/cubit/backup_progress_cubit.dart';
import 'package:openreads/ui/home_screen/home_screen.dart';
import 'package:saf_stream/saf_stream.dart';
import 'package:saf_util/saf_util.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as path;
import 'package:blurhash_dart/blurhash_dart.dart' as blurhash_dart;
import 'package:image/image.dart' as img;

import 'package:openreads/core/helpers/backup/backup.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/bloc/challenge_bloc/challenge_bloc.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/book_from_backup_v3.dart';
import 'package:openreads/model/year_from_backup_v3.dart';
import 'package:openreads/model/yearly_challenge.dart';

class BackupImport {
  static restoreLocalBackupLegacyStorage(BuildContext context) async {
    final tmpDir = appTempDirectory.absolute;
    _deleteTmpData(tmpDir);

    try {
      final archivePath = await BackupGeneral.openFilePicker(context);
      if (archivePath == null) return;

      // Extract archive directly from disk to prevent OutOfMemoryError on large backups
      await _safeExtractArchive(archivePath, tmpDir.path);

      final infoFile = File('${tmpDir.path}/info.txt');
      int? version;
      if (infoFile.existsSync()) {
        final lines = infoFile.readAsStringSync().split('\n');
        for (var line in lines) {
          line = line.trim();
          if (line.toLowerCase().startsWith('backup version:')) {
            final parts = line.split(':');
            if (parts.length > 1) {
              version = int.tryParse(parts[1].trim());
            }
          }
        }
      }

      if (version == 5 || File('${tmpDir.path}/books.backup').existsSync()) {
        await _restoreBackupFromExtractedDir(context, tmpDir);
      } else if (File('${tmpDir.path}/books.sql').existsSync()) {
        await _restoreBackupVersion3Extracted(context, tmpDir);
      } else {
        BackupGeneral.showInfoSnackbar(LocaleKeys.backup_not_valid.tr());
        return;
      }

      BackupGeneral.showInfoSnackbar(LocaleKeys.restore_successfull.tr());

      if (context.mounted) {
        Navigator.of(context).pop();
        Navigator.of(context).pop();
      }
    } catch (e) {
      BackupGeneral.showInfoSnackbar(e.toString());
    }
  }

  static Future restoreLocalBackup(BuildContext context) async {
    final tmpDir = appTempDirectory.absolute;
    _deleteTmpData(tmpDir);

    try {
      if (Platform.isAndroid) {
        final safStream = SafStream();
        final safUtil = SafUtil();

        final pickedFile = await safUtil.pickFile();

        if (pickedFile == null) {
          return;
        }

        // Stream file from SAF URI directly to a temporary file on disk.
        // This avoids allocating 90MB+ directly into Dalvik heap memory (OutOfMemoryError).
        final tempZipFile = File('${tmpDir.path}/temp_restore_archive.zip');
        if (tempZipFile.existsSync()) {
          tempZipFile.deleteSync();
        }

        bool streamOk = false;
        try {
          final sink = tempZipFile.openWrite();
          try {
            final stream = await safStream.readFileStream(pickedFile.uri);
            await for (final chunk in stream) {
              sink.add(chunk);
            }
          } finally {
            await sink.flush();
            await sink.close();
          }
          if (tempZipFile.existsSync() && tempZipFile.lengthSync() > 0) {
            streamOk = true;
          }
        } catch (_) {}

        if (!streamOk) {
          try {
            final bytes = await safStream.readFileBytes(pickedFile.uri);
            if (bytes.isNotEmpty) {
              tempZipFile.writeAsBytesSync(bytes);
            }
          } catch (_) {}
        }

        // Extract directly from disk into tmpDir
        await _safeExtractArchive(tempZipFile.path, tmpDir.path);

        try {
          if (tempZipFile.existsSync()) {
            tempZipFile.deleteSync();
          }
        } catch (_) {}

        final infoFile = File('${tmpDir.path}/info.txt');
        int? version;
        if (infoFile.existsSync()) {
          final lines = infoFile.readAsStringSync().split('\n');
          for (var line in lines) {
            line = line.trim();
            if (line.toLowerCase().startsWith('backup version:')) {
              final parts = line.split(':');
              if (parts.length > 1) {
                version = int.tryParse(parts[1].trim());
              }
            }
          }
        }

        if (version == 5 || File('${tmpDir.path}/books.backup').existsSync()) {
          await _restoreBackupFromExtractedDir(context, tmpDir);
        } else if (File('${tmpDir.path}/books.sql').existsSync()) {
          await _restoreBackupVersion3Extracted(context, tmpDir);
        } else {
          BackupGeneral.showInfoSnackbar(LocaleKeys.backup_not_valid.tr());
          return;
        }
      } else if (Platform.isIOS) {
        FilePickerResult? result = await FilePicker.platform.pickFiles(
          withData: false,
        );

        if (result == null || result.files.isEmpty || result.files.single.path == null) {
          return;
        }

        final filePath = result.files.single.path!;
        await _safeExtractArchive(filePath, tmpDir.path);

        if (File('${tmpDir.path}/books.backup').existsSync()) {
          await _restoreBackupFromExtractedDir(context, tmpDir);
        } else if (File('${tmpDir.path}/books.sql').existsSync()) {
          await _restoreBackupVersion3Extracted(context, tmpDir);
        } else {
          BackupGeneral.showInfoSnackbar(LocaleKeys.backup_not_valid.tr());
          return;
        }
      } else {
        return;
      }

      BackupGeneral.showInfoSnackbar(LocaleKeys.restore_successfull.tr());

      if (context.mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const HomeScreen()),
          (Route<dynamic> route) => false,
        );
      }
    } catch (e) {
      BackupGeneral.showInfoSnackbar(e.toString());
    }
  }

  static Future<void> _safeExtractArchive(String archivePath, String targetDirPath) async {
    try {
      await extractFileToDisk(archivePath, targetDirPath);
    } catch (_) {
      try {
        final inputStream = InputFileStream(archivePath);
        final archive = ZipDecoder().decodeBuffer(inputStream);
        extractArchiveToDisk(archive, targetDirPath);
        await inputStream.close();
      } catch (_) {
        try {
          final bytes = File(archivePath).readAsBytesSync();
          final archive = ZipDecoder().decodeBytes(bytes);
          extractArchiveToDisk(archive, targetDirPath);
        } catch (_) {}
      }
    }
  }

  static Future<void> _restoreBackupFromExtractedDir(
    BuildContext context,
    Directory tmpPath,
  ) async {
    final booksBackupFile = File('${tmpPath.path}/books.backup');
    if (!booksBackupFile.existsSync()) {
      throw Exception('Arquivo books.backup não encontrado');
    }

    String booksData = booksBackupFile.readAsStringSync();
    booksData = booksData.replaceAll('}|||||{', '}@@@@@{');
    final bookStrings = booksData.split('@@@@@');

    await bookCubit.removeAllBooks();

    // Index all cover images in tmpPath (supports subdirectories and various extensions)
    final Map<String, File> coverFilesMap = {};
    try {
      final entities = tmpPath.listSync(recursive: true);
      for (final entity in entities) {
        if (entity is File) {
          final fileName = path.basename(entity.path).toLowerCase();
          final baseName = path.basenameWithoutExtension(entity.path).toLowerCase();
          coverFilesMap[fileName] = entity;
          coverFilesMap[baseName] = entity;
        }
      }
    } catch (_) {}

    for (var bookString in bookStrings) {
      if (bookString.trim().isEmpty) continue;
      try {
        final rawJson = jsonDecode(bookString);
        final newBook = Book.fromJSON(rawJson);
        File? coverFile;
        final Uint8List? embeddedCover = newBook.cover;

        if (newBook.id != null) {
          final idStr = newBook.id.toString().toLowerCase();
          coverFile = coverFilesMap['$idStr.jpg'] ??
              coverFilesMap['$idStr.jpeg'] ??
              coverFilesMap['$idStr.png'] ??
              coverFilesMap['$idStr.webp'] ??
              coverFilesMap[idStr];
        }

        // Também pesquisa por ISBN se não achou por ID
        if (coverFile == null && newBook.isbn != null && newBook.isbn!.trim().isNotEmpty) {
          final isbnClean = newBook.isbn!.trim().toLowerCase();
          coverFile = coverFilesMap['$isbnClean.jpg'] ??
              coverFilesMap['$isbnClean.jpeg'] ??
              coverFilesMap['$isbnClean.png'] ??
              coverFilesMap[isbnClean];
        }

        // Também pesquisa por título se não achou
        if (coverFile == null && newBook.title.trim().isNotEmpty) {
          final titleClean = newBook.title.trim().toLowerCase();
          coverFile = coverFilesMap['$titleClean.jpg'] ??
              coverFilesMap['$titleClean.png'] ??
              coverFilesMap[titleClean];
        }

        Uint8List? coverBytes;
        if (coverFile != null && coverFile.existsSync()) {
          newBook.hasCover = true;
          try {
            coverBytes = coverFile.readAsBytesSync();
          } catch (_) {}
        } else if (embeddedCover != null && embeddedCover.isNotEmpty) {
          newBook.hasCover = true;
          coverBytes = embeddedCover;
        }
        newBook.cover = null;

        final bookID = await bookCubit.addBook(
          newBook,
          refreshBooks: false,
          cover: coverBytes,
        );

        if (coverBytes != null && coverBytes.isNotEmpty) {
          try {
            File('${appDocumentsDirectory.path}/$bookID.jpg').writeAsBytesSync(coverBytes);
            if (newBook.id != null && newBook.id != bookID) {
              File('${appDocumentsDirectory.path}/${newBook.id}.jpg').writeAsBytesSync(coverBytes);
            }
          } catch (_) {}
        } else if (coverFile != null && coverFile.existsSync()) {
          try {
            coverFile.copySync('${appDocumentsDirectory.path}/$bookID.jpg');
            if (newBook.id != null && newBook.id != bookID) {
              coverFile.copySync('${appDocumentsDirectory.path}/${newBook.id}.jpg');
            }
          } catch (_) {}
        }
      } catch (e) {
        BackupGeneral.showInfoSnackbar(e.toString());
      }
    }

    // Copia também quaisquer outras imagens de capas extraídas no tmpPath diretamente para appDocumentsDirectory
    for (final entry in coverFilesMap.entries) {
      if (entry.key.endsWith('.jpg') ||
          entry.key.endsWith('.jpeg') ||
          entry.key.endsWith('.png') ||
          entry.key.endsWith('.webp')) {
        try {
          final dest = File('${appDocumentsDirectory.path}/${entry.key}');
          if (!dest.existsSync()) {
            entry.value.copySync(dest.path);
          }
        } catch (_) {}
      }
    }

    await bookCubit.getAllBooksByStatus();
    await bookCubit.getAllBooks();

    await _restoreChallengeTargetsV4(context, tmpPath);
  }

  static Future<void> _restoreBackupVersion3Extracted(
    BuildContext context,
    Directory tmpPath,
  ) async {
    final booksDB = await openDatabase(path.join(tmpPath.path, 'books.sql'));
    final result = await booksDB.query("Book");

    final List<BookFromBackupV3> books = result.isNotEmpty
        ? result.map((item) => BookFromBackupV3.fromJson(item)).toList()
        : [];

    final booksCount = books.length;
    int restoredBooks = 0;

    context
        .read<BackupProgressCubit>()
        .updateString('$restoredBooks/$booksCount ${LocaleKeys.restored.tr()}');

    await bookCubit.removeAllBooks();

    for (var book in books) {
      await _addBookFromBackupV3(context, book);

      restoredBooks += 1;
      context.read<BackupProgressCubit>().updateString(
          '$restoredBooks/$booksCount ${LocaleKeys.restored.tr()}');
    }

    bookCubit.getAllBooksByStatus();
    bookCubit.getAllBooks();

    await _restoreChallengeTargetsFromBackup3(context, tmpPath);
  }

  static _restoreBackupVersion5(
    BuildContext context,
    Uint8List archiveBytes,
    Directory tmpPath,
  ) async {
    final decoder = ZipDecoder();
    final archive = decoder.decodeBytes(archiveBytes);

    extractArchiveToDisk(archive, tmpPath.path);

    String? booksData;
    booksData = File('${tmpPath.path}/books.backup').readAsStringSync();

    // First backups of v2 used ||||| as separation between books,
    // That caused problems because this is as well a separator for tags
    // Now @@@@@ is a separator for books but some backups may need below line
    booksData = booksData.replaceAll('}|||||{', '}@@@@@{');

    final bookStrings = booksData.split('@@@@@');

    await bookCubit.removeAllBooks();

    for (var bookString in bookStrings) {
      try {
        final newBook = Book.fromJSON(jsonDecode(bookString));
        File? coverFile;

        if (newBook.hasCover) {
          coverFile = File('${tmpPath.path}/${newBook.id}.jpg');

          // Making sure cover is not stored in the Book object
          newBook.cover = null;
        }

        bookCubit.addBook(
          newBook,
          refreshBooks: false,
          cover: coverFile?.readAsBytesSync(),
        );
      } catch (e) {
        BackupGeneral.showInfoSnackbar(e.toString());
      }
    }

    bookCubit.getAllBooksByStatus();
    bookCubit.getAllBooks();

    // No changes in challenges since v4 so we can use the v4 method
    // ignore: use_build_context_synchronously
    await _restoreChallengeTargetsV4(context, tmpPath);
  }

  static _restoreBackupVersion4(
    BuildContext context, {
    String? archivePath,
    Uint8List? archiveFile,
    required Directory tmpPath,
  }) async {
    late Uint8List archiveBytes;

    if (archivePath != null) {
      archiveBytes = File(archivePath).readAsBytesSync();
    } else if (archiveFile != null) {
      archiveBytes = archiveFile;
    } else {
      return;
    }

    final archive = ZipDecoder().decodeBytes(archiveBytes);
    extractArchiveToDisk(archive, tmpPath.path);

    var booksData = File('${tmpPath.path}/books.backup').readAsStringSync();

    // First backups of v2 used ||||| as separation between books,
    // That caused problems because this is as well a separator for tags
    // Now @@@@@ is a separator for books but some backups may need below line
    booksData = booksData.replaceAll('}|||||{', '}@@@@@{');

    final books = booksData.split('@@@@@');
    final booksCount = books.length;
    int restoredBooks = 0;

    context
        .read<BackupProgressCubit>()
        .updateString('$restoredBooks/$booksCount ${LocaleKeys.restored.tr()}');

    await bookCubit.removeAllBooks();

    for (var book in books) {
      try {
        final newBook = Book.fromJSON(jsonDecode(book));

        Uint8List? cover;
        if (newBook.cover != null) {
          cover = newBook.cover;
          newBook.hasCover = true;
          newBook.cover = null;
        }

        await bookCubit.addBook(
          newBook,
          refreshBooks: false,
          cover: cover,
        );

        restoredBooks++;

        // ignore: use_build_context_synchronously
        context.read<BackupProgressCubit>().updateString(
            '$restoredBooks/$booksCount ${LocaleKeys.restored.tr()}');
      } catch (e) {
        BackupGeneral.showInfoSnackbar(e.toString());
      }
    }

    await Future.delayed(const Duration(milliseconds: 500));

    bookCubit.getAllBooksByStatus();
    bookCubit.getAllBooks();

    // ignore: use_build_context_synchronously
    await _restoreChallengeTargetsV4(context, tmpPath);
  }

  static _restoreBackupVersion3(
    BuildContext context, {
    String? archivePath,
    Uint8List? archiveFile,
    required Directory tmpPath,
  }) async {
    late Uint8List archiveBytes;
    try {
      if (archivePath != null) {
        archiveBytes = File(archivePath).readAsBytesSync();
      } else if (archiveFile != null) {
        archiveBytes = archiveFile;
      } else {
        return;
      }

      final archive = ZipDecoder().decodeBytes(archiveBytes);

      extractArchiveToDisk(archive, tmpPath.path);

      final booksDB = await openDatabase(path.join(tmpPath.path, 'books.sql'));
      final result = await booksDB.query("Book");

      final List<BookFromBackupV3> books = result.isNotEmpty
          ? result.map((item) => BookFromBackupV3.fromJson(item)).toList()
          : [];

      final booksCount = books.length;
      int restoredBooks = 0;

      // ignore: use_build_context_synchronously
      context.read<BackupProgressCubit>().updateString(
          '$restoredBooks/$booksCount ${LocaleKeys.restored.tr()}');

      await bookCubit.removeAllBooks();

      for (var book in books) {
        // ignore: use_build_context_synchronously
        await _addBookFromBackupV3(context, book);

        restoredBooks += 1;
        // ignore: use_build_context_synchronously
        context.read<BackupProgressCubit>().updateString(
            '$restoredBooks/$booksCount ${LocaleKeys.restored.tr()}');
      }

      bookCubit.getAllBooksByStatus();
      bookCubit.getAllBooks();

      // ignore: use_build_context_synchronously
      await _restoreChallengeTargetsFromBackup3(context, tmpPath);

      await Future.delayed(const Duration(seconds: 2));
    } catch (e) {
      BackupGeneral.showInfoSnackbar(e.toString());
    }
  }

  static _restoreChallengeTargetsFromBackup3(
      BuildContext context, Directory tmpPath) async {
    if (!context.mounted) return;
    if (!File(path.join(tmpPath.path, 'years.sql')).existsSync()) return;

    final booksDB = await openDatabase(path.join(tmpPath.path, 'years.sql'));
    final result = await booksDB.query("Year");

    final List<YearFromBackupV3>? years = result.isNotEmpty
        ? result.map((item) => YearFromBackupV3.fromJson(item)).toList()
        : null;

    if (!context.mounted) return;
    BlocProvider.of<ChallengeBloc>(context).add(
      const RemoveAllChallengesEvent(),
    );

    String newChallenges = '';

    if (years == null) return;

    for (var year in years) {
      if (newChallenges.isEmpty) {
        if (year.year != null) {
          final newJson = json
              .encode(YearlyChallenge(
                year: int.parse(year.year!),
                books: year.yearChallengeBooks,
                pages: year.yearChallengePages,
              ).toJSON())
              .toString();

          newChallenges = [
            newJson,
          ].join('|||||');
        }
      } else {
        final splittedNewChallenges = newChallenges.split('|||||');

        final newJson = json
            .encode(YearlyChallenge(
              year: int.parse(year.year!),
              books: year.yearChallengeBooks,
              pages: year.yearChallengePages,
            ).toJSON())
            .toString();

        splittedNewChallenges.add(newJson);

        newChallenges = splittedNewChallenges.join('|||||');
      }
    }

    BlocProvider.of<ChallengeBloc>(context).add(
      RestoreChallengesEvent(
        challenges: newChallenges,
      ),
    );
  }

  static Future<void> _addBookFromBackupV3(
      BuildContext context, BookFromBackupV3 book) async {
    final blurHash = await compute(_generateBlurHash, book.bookCoverImg);
    final newBook = Book.fromBookFromBackupV3(book, blurHash);

    Uint8List? cover;
    if (newBook.cover != null) {
      cover = newBook.cover;
      newBook.hasCover = true;
      newBook.cover = null;
    }

    bookCubit.addBook(
      newBook,
      refreshBooks: false,
      cover: cover,
    );
  }

  static String? _generateBlurHash(Uint8List? cover) {
    if (cover == null) return null;

    return blurhash_dart.BlurHash.encode(
      img.decodeImage(cover)!,
      numCompX: Constants.blurHashX,
      numCompY: Constants.blurHashY,
    ).hash;
  }

  static _restoreChallengeTargetsV4(
    BuildContext context,
    Directory tmpPath,
  ) async {
    if (!context.mounted) return;

    if (File('${tmpPath.path}/challenges.backup').existsSync()) {
      final challengesData =
          File('${tmpPath.path}/challenges.backup').readAsStringSync();

      BlocProvider.of<ChallengeBloc>(context).add(
        const RemoveAllChallengesEvent(),
      );

      BlocProvider.of<ChallengeBloc>(context).add(
        RestoreChallengesEvent(
          challenges: challengesData,
        ),
      );
    } else {
      BlocProvider.of<ChallengeBloc>(context).add(
        const RemoveAllChallengesEvent(),
      );
    }
  }

  // Open the info.txt file and check the backup version
  static int? _checkInfoFileVersion(Uint8List? backupFile, Directory tmpDir) {
    if (backupFile == null) return null;

    try {
      final archive = ZipDecoder().decodeBytes(backupFile);
      extractArchiveToDisk(archive, tmpDir.path);

      final infoFile = File('${tmpDir.path}/info.txt');
      if (infoFile.existsSync()) {
        final infoFileContent = infoFile.readAsStringSync();
        final lines = infoFileContent.split('\n');

        for (var line in lines) {
          line = line.trim();
          if (line.toLowerCase().startsWith('backup version:')) {
            final parts = line.split(':');
            if (parts.length > 1) {
              final ver = int.tryParse(parts[1].trim());
              if (ver != null) return ver;
            }
          }
        }
      }

      if (File('${tmpDir.path}/books.backup').existsSync()) {
        return 5;
      }

      if (File('${tmpDir.path}/books.sql').existsSync()) {
        return 3;
      }
    } catch (_) {
      return null;
    }

    return null;
  }

  static _deleteTmpData(Directory tmpDir) {
    if (File('${tmpDir.path}/books.backup').existsSync()) {
      File('${tmpDir.path}/books.backup').deleteSync();
    }

    if (File('${tmpDir.path}/challenges.backup').existsSync()) {
      File('${tmpDir.path}/challenges.backup').deleteSync();
    }
  }
}

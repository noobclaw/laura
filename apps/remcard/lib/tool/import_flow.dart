import 'dart:io';
import 'dart:isolate';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../core/l10n.dart';
import 'apkg_import.dart';
import 'import_deck.dart';


/// Localized, actionable text for each way an import can fail. Every case
/// tells the user what to do next, not just that it failed.
String importProblemText(ImportException e) {
  switch (e.problem) {
    case ImportProblem.emptyFile:
      return tr(zh: '这个文件是空的。', en: 'This file is empty.');
    case ImportProblem.noCards:
      return tr(
        zh: '没有读到任何卡片。请确认每一行至少有两列:正面、背面'
            '(用逗号、分号或 Tab 分隔)。',
        en: 'No cards were found. Each row needs at least two columns — '
            'front and back — separated by a comma, semicolon or tab.',
      );
    case ImportProblem.notAnApkg:
      return tr(
        zh: '这不是一个有效的 Anki 牌组包(.apkg)。',
        en: 'This is not a valid Anki deck package (.apkg).',
      );
    case ImportProblem.newApkgFormat:
      return tr(
        zh: '这个 .apkg 是新版 Anki 的压缩格式,手机上暂时读不了。\n\n'
            '在 Anki 桌面版导出时勾选「支持旧版 Anki」,或改为导出「笔记(文本)」'
            '后再导入即可。',
        en: 'This .apkg uses the newer compressed Anki format, which cannot '
            'be read on the phone yet.\n\nIn Anki desktop, export with '
            '"Support older Anki versions" ticked, or export "Notes in Plain '
            'Text" instead, then import that.',
      );
    case ImportProblem.badDatabase:
      return tr(
        zh: '牌组包里的数据库无法读取,文件可能已损坏。',
        en: 'The database inside this package could not be read; the file '
            'may be damaged.',
      );
    case ImportProblem.unreadable:
      final d = e.detail;
      return tr(
        zh: '无法读取这个文件。${d == null ? '' : '\n\n$d'}',
        en: 'This file could not be read.${d == null ? '' : '\n\n$d'}',
      );
  }
}

/// A parsed file, ready to preview and import.
class ParsedImport {
  const ParsedImport({required this.fileName, required this.result, required this.suggestedName, this.deckCount = 1});

  final String fileName;
  final ImportResult result;
  final String suggestedName;
  final int deckCount;
}

/// Picks a CSV / TSV / .apkg file and parses it on the phone. Returns null
/// when the user cancels; throws [ImportException] on unusable files.
Future<ParsedImport?> pickAndParse() async {
  // FileType.any on purpose: filtering by extension hides .apkg on Android
  // (no registered MIME type) and .tsv on some pickers. We validate content.
  final FilePickerResult? picked;
  try {
    picked = await FilePicker.platform.pickFiles(type: FileType.any);
  } catch (_) {
    // Picker failure or denied access: say so instead of failing silently.
    throw ImportException(ImportProblem.unreadable);
  }
  if (picked == null || picked.files.isEmpty) return null;
  final file = picked.files.single;
  final path = file.path;
  if (path == null) throw ImportException(ImportProblem.unreadable);
  return parseImportFile(path, file.name);
}

/// Parses a picked file ([name] decides CSV/TSV versus .apkg). Also the
/// entry point of the on-device feature test, which cannot drive the system
/// document picker. Throws [ImportException] on unusable files.
Future<ParsedImport> parseImportFile(String path, String name) async {
  final fallback = tr(zh: '导入的牌组', en: 'Imported deck');
  try {
    if (name.toLowerCase().endsWith('.apkg')) {
      final apkg = await _readApkgOffMain(path, (await getTemporaryDirectory()).path);
      return ParsedImport(
        fileName: name,
        result: apkg.result,
        suggestedName: apkg.suggestedName ?? deckNameFromFileName(name, fallback),
        deckCount: apkg.deckCount,
      );
    }
    final result = await _parseTextOffMain(path);
    return ParsedImport(fileName: name, result: result, suggestedName: deckNameFromFileName(name, fallback));
  } on ImportException {
    rethrow;
  } catch (e) {
    throw ImportException(ImportProblem.unreadable, '$e');
  }
}

// Large decks (a 100 MB AnkiWeb medical deck) take seconds to unzip, query
// and parse; on the UI isolate that froze the "Reading the deck…" screen and
// risked the watchdog. Top-level so the isolate closures capture only paths.
Future<ApkgDeck> _readApkgOffMain(String path, String scratch) =>
    Isolate.run(() => readApkg(path, Directory(scratch)));

Future<ImportResult> _parseTextOffMain(String path) => Isolate.run(
    () async => parseDelimitedCards(decodeTextBytes(await File(path).readAsBytes())));

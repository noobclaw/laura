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
      return tr(zh: '这个文件是空的。', en: 'This file is empty.', zht: '這個檔案是空的。', ja: 'このファイルは空です。', ko: '빈 파일입니다.', de: 'Diese Datei ist leer.', fr: 'Ce fichier est vide.', es: 'Este archivo está vacío.', pt: 'Este arquivo está vazio.', it: 'Questo file è vuoto.');
    case ImportProblem.noCards:
      return tr(
        zh: '没有读到任何卡片。请确认每一行至少有两列:正面、背面'
            '(用逗号、分号或 Tab 分隔)。',
        en: 'No cards were found. Each row needs at least two columns — '
            'front and back — separated by a comma, semicolon or tab.',
        zht: '沒有讀到任何卡片。每一列至少要有兩欄:正面和背面,以逗號、分號或 Tab 分隔。',
        ja: 'カードが見つかりません。各行に表と裏の2列以上が必要です(カンマ・セミコロン・タブ区切り)。',
        ko: '카드를 찾지 못했습니다. 각 줄에 앞면과 뒷면, 최소 두 열이 쉼표·세미콜론·탭으로 구분되어 있어야 합니다.',
        de: 'Keine Karten gefunden. Jede Zeile braucht mindestens zwei Spalten – Vorder- und Rückseite –, getrennt durch Komma, Semikolon oder Tab.',
        fr: 'Aucune carte trouvée. Chaque ligne doit avoir au moins deux colonnes (recto et verso) séparées par une virgule, un point-virgule ou une tabulation.',
        es: 'No se encontraron tarjetas. Cada fila necesita al menos dos columnas (anverso y reverso) separadas por coma, punto y coma o tabulador.',
        pt: 'Nenhum cartão encontrado. Cada linha precisa de pelo menos duas colunas (frente e verso) separadas por vírgula, ponto e vírgula ou tab.',
        it: 'Nessuna carta trovata. Ogni riga deve avere almeno due colonne (fronte e retro) separate da virgola, punto e virgola o tab.',
      );
    case ImportProblem.notAnApkg:
      return tr(
        zh: '这不是一个有效的 Anki 牌组包(.apkg)。',
        en: 'This is not a valid Anki deck package (.apkg).',
        zht: '這不是有效的 Anki 牌組包(.apkg)。',
        ja: '有効な Anki デッキパッケージ(.apkg)ではありません。',
        ko: '올바른 Anki 덱 패키지(.apkg)가 아닙니다.',
        de: 'Das ist kein gültiges Anki-Stapelpaket (.apkg).',
        fr: 'Ce n’est pas un paquet Anki valide (.apkg).',
        es: 'No es un paquete de mazo de Anki válido (.apkg).',
        pt: 'Não é um pacote de baralho Anki válido (.apkg).',
        it: 'Non è un pacchetto di mazzo Anki valido (.apkg).',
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
        zht: '這個 .apkg 使用新版 Anki 的壓縮格式,目前還無法在手機上讀取。\n\n請在 Anki 桌面版匯出時勾選「支援舊版 Anki」,或改為匯出「純文字筆記」,再匯入那個檔案。',
        ja: 'この .apkg は新しい圧縮形式の Anki で作られており、まだスマホでは読めません。\n\nAnki デスクトップ版で「古いバージョンの Anki をサポート」にチェックして書き出すか、「プレーンテキストのノート」として書き出してから読み込んでください。',
        ko: '이 .apkg는 새 압축 형식의 Anki 파일이라 아직 휴대폰에서 읽을 수 없습니다.\n\nAnki 데스크톱에서 ‘이전 Anki 버전 지원’을 체크해 내보내거나, ‘일반 텍스트 노트’로 내보낸 뒤 가져오세요.',
        de: 'Diese .apkg nutzt das neuere komprimierte Anki-Format, das auf dem Handy noch nicht lesbar ist.\n\nExportiere in Anki am Computer mit „Ältere Anki-Versionen unterstützen“ oder als „Notizen als Klartext“ und importiere diese Datei.',
        fr: 'Ce .apkg utilise le nouveau format compressé d’Anki, que le téléphone ne sait pas encore lire.\n\nDans Anki sur ordinateur, exportez en cochant « Compatible avec les anciennes versions d’Anki », ou exportez « Notes en texte brut », puis importez ce fichier.',
        es: 'Este .apkg usa el formato comprimido nuevo de Anki, que aún no se puede leer en el móvil.\n\nEn Anki de escritorio, exporta marcando «Compatible con versiones antiguas de Anki» o exporta «Notas en texto plano» e importa ese archivo.',
        pt: 'Este .apkg usa o formato compactado novo do Anki, que ainda não pode ser lido no celular.\n\nNo Anki para computador, exporte marcando “Suporte a versões antigas do Anki” ou exporte “Notas em texto simples” e importe esse arquivo.',
        it: 'Questo .apkg usa il nuovo formato compresso di Anki, che sul telefono non si può ancora leggere.\n\nIn Anki per computer esporta spuntando «Supporta versioni precedenti di Anki», oppure esporta «Note in testo semplice», poi importa quel file.',
      );
    case ImportProblem.badDatabase:
      return tr(
        zh: '牌组包里的数据库无法读取,文件可能已损坏。',
        en: 'The database inside this package could not be read; the file '
            'may be damaged.',
        zht: '無法讀取牌組包裡的資料庫,檔案可能已損壞。',
        ja: 'パッケージ内のデータベースを読み込めません。ファイルが壊れている可能性があります。',
        ko: '패키지 안의 데이터베이스를 읽을 수 없습니다. 파일이 손상되었을 수 있습니다.',
        de: 'Die Datenbank in diesem Paket ist nicht lesbar; die Datei ist eventuell beschädigt.',
        fr: 'La base de données de ce paquet est illisible ; le fichier est peut-être endommagé.',
        es: 'No se pudo leer la base de datos del paquete; el archivo puede estar dañado.',
        pt: 'Não foi possível ler o banco de dados do pacote; o arquivo pode estar danificado.',
        it: 'Impossibile leggere il database del pacchetto; il file potrebbe essere danneggiato.',
      );
    case ImportProblem.unreadable:
      final d = e.detail;
      return tr(
        zh: '无法读取这个文件。${d == null ? '' : '\n\n$d'}',
        en: 'This file could not be read.${d == null ? '' : '\n\n$d'}',
        zht: '無法讀取這個檔案。${d == null ? '' : '\n\n$d'}',
        ja: 'このファイルを読み込めません。${d == null ? '' : '\n\n$d'}',
        ko: '이 파일을 읽을 수 없습니다.${d == null ? '' : '\n\n$d'}',
        de: 'Diese Datei konnte nicht gelesen werden.${d == null ? '' : '\n\n$d'}',
        fr: 'Impossible de lire ce fichier.${d == null ? '' : '\n\n$d'}',
        es: 'No se pudo leer este archivo.${d == null ? '' : '\n\n$d'}',
        pt: 'Não foi possível ler este arquivo.${d == null ? '' : '\n\n$d'}',
        it: 'Impossibile leggere questo file.${d == null ? '' : '\n\n$d'}',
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
  final fallback = tr(zh: '导入的牌组', en: 'Imported deck', zht: '匯入的牌組', ja: '読み込んだデッキ', ko: '가져온 덱', de: 'Importierter Stapel', fr: 'Paquet importé', es: 'Mazo importado', pt: 'Baralho importado', it: 'Mazzo importato');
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

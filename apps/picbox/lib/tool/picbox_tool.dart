import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/branding.dart';
import 'engine/picker.dart';
import 'engine/output.dart';
import 'engine/resize_math.dart';
import 'models.dart';
import 'store.dart';
import 'tool_module.dart';
import 'ui/ds_tokens.dart';
import 'ui/ds_widgets.dart';
import 'ui/result_screen.dart';
import 'ui/settings_screen.dart';
import 'ui/compress_screen.dart';
import 'ui/convert_screen.dart';
import 'ui/crop_screen.dart';
import 'ui/metadata_screen.dart';
import 'ui/resize_screen.dart';
import 'ui/watermark_screen.dart';
import 'ui/widgets.dart';

/// The image toolbox: the six-tile tool board is the home screen's hero and
/// its navigation; Pro rows live in Settings. Everything else lives behind
/// the tool screens.
class PicboxTool extends ToolModule {
  PicboxTool() {
    // Leftovers from a run that was interrupted (crash, force-quit). Once per
    // launch — not on every home rebuild (a language change rebuilds it).
    WorkDirs.clearAll();
  }

  final PicboxStore store = PicboxStore();

  @override
  Widget buildHome(BuildContext context) => _Home(store: store);

}

class _Home extends StatefulWidget {
  const _Home({required this.store});
  final PicboxStore store;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  final ImageImporter _importer = ImageImporter();
  bool _picking = false;

  PicboxStore get store => widget.store;

  void _open(ToolKind k) {
    final s = store;
    final Widget page = switch (k) {
      ToolKind.compress => CompressScreen(store: s),
      ToolKind.resize => ResizeScreen(store: s),
      ToolKind.convert => ConvertScreen(store: s),
      ToolKind.crop => CropScreen(store: s),
      ToolKind.metadata => MetadataScreen(store: s),
      ToolKind.watermark => WatermarkScreen(store: s),
    };
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  /// Photos first: pick, then choose what they need.
  Future<void> _pickFirst() async {
    if (_picking) return;
    setState(() => _picking = true);
    final r = await _importer.pickFromLibrary(limit: pickLimit(store));
    if (!mounted) return;
    setState(() => _picking = false);
    if (r.error != null) {
      showNotice(
        context,
        r.error!,
        action: r.permissionDenied ? SnackBarAction(label: tr(zh: '去设置', en: 'Settings', zht: '前往設定', ja: '設定を開く', ko: '설정 열기', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'), onPressed: openSystemSettings) : null,
      );
    } else if (r.skipped.isNotEmpty) {
      showNotice(context, '${tr(zh: '已跳过', en: 'Skipped', zht: '已略過', ja: 'スキップ', ko: '건너뜀', de: 'Übersprungen', fr: 'Ignorées', es: 'Omitidas', pt: 'Ignoradas', it: 'Saltate')} ${r.skipped.length}: ${r.skipped.first}${r.skipped.length > 1 ? ' …' : ''}');
    }
    if (r.images.isEmpty) return;
    final c = DsColors.of(context);
    final k = await dsSheet<ToolKind>(
      context,
      title: tr(zh: '这 ${r.images.length} 张需要什么?', en: 'What do these ${r.images.length} photos need?', zht: '這 ${r.images.length} 張需要什麼處理?', ja: 'この${r.images.length}枚をどうしますか?', ko: '이 사진 ${r.images.length}장, 무엇을 할까요?', de: 'Was brauchen diese ${r.images.length} Fotos?', fr: 'Que faire de ces ${r.images.length} photos ?', es: '¿Qué necesitan estas ${r.images.length} fotos?', pt: 'Do que estas ${r.images.length} fotos precisam?', it: 'Cosa serve a queste ${r.images.length} foto?'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
        for (final t in _tiles)
          DsRow(
            title: t.$2(),
            leading: Icon(t.$3, color: c.ink, size: 20),
            trailing: Icon(Icons.chevron_right, color: c.muted),
            onTap: () => Navigator.pop(ctx, t.$1),
          ),
      ]),
    );
    if (k == null || !mounted) return;
    store.setPendingImages(r.images);
    _open(k);
  }

  static final List<(ToolKind, String Function(), IconData)> _tiles = [
    (ToolKind.compress, () => tr(zh: '压缩到指定大小', en: 'Compress to size', zht: '壓縮到指定大小', ja: '容量を指定して圧縮', ko: '용량 지정 압축', de: 'Auf Zielgröße komprimieren', fr: 'Compresser à une taille', es: 'Comprimir a un tamaño', pt: 'Comprimir para um tamanho', it: 'Comprimi a una dimensione'), Icons.close_fullscreen),
    (ToolKind.resize, () => tr(zh: '缩放与转换', en: 'Resize & convert', zht: '縮放與轉換', ja: 'リサイズ・変換', ko: '크기 조정·변환', de: 'Skalieren & konvertieren', fr: 'Redimensionner et convertir', es: 'Redimensionar y convertir', pt: 'Redimensionar e converter', it: 'Ridimensiona e converti'), Icons.photo_size_select_large),
    (ToolKind.convert, () => tr(zh: 'HEIC 转 JPG', en: 'HEIC to JPG', zht: 'HEIC 轉 JPG', ja: 'HEIC を JPG に', ko: 'HEIC를 JPG로', de: 'HEIC in JPG', fr: 'HEIC en JPG', es: 'HEIC a JPG', pt: 'HEIC para JPG', it: 'Da HEIC a JPG'), Icons.drive_file_move_outline),
    (ToolKind.crop, () => tr(zh: '裁剪与旋转', en: 'Crop & rotate', zht: '裁切與旋轉', ja: '切り抜き・回転', ko: '자르기·회전', de: 'Zuschneiden & drehen', fr: 'Recadrer et pivoter', es: 'Recortar y girar', pt: 'Cortar e girar', it: 'Ritaglia e ruota'), Icons.crop),
    (ToolKind.metadata, () => tr(zh: '去除 EXIF / GPS', en: 'Remove EXIF / GPS', zht: '移除 EXIF / GPS', ja: 'EXIF / GPS を削除', ko: 'EXIF / GPS 제거', de: 'EXIF / GPS entfernen', fr: 'Supprimer EXIF / GPS', es: 'Quitar EXIF / GPS', pt: 'Remover EXIF / GPS', it: 'Rimuovi EXIF / GPS'), Icons.shield_outlined),
    (ToolKind.watermark, () => tr(zh: '水印', en: 'Watermark', zht: '浮水印', ja: '透かし', ko: '워터마크', de: 'Wasserzeichen', fr: 'Filigrane', es: 'Marca de agua', pt: 'Marca d’água', it: 'Filigrana'), Icons.approval_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => Column(children: [
            SizedBox(
              height: 56,
              child: Row(children: [
                const SizedBox(width: 24),
                Expanded(child: Text(Branding.appName, style: display(20, FontWeight.w600, color: c.ink))),
                IconButton(
                  tooltip: tr(zh: '设置', en: 'Settings', zht: '前往設定', ja: '設定を開く', ko: '설정 열기', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store))),
                  icon: Icon(Icons.more_horiz, color: c.muted),
                ),
                const SizedBox(width: 8),
              ]),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
                children: [
                  Text(tr(zh: '这些照片需要什么?', en: 'What do these photos need?', zht: '這些照片需要什麼處理?', ja: 'この写真をどうしますか?', ko: '이 사진들, 무엇을 할까요?', de: 'Was brauchen diese Fotos?', fr: 'Que faire de ces photos ?', es: '¿Qué necesitan estas fotos?', pt: 'Do que estas fotos precisam?', it: 'Cosa serve a queste foto?'), style: display(30, FontWeight.w700, height: 34, color: c.ink)),
                  const SizedBox(height: 10),
                  Text(tr(zh: '先选照片,或先选工具。', en: 'Pick photos first, or start with a tool.', zht: '先選照片,或先選工具。', ja: '先に写真を選ぶか、ツールを選んでください。', ko: '사진을 먼저 고르거나 도구부터 고르세요.', de: 'Erst Fotos wählen – oder mit einem Werkzeug beginnen.', fr: 'Choisissez des photos, ou commencez par un outil.', es: 'Elige fotos o empieza por una herramienta.', pt: 'Escolha fotos ou comece por uma ferramenta.', it: 'Scegli le foto o parti da uno strumento.'), style: sys(13, FontWeight.w400, color: c.muted)),
                  const SizedBox(height: 18),
                  _Grid(tiles: _tiles, onOpen: _open),
                  if (store.lastBatch.isNotEmpty) ...[
                    const SizedBox(height: 26),
                    _LastBatch(store: store, onOpen: () {
                      final res = store.lastResults;
                      final k = store.lastKind;
                      if (res == null || k == null) return;
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => ResultScreen(meta: ToolMeta.of(k), results: res, cancelled: false),
                      ));
                    }),
                  ],
                  const SizedBox(height: 14),
                  Text(
                    tr(zh: '完全离线 · 结果在保存前只是临时文件', en: 'Fully offline · results stay temporary until saved', zht: '完全離線 · 結果在儲存前只是暫存檔', ja: '完全オフライン · 保存するまで結果は一時ファイル', ko: '완전 오프라인 · 저장 전까지 결과는 임시 파일', de: 'Komplett offline · Ergebnisse bleiben temporär bis zum Speichern', fr: 'Hors ligne · résultats temporaires jusqu’à l’enregistrement', es: 'Sin conexión · los resultados son temporales hasta guardarlos', pt: 'Totalmente offline · resultados ficam temporários até salvar', it: 'Offline · risultati temporanei finché non li salvi'),
                    style: sys(11, FontWeight.w400, color: c.muted),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 6, 24, 10),
              child: DsButton(
                label: _picking ? tr(zh: '正在打开相册…', en: 'Opening Photos…', zht: '正在開啟相簿…', ja: '写真を開いています…', ko: '사진 보관함 여는 중…', de: 'Fotos werden geöffnet …', fr: 'Ouverture de Photos…', es: 'Abriendo Fotos…', pt: 'Abrindo Fotos…', it: 'Apertura di Foto…') : tr(zh: '选择照片', en: 'Pick photos', zht: '選擇照片', ja: '写真を選ぶ', ko: '사진 선택', de: 'Fotos wählen', fr: 'Choisir des photos', es: 'Elegir fotos', pt: 'Escolher fotos', it: 'Scegli foto'),
                icon: Icons.photo_outlined,
                onPressed: _picking ? null : _pickFirst,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.tiles, required this.onOpen});
  final List<(ToolKind, String Function(), IconData)> tiles;
  final ValueChanged<ToolKind> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget tile((ToolKind, String Function(), IconData) t) => Expanded(
          child: Semantics(
            button: true,
            child: InkWell(
              onTap: () => onOpen(t.$1),
              child: Container(
                height: 92,
                padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(t.$3, size: 20, color: c.ink),
                  const Spacer(),
                  Text(t.$2(), maxLines: 2, overflow: TextOverflow.ellipsis, style: sys(14, FontWeight.w600, color: c.ink)),
                ]),
              ),
            ),
          ),
        );
    Widget rule() => Container(height: 1.5, color: c.ink);
    return Container(
      decoration: BoxDecoration(border: Border.all(color: c.ink, width: 1.5)),
      child: Column(children: [
        for (var i = 0; i < tiles.length; i += 2) ...[
          if (i > 0) rule(),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              tile(tiles[i]),
              Container(width: 1.5, color: c.ink),
              tile(tiles[i + 1]),
            ]),
          ),
        ],
      ]),
    );
  }
}

class _LastBatch extends StatelessWidget {
  const _LastBatch({required this.store, required this.onOpen});
  final PicboxStore store;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final before = store.lastBatch.fold<int>(0, (a, e) => a + e.$1);
    final after = store.lastBatch.fold<int>(0, (a, e) => a + e.$2);
    final saved = before - after;
    final pct = before == 0 ? 0 : (saved / before * 100).round();
    final n = store.lastBatch.length;
    final kind = store.lastKind;
    final header = Row(children: [
      Expanded(child: Text(tr(zh: '上一批', en: 'Last batch', zht: '上一批', ja: '前回の処理', ko: '지난 작업', de: 'Letzter Stapel', fr: 'Dernier lot', es: 'Último lote', pt: 'Último lote', it: 'Ultimo lotto'), style: display(20, FontWeight.w700, color: c.ink))),
      if (store.lastResults != null)
        DsLink(label: tr(zh: '打开结果', en: 'Open results', zht: '開啟結果', ja: '結果を開く', ko: '결과 열기', de: 'Ergebnisse öffnen', fr: 'Voir les résultats', es: 'Ver resultados', pt: 'Ver resultados', it: 'Apri risultati'), onPressed: onOpen),
    ]);
    // Only compression / resizing are about size; other tools say what they did.
    if (kind != null && !isSizeTool(kind)) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        header,
        const SizedBox(height: 6),
        Row(children: [
          Icon(ToolMeta.of(kind).icon, size: 20, color: c.ink),
          const SizedBox(width: 10),
          Expanded(child: Text(doneHeadline(kind, n), style: display(20, FontWeight.w600, color: c.ink, tabular: true))),
        ]),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      header,
      const SizedBox(height: 6),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Text(
            saved >= 0 ? '−${formatBytes(saved)}' : '+${formatBytes(-saved)}',
            style: display(26, FontWeight.w700, color: c.ink, tabular: true),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          color: c.soft,
          child: Text(
            tr(zh: '${pct >= 0 ? '−' : '+'}${pct.abs()}% · $n 张', en: '${pct >= 0 ? '−' : '+'}${pct.abs()}% · $n ${n == 1 ? 'photo' : 'photos'}', zht: '${pct >= 0 ? '−' : '+'}${pct.abs()}% · $n 張', ja: '${pct >= 0 ? '−' : '+'}${pct.abs()}% · $n枚', ko: '${pct >= 0 ? '−' : '+'}${pct.abs()}% · $n장', de: '${pct >= 0 ? '−' : '+'}${pct.abs()} % · $n ${n == 1 ? 'Foto' : 'Fotos'}', fr: '${pct >= 0 ? '−' : '+'}${pct.abs()} % · $n ${n <= 1 ? 'photo' : 'photos'}', es: '${pct >= 0 ? '−' : '+'}${pct.abs()} % · $n ${n == 1 ? 'foto' : 'fotos'}', pt: '${pct >= 0 ? '−' : '+'}${pct.abs()}% · $n ${n == 1 ? 'foto' : 'fotos'}', it: '${pct >= 0 ? '−' : '+'}${pct.abs()}% · $n foto'),
            style: sys(11, FontWeight.w600, color: c.accent, tabular: true),
          ),
        ),
      ]),
      const SizedBox(height: 12),
      ByteBars(pairs: store.lastBatch.take(5).toList()),
    ]);
  }
}

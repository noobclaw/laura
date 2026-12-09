import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../export.dart';
import '../geo_format.dart';
import '../models.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'gallery_screen.dart';

/// Share one stamped photo; a failure is shown, never swallowed.
Future<void> _shareOne(BuildContext context, FieldStampStore store, StampPhoto photo, Rect origin) async {
  try {
    await sharePhotos([photo], store, origin: origin);
  } catch (e) {
    if (context.mounted) dsToast(context, tr(zh: '分享失败：$e', en: 'Share failed: $e', zht: '分享失敗：$e', ja: '共有できませんでした: $e', ko: '공유 실패: $e', de: 'Teilen fehlgeschlagen: $e', fr: 'Échec du partage : $e', es: 'No se pudo compartir: $e', pt: 'Falha ao compartilhar: $e', it: 'Condivisione non riuscita: $e'), long: true);
  }
}

/// Pixel size of a photo file, once decoded.
class _PhotoSize extends StatefulWidget {
  const _PhotoSize({required this.file, required this.builder});
  final File file;
  final Widget Function(Size? size) builder;

  @override
  State<_PhotoSize> createState() => _PhotoSizeState();
}

class _PhotoSizeState extends State<_PhotoSize> {
  Size? _size;
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener((info, _) {
    if (mounted) setState(() => _size = Size(info.image.width.toDouble(), info.image.height.toDouble()));
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stream?.removeListener(_listener);
    _stream = FileImage(widget.file).resolve(createLocalImageConfiguration(context))..addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_size);
}

/// Right after capture: the photo exactly as stored, stamp and all.
class StampedPhotoScreen extends StatelessWidget {
  const StampedPhotoScreen({super.key, required this.store, required this.photo});
  final FieldStampStore store;
  final StampPhoto photo;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final file = File(store.photoPath(photo.fileName));
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(
        title: tr(zh: '已盖章的照片', en: 'Stamped photo', zht: '已蓋章的照片', ja: 'スタンプ済みの写真', ko: '스탬프가 찍힌 사진', de: 'Gestempeltes Foto', fr: 'Photo tamponnée', es: 'Foto con sello', pt: 'Foto carimbada', it: 'Foto timbrata'),
        trailing: Builder(
          builder: (btn) => IconButton(
            tooltip: tr(zh: '分享', en: 'Share', zht: '分享', ja: '共有', ko: '공유', de: 'Teilen', fr: 'Partager', es: 'Compartir', pt: 'Compartilhar', it: 'Condividi'),
            onPressed: () => _shareOne(context, store, photo, shareOriginOf(btn)),
            icon: Icon(Icons.ios_share, color: c.ink),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Text(tr(zh: '这就是写进照片像素的内容', en: 'What is saved to the photo’s pixels', zht: '這就是寫進照片像素的內容', ja: '写真の画素に保存される内容', ko: '사진 픽셀에 저장되는 내용', de: 'Das wird in die Pixel geschrieben', fr: 'Ce qui est inscrit dans les pixels', es: 'Lo que se guarda en los píxeles', pt: 'O que fica gravado nos pixels', it: 'Ciò che viene salvato nei pixel'), style: sys(13, FontWeight.w400, color: c.muted)),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(DsRadius.control),
              child: file.existsSync()
                  ? Image.file(file, fit: BoxFit.contain, excludeFromSemantics: true)
                  : AspectRatio(aspectRatio: 3 / 4, child: ColoredBox(color: c.line)),
            ),
            const SizedBox(height: 18),
            DsNote(
              text: tr(zh: '高对比的底色，在亮的混凝土和暗的阴影上都看得清。', en: 'High-contrast backing, legible against bright concrete and dark shadows.', zht: '高對比的底色，在亮的混凝土和暗的陰影上都看得清。', ja: '高コントラストの背景で、明るいコンクリートでも暗い影でも読めます。', ko: '고대비 배경이라 밝은 콘크리트나 어두운 그늘에서도 잘 보입니다.', de: 'Kontrastreicher Hintergrund, lesbar auf hellem Beton und im Schatten.', fr: 'Fond très contrasté, lisible sur béton clair comme dans l’ombre.', es: 'Fondo de alto contraste, legible sobre hormigón claro y en la sombra.', pt: 'Fundo de alto contraste, legível no concreto claro e na sombra.', it: 'Sfondo ad alto contrasto, leggibile sul cemento chiaro e all’ombra.'),
            ),
            const SizedBox(height: 18),
            _PhotoSize(
              file: file,
              builder: (size) => Text(
                '${photoLabel(store, photo)}${size == null ? '' : ' · ${size.width.toInt()} × ${size.height.toInt()}'}',
                style: narrow(14, FontWeight.w400, color: c.muted),
              ),
            ),
            const SizedBox(height: 2),
            Text(tr(zh: '原始水印拍摄后不能再修改。', en: 'The original stamp cannot be edited afterwards.', zht: '原始浮水印拍攝後不能再修改。', ja: '撮影後にスタンプを編集することはできません。', ko: '촬영 후에는 스탬프를 수정할 수 없습니다.', de: 'Der Stempel lässt sich danach nicht mehr ändern.', fr: 'Le tampon ne peut plus être modifié ensuite.', es: 'El sello no se puede editar después.', pt: 'O carimbo não pode ser editado depois.', it: 'Il timbro non si può modificare in seguito.'), style: sys(13, FontWeight.w400, color: c.muted)),
          ],
        ),
      ),
    );
  }
}

/// One photo: the stamped image, every recorded value, the inspection note,
/// Share and Delete.
class PhotoScreen extends StatefulWidget {
  const PhotoScreen({super.key, required this.store, required this.photo});
  final FieldStampStore store;
  final StampPhoto photo;

  @override
  State<PhotoScreen> createState() => _PhotoScreenState();
}

class _PhotoScreenState extends State<PhotoScreen> {
  late final TextEditingController _note = TextEditingController(text: widget.photo.note);
  Timer? _debounce;

  FieldStampStore get store => widget.store;
  StampPhoto get p => widget.photo;

  @override
  void initState() {
    super.initState();
    // The note saves itself shortly after typing stops.
    _note.addListener(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 800), _commit);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    // Not now: dispose runs while the tree is locked and the store notifies
    // listeners. Save right after this frame instead.
    final v = _note.text.trim();
    if (v != p.note) Future.microtask(() => store.updateNote(p, v));
    _note.dispose();
    super.dispose();
  }

  void _commit() {
    final v = _note.text.trim();
    if (v != p.note) store.updateNote(p, v);
  }

  Future<void> _delete() async {
    final label = photoLabel(store, p);
    final ok = await confirmDelete(
      context,
      title: tr(zh: '删除$label？', en: 'Delete $label?', zht: '刪除$label？', ja: '$label を削除しますか？', ko: '$label을(를) 삭제할까요?', de: '$label löschen?', fr: 'Supprimer $label ?', es: '¿Eliminar $label?', pt: 'Excluir $label?', it: 'Eliminare $label?'),
      body: tr(zh: '这张照片和它的记录会从这台手机上永久删除，无法恢复。', en: 'The photo and its record are removed from this device for good. This cannot be undone.', zht: '這張照片和它的紀錄會從這台手機上永久刪除，無法復原。', ja: 'この写真と記録はこの端末から完全に削除されます。元に戻せません。', ko: '이 사진과 기록이 이 기기에서 영구 삭제됩니다. 되돌릴 수 없습니다.', de: 'Foto und Daten werden endgültig von diesem Gerät entfernt. Das lässt sich nicht rückgängig machen.', fr: 'La photo et son relevé seront définitivement supprimés de cet appareil. Action irréversible.', es: 'La foto y su registro se eliminarán para siempre de este dispositivo. No se puede deshacer.', pt: 'A foto e o registro serão removidos deste aparelho para sempre. Não dá para desfazer.', it: 'La foto e i suoi dati verranno rimossi per sempre da questo dispositivo. Non si può annullare.'),
    );
    if (!ok || !mounted) return;
    _debounce?.cancel();
    Navigator.of(context).pop();
    await store.deletePhoto(p);
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final file = File(store.photoPath(p.fileName));
    String two(int n) => n.toString().padLeft(2, '0');
    final t = p.capturedAt.toUtc().add(Duration(minutes: p.utcOffsetMinutes));
    final rows = <(String, String)>[
      (tr(zh: '纬度', en: 'Latitude', zht: '緯度', ja: '緯度', ko: '위도', de: 'Breite', fr: 'Latitude', es: 'Latitud', pt: 'Latitude', it: 'Latitudine'), formatCoord(p.latitude, isLat: true, fmt: store.coordFormat)),
      (tr(zh: '经度', en: 'Longitude', zht: '經度', ja: '経度', ko: '경도', de: 'Länge', fr: 'Longitude', es: 'Longitud', pt: 'Longitude', it: 'Longitudine'), formatCoord(p.longitude, isLat: false, fmt: store.coordFormat)),
      (tr(zh: '海拔', en: 'Altitude', zht: '高度', ja: '高度', ko: '고도', de: 'Höhe', fr: 'Altitude', es: 'Altitud', pt: 'Altitude', it: 'Altitudine'), formatAltitudeFine(p.altitude, store.altUnit)),
      (tr(zh: '方位', en: 'Bearing', zht: '方位', ja: '方位', ko: '방위', de: 'Richtung', fr: 'Cap', es: 'Rumbo', pt: 'Direção', it: 'Direzione'), formatHeading(p.heading)),
      (tr(zh: 'GPS 精度', en: 'GPS accuracy', zht: 'GPS 精度', ja: 'GPS 精度', ko: 'GPS 정확도', de: 'GPS-Genauigkeit', fr: 'Précision GPS', es: 'Precisión GPS', pt: 'Precisão do GPS', it: 'Precisione GPS'), formatAccuracy(p.accuracy) ?? '—'),
      (tr(zh: '拍摄时间', en: 'Captured', zht: '拍攝時間', ja: '撮影日時', ko: '촬영 시각', de: 'Aufgenommen', fr: 'Prise le', es: 'Hecha el', pt: 'Tirada em', it: 'Scattata il'), p.stampTime),
      (tr(zh: '项目', en: 'Project', zht: '專案名稱', ja: 'プロジェクト名', ko: '프로젝트 이름', de: 'Projekt', fr: 'Projet', es: 'Proyecto', pt: 'Projeto', it: 'Progetto'), store.projectName(p.projectId)),
      (tr(zh: '文件', en: 'File', zht: '檔案', ja: 'ファイル', ko: '파일', de: 'Datei', fr: 'Fichier', es: 'Archivo', pt: 'Arquivo', it: 'File'), p.fileName),
    ];
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: photoLabel(store, p)),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(DsRadius.control),
                  child: file.existsSync()
                      ? Image.file(file, fit: BoxFit.contain, excludeFromSemantics: true)
                      : AspectRatio(aspectRatio: 3 / 4, child: ColoredBox(color: c.line)),
                ),
                const SizedBox(height: 14),
                for (final (k, v) in rows)
                  Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                    child: Row(children: [
                      Text(k, style: sys(14, FontWeight.w400, color: c.muted)),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(v,
                            textAlign: TextAlign.right,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: narrow(16, FontWeight.w500, color: c.ink)),
                      ),
                    ]),
                  ),
                const SizedBox(height: 18),
                DsField(
                  label: tr(zh: '巡检备注', en: 'Inspection note', zht: '巡檢備註', ja: '点検メモ', ko: '점검 메모', de: 'Prüfnotiz', fr: 'Note d’inspection', es: 'Nota de inspección', pt: 'Nota de inspeção', it: 'Nota di ispezione'),
                  controller: _note,
                  maxLines: 5,
                  minLines: 1,
                ),
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(
                    child: Text(
                      tr(zh: '备注随项目记录保存，会出现在 PDF 和 CSV 里。拍摄于 ${t.month}月${t.day}日 ${two(t.hour)}:${two(t.minute)}。',
                          en: 'Saved with the project record and included in PDF and CSV.', zht: '備註隨專案紀錄儲存，會出現在 PDF 和 CSV 裡。', ja: 'メモはプロジェクトの記録と一緒に保存され、PDF と CSV に入ります。', ko: '메모는 프로젝트 기록과 함께 저장되며 PDF와 CSV에 포함됩니다.', de: 'Wird mit den Projektdaten gespeichert und erscheint in PDF und CSV.', fr: 'Enregistrée avec le projet et reprise dans le PDF et le CSV.', es: 'Se guarda con el proyecto y aparece en el PDF y el CSV.', pt: 'Fica salva no projeto e aparece no PDF e no CSV.', it: 'Salvata con il progetto e inclusa in PDF e CSV.'),
                      style: sys(12, FontWeight.w400, color: c.muted),
                    ),
                  ),
                  DsLink(label: tr(zh: '删除', en: 'Delete', zht: '刪除', ja: '削除', ko: '삭제', de: 'Löschen', fr: 'Supprimer', es: 'Eliminar', pt: 'Excluir', it: 'Elimina'), icon: Icons.delete_outline, color: c.danger, onPressed: _delete),
                ]),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Builder(
              builder: (btn) => DsButton(
                label: tr(zh: '分享照片', en: 'Share photo', zht: '分享照片', ja: '写真を共有', ko: '사진 공유', de: 'Foto teilen', fr: 'Partager la photo', es: 'Compartir foto', pt: 'Compartilhar foto', it: 'Condividi foto'),
                icon: Icons.ios_share,
                onPressed: () => _shareOne(context, store, p, shareOriginOf(btn)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/l10n.dart';
import '../export.dart';
import '../geo_format.dart';
import '../models.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'paywall_screen.dart';
import 'photo_screens.dart';
import 'report_screen.dart';

/// "8 December 2026" / "2026年12月8日" / "8. Dezember 2026".
String dayTitle(DateTime d) => fmtDate(d, DateFormat.yMMMMd, en: 'd MMMM y');

String photoCount(int n) => tr(zh: '$n 张照片', en: n == 1 ? '1 photo' : '$n photos', zht: '$n 張照片', ja: '$n 枚', ko: '사진 $n장', de: n == 1 ? '1 Foto' : '$n Fotos', fr: n == 1 ? '1 photo' : '$n photos', es: n == 1 ? '1 foto' : '$n fotos', pt: n == 1 ? '1 foto' : '$n fotos', it: n == 1 ? '1 foto' : '$n foto');

Object? _numKey;
Map<String, int> _numbers = const {};

/// "Photo 018": a photo's number in its project, oldest = 1.
String photoLabel(FieldStampStore store, StampPhoto p) {
  final list = store.photosForProject(p.projectId);
  // One numbering per project state, not a sort per tile.
  final key = (p.projectId, list.length, list.isEmpty ? '' : list.first.id, list.isEmpty ? '' : list.last.id);
  if (key != _numKey) {
    _numKey = key;
    _numbers = {for (var i = 0; i < list.length; i++) list[i].id: list.length - i};
  }
  final n = _numbers[p.id] ?? (list.length - list.indexWhere((x) => x.id == p.id));
  return tr(zh: '照片 ${n.toString().padLeft(3, '0')}', en: 'Photo ${n.toString().padLeft(3, '0')}', zht: '照片 ${n.toString().padLeft(3, '0')}', ja: '写真 ${n.toString().padLeft(3, '0')}', ko: '사진 ${n.toString().padLeft(3, '0')}', de: 'Foto ${n.toString().padLeft(3, '0')}', fr: 'Photo ${n.toString().padLeft(3, '0')}', es: 'Foto ${n.toString().padLeft(3, '0')}', pt: 'Foto ${n.toString().padLeft(3, '0')}', it: 'Foto ${n.toString().padLeft(3, '0')}');
}

String _two(int n) => n.toString().padLeft(2, '0');

/// "10:32 · 214° SW" under a thumbnail.
/// The time is the stamp's own clock, so a photo taken in another time zone
/// reads here as it does on the photo and in the exports.
String tileCaption(StampPhoto p) {
  final t = p.stampWallClock;
  return '${_two(t.hour)}:${_two(t.minute)}${p.heading == null ? '' : ' · ${formatHeading(p.heading)}'}';
}

/// The project's photos grouped by capture day; Select turns the grid into a
/// picker with Share / PDF report / Export CSV / Delete.
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key, required this.store});
  final FieldStampStore store;

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  bool _selecting = false;
  final Set<String> _selected = {};
  bool _busy = false;

  FieldStampStore get store => widget.store;

  List<StampPhoto> get _chosen =>
      store.photosForProject(store.currentProjectId).where((p) => _selected.contains(p.id)).toList();

  void _toggle(StampPhoto p) => setState(() {
        if (!_selected.remove(p.id)) _selected.add(p.id);
      });

  void _endSelect() => setState(() {
        _selecting = false;
        _selected.clear();
      });

  /// PDF and CSV are Pro; the free plan explains that before any purchase
  /// and never touches the selection.
  Future<bool> _gate(String feature) async {
    if (store.pro) return true;
    await showPaywall(context, store,
        reason: tr(zh: '$feature 是 Pro 功能。你选的照片都还在。', en: '$feature is part of Pro. Your selected photos stay as they are.', zht: '$feature 是 Pro 功能。你選的照片都還在。', ja: '$feature は Pro の機能です。選んだ写真はそのままです。', ko: '$feature 기능은 Pro에 포함됩니다. 선택한 사진은 그대로 유지됩니다.', de: '$feature gehört zu Pro. Deine Auswahl bleibt erhalten.', fr: '$feature fait partie de Pro. Votre sélection est conservée.', es: '$feature forma parte de Pro. Tu selección se mantiene.', pt: '$feature faz parte do Pro. Sua seleção continua.', it: '$feature fa parte di Pro. La selezione resta com’è.'));
    return store.pro;
  }

  Future<void> _share() async {
    final photos = _chosen;
    if (photos.isEmpty) return;
    final origin = shareOriginOf(context);
    setState(() => _busy = true);
    try {
      await sharePhotos(photos, store, origin: origin);
    } catch (e) {
      if (mounted) dsToast(context, tr(zh: '分享失败：$e', en: 'Share failed: $e', zht: '分享失敗：$e', ja: '共有できませんでした: $e', ko: '공유 실패: $e', de: 'Teilen fehlgeschlagen: $e', fr: 'Échec du partage : $e', es: 'No se pudo compartir: $e', pt: 'Falha ao compartilhar: $e', it: 'Condivisione non riuscita: $e'), long: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pdf() async {
    final photos = _chosen;
    if (photos.isEmpty || !await _gate(tr(zh: 'PDF 报告', en: 'PDF reports', zht: 'PDF 報告', ja: 'PDF レポート', ko: 'PDF 보고서', de: 'Der PDF-Bericht', fr: 'Le rapport PDF', es: 'El informe PDF', pt: 'O relatório PDF', it: 'Il report PDF'))) return;
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReportScreen(store: store, photos: photos)));
  }

  Future<void> _csv() async {
    final photos = _chosen;
    if (photos.isEmpty || !await _gate(tr(zh: 'CSV 导出', en: 'CSV export', zht: 'CSV 匯出', ja: 'CSV 書き出し', ko: 'CSV 내보내기', de: 'Der CSV-Export', fr: 'L’export CSV', es: 'La exportación CSV', pt: 'A exportação CSV', it: 'L’esportazione CSV'))) return;
    if (!mounted) return;
    final origin = shareOriginOf(context);
    setState(() => _busy = true);
    try {
      final csv = buildCsv(photos, store);
      // The BOM makes Excel read Chinese project names and notes as UTF-8.
      await shareBytes(Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(csv)]), fileStamp('sitestamp-ledger', 'csv'),
          text: tr(zh: 'SiteStamp CSV 台账', en: 'SiteStamp CSV ledger', zht: 'SiteStamp CSV 台帳', ja: 'SiteStamp CSV 台帳', ko: 'SiteStamp CSV 대장', de: 'SiteStamp CSV-Liste', fr: 'Registre CSV SiteStamp', es: 'Registro CSV de SiteStamp', pt: 'Registro CSV do SiteStamp', it: 'Registro CSV SiteStamp'), origin: origin);
    } catch (e) {
      if (mounted) dsToast(context, tr(zh: 'CSV 导出失败：$e', en: 'CSV export failed: $e', zht: 'CSV 匯出失敗：$e', ja: 'CSV を書き出せませんでした: $e', ko: 'CSV 내보내기 실패: $e', de: 'CSV-Export fehlgeschlagen: $e', fr: 'Échec de l’export CSV : $e', es: 'No se pudo exportar el CSV: $e', pt: 'Falha ao exportar CSV: $e', it: 'Esportazione CSV non riuscita: $e'), long: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final photos = _chosen;
    if (photos.isEmpty) return;
    final ok = await confirmDelete(
      context,
      title: tr(zh: '删除 ${photos.length} 张照片？', en: 'Delete ${photos.length} ${photos.length == 1 ? 'photo' : 'photos'}?', zht: '刪除 ${photos.length} 張照片？', ja: '${photos.length} 枚の写真を削除しますか？', ko: '사진 ${photos.length}장을 삭제할까요?', de: photos.length == 1 ? '1 Foto löschen?' : '${photos.length} Fotos löschen?', fr: photos.length == 1 ? 'Supprimer 1 photo ?' : 'Supprimer ${photos.length} photos ?', es: photos.length == 1 ? '¿Eliminar 1 foto?' : '¿Eliminar ${photos.length} fotos?', pt: photos.length == 1 ? 'Excluir 1 foto?' : 'Excluir ${photos.length} fotos?', it: photos.length == 1 ? 'Eliminare 1 foto?' : 'Eliminare ${photos.length} foto?'),
      body: tr(zh: '会从这台手机上永久删除「${store.projectName(store.currentProjectId)}」里的这些照片，无法恢复。',
          en: 'They are removed from “${store.projectName(store.currentProjectId)}” on this device for good. This cannot be undone.', zht: '會從這台手機上永久刪除「${store.projectName(store.currentProjectId)}」裡的這些照片，無法復原。', ja: '「${store.projectName(store.currentProjectId)}」からこの端末上で完全に削除されます。元に戻せません。', ko: '이 기기의 “${store.projectName(store.currentProjectId)}”에서 영구 삭제되며 되돌릴 수 없습니다.', de: 'Sie werden auf diesem Gerät endgültig aus „${store.projectName(store.currentProjectId)}“ entfernt. Das lässt sich nicht rückgängig machen.', fr: 'Elles seront définitivement retirées de « ${store.projectName(store.currentProjectId)} » sur cet appareil. Action irréversible.', es: 'Se eliminarán para siempre de «${store.projectName(store.currentProjectId)}» en este dispositivo. No se puede deshacer.', pt: 'Elas serão removidas de “${store.projectName(store.currentProjectId)}” neste aparelho para sempre. Não dá para desfazer.', it: 'Verranno rimosse per sempre da “${store.projectName(store.currentProjectId)}” su questo dispositivo. Non si può annullare.'),
    );
    if (!ok) return;
    setState(() => _busy = true);
    for (final p in photos) {
      await store.deletePhoto(p);
    }
    if (mounted) {
      setState(() => _busy = false);
      _endSelect();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final photos = store.photosForProject(store.currentProjectId);
        final groups = <DateTime, List<StampPhoto>>{};
        for (final p in photos) {
          final w = p.stampWallClock;
          final d = DateTime(w.year, w.month, w.day);
          groups.putIfAbsent(d, () => []).add(p);
        }
        final n = _selected.length;
        return PopScope(
          canPop: !_selecting,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _endSelect();
          },
          child: Scaffold(
            backgroundColor: c.bg,
            appBar: DsTopBar(
              title: _selecting ? tr(zh: '已选 $n 张', en: '$n selected', zht: '已選 $n 張', ja: '$n 枚を選択', ko: '$n장 선택됨', de: '$n ausgewählt', fr: '$n sélectionnée(s)', es: '$n seleccionadas', pt: '$n selecionadas', it: '$n selezionate') : store.projectName(store.currentProjectId),
              onBack: _selecting ? _endSelect : null,
              trailing: photos.isEmpty
                  ? null
                  : TextButton(
                      onPressed: _selecting ? _endSelect : () => setState(() => _selecting = true),
                      style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(48, 44)),
                      child: Text(_selecting ? tr(zh: '取消', en: 'Cancel', zht: '取消', ja: 'キャンセル', ko: '취소', de: 'Abbrechen', fr: 'Annuler', es: 'Cancelar', pt: 'Cancelar', it: 'Annulla') : tr(zh: '选择', en: 'Select', zht: '選取', ja: '選択', ko: '선택', de: 'Auswählen', fr: 'Sélectionner', es: 'Seleccionar', pt: 'Selecionar', it: 'Seleziona'),
                          style: sys(15, FontWeight.w600, color: c.accent)),
                    ),
            ),
            body: SafeArea(
              top: false,
              child: Column(children: [
                Expanded(
                  child: photos.isEmpty
                      ? const _EmptyGallery()
                      : CustomScrollView(slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                            sliver: SliverToBoxAdapter(
                              child: Row(children: [
                                Expanded(
                                  child: Text(_selecting ? tr(zh: '选择照片', en: 'Choose photos', zht: '選取照片', ja: '写真を選択', ko: '사진 선택', de: 'Fotos auswählen', fr: 'Choisir des photos', es: 'Elegir fotos', pt: 'Escolher fotos', it: 'Scegli le foto') : tr(zh: '项目照片', en: 'Project photos', zht: '專案照片', ja: 'プロジェクトの写真', ko: '프로젝트 사진', de: 'Projektfotos', fr: 'Photos du projet', es: 'Fotos del proyecto', pt: 'Fotos do projeto', it: 'Foto del progetto'),
                                      style: display(28, FontWeight.w700, color: c.ink)),
                                ),
                                Tag(photoCount(photos.length)),
                              ]),
                            ),
                          ),
                          for (final MapEntry(key: day, value: list) in groups.entries) ...[
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
                              sliver: SliverToBoxAdapter(
                                child: Row(children: [
                                  Expanded(child: Text(dayTitle(day), style: sys(16, FontWeight.w600, color: c.ink))),
                                  Text(photoCount(list.length), style: sys(13, FontWeight.w400, color: c.muted)),
                                ]),
                              ),
                            ),
                            SliverPadding(
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              sliver: SliverGrid.builder(
                                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  mainAxisSpacing: 10,
                                  crossAxisSpacing: 10,
                                  childAspectRatio: 1.06,
                                ),
                                itemCount: list.length,
                                itemBuilder: (context, i) {
                                  final p = list[i];
                                  return PhotoTile(
                                    store: store,
                                    photo: p,
                                    selecting: _selecting,
                                    selected: _selected.contains(p.id),
                                    onTap: () => _selecting
                                        ? _toggle(p)
                                        : Navigator.of(context).push(
                                            MaterialPageRoute(builder: (_) => PhotoScreen(store: store, photo: p))),
                                    onLongPress: () => setState(() {
                                      _selecting = true;
                                      _selected.add(p.id);
                                    }),
                                  );
                                },
                              ),
                            ),
                          ],
                          const SliverToBoxAdapter(child: SizedBox(height: 24)),
                        ]),
                ),
                if (_selecting)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Row(children: [
                        Expanded(
                          child: DsButton(
                            secondary: true,
                            label: tr(zh: '分享 $n 张', en: 'Share $n', zht: '分享 $n 張', ja: '$n 枚を共有', ko: '$n장 공유', de: '$n teilen', fr: 'Partager $n', es: 'Compartir $n', pt: 'Compartilhar $n', it: 'Condividi $n'),
                            icon: Icons.ios_share,
                            onPressed: n == 0 || _busy ? null : _share,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DsButton(label: tr(zh: 'PDF 报告', en: 'PDF report', zht: 'PDF 報告', ja: 'PDF レポート', ko: 'PDF 보고서', de: 'PDF-Bericht', fr: 'Rapport PDF', es: 'Informe PDF', pt: 'Relatório PDF', it: 'Report PDF'), icon: Icons.description_outlined, onPressed: n == 0 || _busy ? null : _pdf),
                        ),
                      ]),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(
                          child: DsButton(
                            secondary: true,
                            label: tr(zh: '导出 CSV', en: 'Export CSV', zht: '匯出 CSV', ja: 'CSV を書き出す', ko: 'CSV 내보내기', de: 'CSV exportieren', fr: 'Exporter CSV', es: 'Exportar CSV', pt: 'Exportar CSV', it: 'Esporta CSV'),
                            icon: Icons.file_download_outlined,
                            onPressed: n == 0 || _busy ? null : _csv,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DsButton(
                            secondary: true,
                            danger: true,
                            label: tr(zh: '删除 $n 张', en: 'Delete $n', zht: '刪除 $n 張', ja: '$n 枚を削除', ko: '$n장 삭제', de: '$n löschen', fr: 'Supprimer $n', es: 'Eliminar $n', pt: 'Excluir $n', it: 'Elimina $n'),
                            icon: Icons.delete_outline,
                            onPressed: n == 0 || _busy ? null : _delete,
                          ),
                        ),
                      ]),
                    ]),
                  ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

/// Small soft-green count tag ("18 photos").
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
      child: Text(text, style: sys(12, FontWeight.w600, color: c.accent)),
    );
  }
}

/// A grid thumbnail with its time · bearing caption band.
class PhotoTile extends StatelessWidget {
  const PhotoTile({
    super.key,
    required this.store,
    required this.photo,
    required this.selecting,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  final FieldStampStore store;
  final StampPhoto photo;
  final bool selecting;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final file = File(store.photoPath(photo.fileName));
    return Semantics(
      button: true,
      selected: selecting ? selected : null,
      label: '${photoLabel(store, photo)}, ${tileCaption(photo)}',
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(DsRadius.control),
            border: Border.all(color: selected ? c.accent : Colors.transparent, width: 2.5),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(DsRadius.control),
            child: Stack(fit: StackFit.expand, children: [
              file.existsSync()
                  ? Image(image: thumbProviderFor(file), fit: BoxFit.cover, gaplessPlayback: true, excludeFromSemantics: true)
                  : ColoredBox(color: c.line, child: Icon(Icons.broken_image_outlined, color: c.muted)),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  color: const Color(0xE616201A),
                  padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
                  child: Text(tileCaption(photo), style: narrow(12, FontWeight.w500, color: Colors.white)),
                ),
              ),
              if (selecting)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: selected ? c.accent : const Color(0x8C16201A),
                      borderRadius: BorderRadius.circular(DsRadius.control),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: selected ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _EmptyGallery extends StatelessWidget {
  const _EmptyGallery();

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr(zh: '还没有照片', en: 'No photos yet', zht: '還沒有照片', ja: 'まだ写真がありません', ko: '아직 사진이 없습니다', de: 'Noch keine Fotos', fr: 'Aucune photo pour l’instant', es: 'Aún no hay fotos', pt: 'Nenhuma foto ainda', it: 'Ancora nessuna foto'), style: display(28, FontWeight.w700, color: c.ink)),
        const SizedBox(height: 10),
        Text(
          tr(zh: '在相机页按快门，GPS、方位和时间会直接烧进照片，照片会按天出现在这里。', en: 'Take a photo on the camera screen. GPS, bearing and time are burned into it, and it appears here by day.', zht: '在相機頁按快門，GPS、方位和時間會直接燒進照片，照片會按日期出現在這裡。', ja: 'カメラ画面でシャッターを押すと、GPS・方位・時刻が写真に焼き込まれ、日付ごとにここに並びます。', ko: '카메라 화면에서 촬영하면 GPS, 방위, 시간이 사진에 새겨지고 날짜별로 여기에 표시됩니다.', de: 'Mach ein Foto im Kamerabildschirm. GPS, Richtung und Uhrzeit werden eingebrannt, und es erscheint hier nach Tag sortiert.', fr: 'Prenez une photo depuis l’écran caméra. Le GPS, le cap et l’heure y sont incrustés, et elle apparaît ici, classée par jour.', es: 'Toma una foto en la pantalla de la cámara. El GPS, el rumbo y la hora se graban en ella y aparece aquí por día.', pt: 'Tire uma foto na tela da câmera. GPS, direção e hora ficam gravados nela, e ela aparece aqui por dia.', it: 'Scatta una foto dalla fotocamera. GPS, direzione e ora vengono impressi e la foto compare qui, divisa per giorno.'),
          style: DsText.body(c).copyWith(color: c.muted),
        ),
      ]),
    );
  }
}

/// The thumbnail provider shared by the grid and the detail page's first
/// frame, so both hit the image cache instead of decoding the full photo.
ImageProvider thumbProviderFor(File file) => ResizeImage(FileImage(file), width: 360);

Future<bool> confirmDelete(BuildContext context, {required String title, required String body}) async {
  final c = DsColors.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr(zh: '保留', en: 'Keep', zht: '保留', ja: '残す', ko: '유지', de: 'Behalten', fr: 'Garder', es: 'Conservar', pt: 'Manter', it: 'Mantieni'), style: sys(16, FontWeight.w600, color: c.ink))),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr(zh: '删除', en: 'Delete', zht: '刪除', ja: '削除', ko: '삭제', de: 'Löschen', fr: 'Supprimer', es: 'Eliminar', pt: 'Excluir', it: 'Elimina'), style: sys(16, FontWeight.w600, color: c.danger))),
      ],
    ),
  );
  return ok == true;
}

String fileStamp(String prefix, String ext) {
  final t = DateTime.now();
  return '$prefix-${t.year}${_two(t.month)}${_two(t.day)}-${_two(t.hour)}${_two(t.minute)}${_two(t.second)}.$ext';
}

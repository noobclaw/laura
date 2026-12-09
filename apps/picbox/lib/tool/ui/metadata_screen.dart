import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../engine/jobs.dart';
import '../engine/metadata.dart';
import '../engine/resize_math.dart';
import '../models.dart';
import '../store.dart';
import 'tool_flow.dart';
import 'widgets.dart';

/// Strip metadata: shows what each picture carries (camera, time, GPS…)
/// and removes all of it without re-encoding the pixels.
class MetadataScreen extends StatefulWidget {
  const MetadataScreen({super.key, required this.store});
  final PicboxStore store;

  @override
  State<MetadataScreen> createState() => _MetadataScreenState();
}

class _MetadataScreenState extends State<MetadataScreen> {
  final Map<String, MetadataReport> _reports = {};
  final Set<String> _loading = {};
  final Map<String, String> _failed = {};

  void _onImages(List<SourceImage> images) {
    for (final s in images) {
      if (_reports.containsKey(s.id) || _loading.contains(s.id)) continue;
      _loading.add(s.id);
      inspectFile(s.path)
          .then((r) {
            if (!mounted) return;
            setState(() {
              _loading.remove(s.id);
              _reports[s.id] = r;
            });
          })
          .catchError((Object e) {
            if (!mounted) return;
            setState(() {
              _loading.remove(s.id);
              _failed[s.id] = e.toString();
            });
          });
    }
  }

  Future<JobResult> _runOne(SourceImage src, RunContext ctx) async {
    final ext = src.format.extension;
    final path = ctx.pathFor(src, ext);
    final out = await runStripJob(src.path, path);
    final r = _reports[src.id];
    return JobResult(
      source: src,
      outputPath: path,
      outputBytes: out.bytes,
      outputWidth: out.width,
      outputHeight: out.height,
      outputFormat: src.format,
      note: r == null
          ? null
          : r.isEmpty
          ? tr(zh: '原本就没有元数据', en: 'Had no metadata', zht: '原本就沒有中繼資料', ja: '元々メタデータなし', ko: '원래 메타데이터 없음', de: 'Hatte keine Metadaten', fr: 'N’avait pas de métadonnées', es: 'No tenía metadatos', pt: 'Não tinha metadados', it: 'Non aveva metadati')
          : tr(
              zh: '已移除 ${r.tagCount} 个标签${r.hasGps ? '(含 GPS)' : ''}',
              en: 'Removed ${r.tagCount} tags${r.hasGps ? ' (incl. GPS)' : ''}',
              zht: '已移除 ${r.tagCount} 個標籤${r.hasGps ? '(含 GPS)' : ''}',
              ja: '${r.tagCount}個のタグを削除${r.hasGps ? '(GPS を含む)' : ''}',
              ko: '태그 ${r.tagCount}개 제거${r.hasGps ? '(GPS 포함)' : ''}',
              de: '${r.tagCount} Tags entfernt${r.hasGps ? ' (inkl. GPS)' : ''}',
              fr: '${r.tagCount} balises supprimées${r.hasGps ? ' (dont GPS)' : ''}',
              es: '${r.tagCount} etiquetas eliminadas${r.hasGps ? ' (incl. GPS)' : ''}',
              pt: '${r.tagCount} tags removidas${r.hasGps ? ' (incl. GPS)' : ''}',
              it: '${r.tagCount} tag rimossi${r.hasGps ? ' (incl. GPS)' : ''}',
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return ToolScaffold(
      kind: ToolKind.metadata,
      store: widget.store,
      runOne: _runOne,
      onImagesChanged: _onImages,
      options: (context, images) {
        if (images.isEmpty) {
          return SectionCard(
            title: tr(zh: '这个工具做什么', en: 'What this does', zht: '這個工具做什麼', ja: 'このツールでできること', ko: '이 도구로 할 수 있는 일', de: 'Was das macht', fr: 'À quoi ça sert', es: 'Qué hace', pt: 'O que faz', it: 'Cosa fa'),
            child: Text(
              tr(
                zh: '照片里通常藏着拍摄地点(GPS)、时间、机型、软件等信息。这里会先列出每张图内嵌了什么,再全部移除。元数据是按字节摘掉的,这一步本身不会再压缩画面;HEIC 会先转成 JPEG。',
                en: 'Pictures usually carry the place (GPS), time, device and software they came from. This lists what each file contains, then removes all of it. Metadata is cut out at the byte level, so this step adds no recompression of its own; HEIC is converted to JPEG first.',
                zht: '照片通常帶有拍攝地點(GPS)、時間、機型與軟體等資訊。這裡會先列出每張圖內嵌了什麼,再全部移除。中繼資料是以位元組層級移除的,這一步本身不會重新壓縮畫面;HEIC 會先轉成 JPEG。',
                ja: '写真には撮影場所(GPS)、日時、機種、ソフトウェアなどの情報が含まれています。ここでは各ファイルの中身を一覧にしてから、すべて削除します。メタデータはバイト単位で取り除くため、この処理自体で再圧縮は起きません。HEIC は先に JPEG に変換します。',
                ko: '사진에는 보통 촬영 위치(GPS), 시간, 기기, 소프트웨어 정보가 들어 있습니다. 여기서는 파일마다 담긴 정보를 먼저 보여 준 뒤 모두 제거합니다. 메타데이터는 바이트 단위로 잘라내므로 이 단계 자체로는 재압축이 일어나지 않습니다. HEIC는 먼저 JPEG로 변환합니다.',
                de: 'Bilder verraten meist Ort (GPS), Zeit, Gerät und Software. Hier siehst du, was jede Datei enthält – danach wird alles entfernt. Die Metadaten werden auf Byte-Ebene herausgeschnitten, dieser Schritt komprimiert also nicht erneut; HEIC wird zuerst in JPEG umgewandelt.',
                fr: 'Les photos contiennent souvent le lieu (GPS), l’heure, l’appareil et le logiciel. Cet outil liste ce que contient chaque fichier, puis supprime tout. Les métadonnées sont retirées octet par octet : cette étape ne recompresse pas l’image ; le HEIC est d’abord converti en JPEG.',
                es: 'Las fotos suelen llevar el lugar (GPS), la hora, el dispositivo y el software. Aquí ves qué contiene cada archivo y luego se elimina todo. Los metadatos se quitan a nivel de bytes, así que este paso no vuelve a comprimir; el HEIC se convierte antes a JPEG.',
                pt: 'As fotos costumam levar local (GPS), horário, aparelho e software. Aqui você vê o que cada arquivo contém e depois tudo é removido. Os metadados são cortados no nível dos bytes, então esta etapa não recomprime a imagem; HEIC é convertido antes para JPEG.',
                it: 'Le foto di solito contengono luogo (GPS), ora, dispositivo e software. Qui vedi cosa c’è in ogni file, poi viene tolto tutto. I metadati vengono rimossi a livello di byte, quindi questo passaggio non ricomprime l’immagine; l’HEIC viene prima convertito in JPEG.',
              ),
              style: text.bodyMedium?.copyWith(height: 1.45),
            ),
          );
        }
        final gpsCount = images
            .where((s) => _reports[s.id]?.hasGps ?? false)
            .length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (gpsCount > 0)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: cs.errorContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(Icons.location_on_rounded, color: cs.onErrorContainer),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tr(
                          zh: '$gpsCount 张图片带有拍摄地点',
                          en: '$gpsCount picture${gpsCount == 1 ? '' : 's'} carry a location',
                          zht: '$gpsCount 張照片帶有拍攝地點',
                          ja: '$gpsCount枚に位置情報があります',
                          ko: '$gpsCount장에 위치 정보가 있습니다',
                          de: '$gpsCount ${gpsCount == 1 ? 'Bild enthält' : 'Bilder enthalten'} einen Ort',
                          fr: '$gpsCount ${gpsCount <= 1 ? 'image contient' : 'images contiennent'} un lieu',
                          es: '$gpsCount ${gpsCount == 1 ? 'imagen tiene' : 'imágenes tienen'} ubicación',
                          pt: '$gpsCount ${gpsCount == 1 ? 'imagem tem' : 'imagens têm'} localização',
                          it: '$gpsCount ${gpsCount == 1 ? 'immagine contiene' : 'immagini contengono'} una posizione',
                        ),
                        style: text.bodyMedium?.copyWith(
                          color: cs.onErrorContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            for (final s in images) ...[
              _ReportCard(
                image: s,
                report: _reports[s.id],
                loading: _loading.contains(s.id),
                failure: _failed[s.id],
              ),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.image,
    required this.report,
    required this.loading,
    this.failure,
  });
  final SourceImage image;
  final MetadataReport? report;
  final bool loading;
  final String? failure;

  String _label(String key) => switch (key) {
    'Make' => tr(zh: '厂商', en: 'Make', zht: '製造商', ja: 'メーカー', ko: '제조사', de: 'Hersteller', fr: 'Marque', es: 'Marca', pt: 'Fabricante', it: 'Marca'),
    'Model' => tr(zh: '机型', en: 'Model', zht: '機型', ja: '機種', ko: '모델', de: 'Modell', fr: 'Modèle', es: 'Modelo', pt: 'Modelo', it: 'Modello'),
    'LensModel' => tr(zh: '镜头', en: 'Lens', zht: '鏡頭', ja: 'レンズ', ko: '렌즈', de: 'Objektiv', fr: 'Objectif', es: 'Objetivo', pt: 'Lente', it: 'Obiettivo'),
    'ExposureTime' => tr(zh: '快门', en: 'Shutter', zht: '快門', ja: 'シャッター', ko: '셔터', de: 'Belichtung', fr: 'Vitesse', es: 'Obturación', pt: 'Obturador', it: 'Otturatore'),
    'FNumber' => tr(zh: '光圈', en: 'Aperture', zht: '光圈', ja: '絞り', ko: '조리개', de: 'Blende', fr: 'Ouverture', es: 'Apertura', pt: 'Abertura', it: 'Apertura'),
    'ISOSpeedRatings' => 'ISO',
    'FocalLength' => tr(zh: '焦距', en: 'Focal length', zht: '焦距', ja: '焦点距離', ko: '초점 거리', de: 'Brennweite', fr: 'Focale', es: 'Distancia focal', pt: 'Distância focal', it: 'Lunghezza focale'),
    'DateTimeOriginal' => tr(zh: '拍摄时间', en: 'Taken', zht: '拍攝時間', ja: '撮影日時', ko: '촬영 일시', de: 'Aufgenommen', fr: 'Prise le', es: 'Tomada', pt: 'Tirada em', it: 'Scattata'),
    'DateTime' => tr(zh: '修改时间', en: 'Modified', zht: '修改時間', ja: '更新日時', ko: '수정 일시', de: 'Geändert', fr: 'Modifiée le', es: 'Modificada', pt: 'Modificada', it: 'Modificata'),
    'Software' => tr(zh: '软件', en: 'Software', zht: '軟體', ja: 'ソフトウェア', ko: '소프트웨어', de: 'Software', fr: 'Logiciel', es: 'Software', pt: 'Software', it: 'Software'),
    'Artist' => tr(zh: '作者', en: 'Artist', zht: '作者', ja: '作者', ko: '작성자', de: 'Urheber', fr: 'Auteur', es: 'Autor', pt: 'Autor', it: 'Autore'),
    'Copyright' => tr(zh: '版权', en: 'Copyright', zht: '版權', ja: '著作権', ko: '저작권', de: 'Copyright', fr: 'Copyright', es: 'Copyright', pt: 'Direitos autorais', it: 'Copyright'),
    'ImageDescription' => tr(zh: '描述', en: 'Description', zht: '描述', ja: '説明', ko: '설명', de: 'Beschreibung', fr: 'Description', es: 'Descripción', pt: 'Descrição', it: 'Descrizione'),
    'UserComment' => tr(zh: '备注', en: 'Comment', zht: '備註', ja: 'コメント', ko: '메모', de: 'Kommentar', fr: 'Commentaire', es: 'Comentario', pt: 'Comentário', it: 'Commento'),
    'Orientation' => tr(zh: '方向', en: 'Orientation', zht: '方向', ja: '向き', ko: '방향', de: 'Ausrichtung', fr: 'Orientation', es: 'Orientación', pt: 'Orientação', it: 'Orientamento'),
    'GPSPosition' => tr(zh: '位置', en: 'Location', zht: '位置', ja: '位置情報', ko: '위치', de: 'Ort', fr: 'Lieu', es: 'Ubicación', pt: 'Localização', it: 'Posizione'),
    'GPSAltitude' => tr(zh: '海拔', en: 'Altitude', zht: '海拔', ja: '高度', ko: '고도', de: 'Höhe', fr: 'Altitude', es: 'Altitud', pt: 'Altitude', it: 'Altitudine'),
    'GPSDateStamp' => tr(zh: 'GPS 日期', en: 'GPS date', zht: 'GPS 日期', ja: 'GPS 日付', ko: 'GPS 날짜', de: 'GPS-Datum', fr: 'Date GPS', es: 'Fecha GPS', pt: 'Data do GPS', it: 'Data GPS'),
    _ => key,
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final r = report;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ImageThumb(path: image.path, size: 48, radius: 10),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        image.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall,
                      ),
                      Text(
                        describeImage(image),
                        style: text.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (r?.hasGps ?? false)
                  Icon(Icons.location_on_rounded, color: cs.error, size: 20),
              ],
            ),
            const SizedBox(height: 10),
            if (failure != null)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.error_outline, size: 18, color: cs.error),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      tr(
                        zh: '读取元数据失败:$failure,仍可直接清除',
                        en: 'Could not read metadata: $failure — you can still strip it',
                        zht: '讀取中繼資料失敗:$failure,仍可直接清除',
                        ja: 'メタデータを読み取れませんでした:$failure(削除はできます)',
                        ko: '메타데이터를 읽지 못했습니다: $failure — 제거는 할 수 있습니다',
                        de: 'Metadaten nicht lesbar: $failure – entfernen geht trotzdem',
                        fr: 'Lecture des métadonnées impossible : $failure — vous pouvez quand même les supprimer',
                        es: 'No se pudieron leer los metadatos: $failure; aun así puedes quitarlos',
                        pt: 'Não foi possível ler os metadados: $failure; ainda dá para removê-los',
                        it: 'Impossibile leggere i metadati: $failure; puoi comunque rimuoverli',
                      ),
                      style: text.bodySmall?.copyWith(color: cs.error),
                    ),
                  ),
                ],
              )
            else if (loading || r == null)
              Row(
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    tr(zh: '正在读取…', en: 'Reading…', zht: '讀取中…', ja: '読み取り中…', ko: '읽는 중…', de: 'Wird gelesen …', fr: 'Lecture…', es: 'Leyendo…', pt: 'Lendo…', it: 'Lettura…'),
                    style: text.bodySmall,
                  ),
                ],
              )
            else if (r.isEmpty)
              Row(
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 18,
                    color: Colors.green.shade600,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    tr(zh: '没有发现元数据', en: 'No metadata found', zht: '沒有發現中繼資料', ja: 'メタデータはありません', ko: '메타데이터 없음', de: 'Keine Metadaten gefunden', fr: 'Aucune métadonnée', es: 'No hay metadatos', pt: 'Nenhum metadado encontrado', it: 'Nessun metadato trovato'),
                    style: text.bodyMedium,
                  ),
                ],
              )
            else ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final b in r.blocks)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(b, style: text.labelSmall),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      tr(
                        zh: '${r.tagCount} 个标签 · ${formatBytes(r.metaBytes)}',
                        en: '${r.tagCount} tags · ${formatBytes(r.metaBytes)}',
                        zht: '${r.tagCount} 個標籤 · ${formatBytes(r.metaBytes)}',
                        ja: '${r.tagCount}個のタグ · ${formatBytes(r.metaBytes)}',
                        ko: '태그 ${r.tagCount}개 · ${formatBytes(r.metaBytes)}',
                        de: '${r.tagCount} Tags · ${formatBytes(r.metaBytes)}',
                        fr: '${r.tagCount} balises · ${formatBytes(r.metaBytes)}',
                        es: '${r.tagCount} etiquetas · ${formatBytes(r.metaBytes)}',
                        pt: '${r.tagCount} tags · ${formatBytes(r.metaBytes)}',
                        it: '${r.tagCount} tag · ${formatBytes(r.metaBytes)}',
                      ),
                      style: text.labelSmall,
                    ),
                  ),
                ],
              ),
              if (r.entries.isNotEmpty) ...[
                const SizedBox(height: 10),
                for (final e in r.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 84,
                          child: Text(
                            _label(e.key),
                            style: text.bodySmall?.copyWith(
                              color: e.group == 'gps'
                                  ? cs.error
                                  : cs.onSurfaceVariant,
                              fontWeight: e.group == 'gps'
                                  ? FontWeight.w600
                                  : null,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            e.value,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(
                              color: e.group == 'gps' ? cs.error : null,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

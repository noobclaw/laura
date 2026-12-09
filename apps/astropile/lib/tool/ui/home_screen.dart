import 'dart:io';

import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../engine/output.dart';
import '../engine/picker.dart';
import '../models.dart';
import '../pro.dart';
import '../store.dart';
import 'capture_screen.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'frames_screen.dart';
import 'star_field.dart';
import 'widgets.dart';

/// Home: one line about the job, the night panel, Pick photos and the burst.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store});
  final AstroStore store;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final FrameImporter _importer = FrameImporter();
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    // Leftovers from a run that was interrupted (crash, force-quit). A
    // full-resolution 32-frame run leaves about a gigabyte behind.
    WorkDirs.clearAll();
  }

  Future<void> _pick() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final result = await _importer.pickFromLibrary(limit: widget.store.frameLimit);
      if (!mounted) return;
      if (result.error != null) {
        showNotice(
          context,
          result.error!,
          action: result.permissionDenied
              ? SnackBarAction(
                  label: tr(zh: '去设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'),
                  onPressed: openSystemSettings,
                )
              : null,
        );
        return;
      }
      // One snackbar, not one per file: showNotice hides the previous one, so
      // a loop would leave only the last reason on screen.
      if (result.skipped.isNotEmpty) {
        final shown = result.skipped.take(3).join('\n');
        final rest = result.skipped.length - 3;
        showNotice(
            context,
            rest > 0
                ? '$shown\n${tr(zh: '另有 $rest 张被跳过', en: '$rest more were skipped', zht: '另有 $rest 張被略過', ja: 'ほかに $rest 枚をスキップ', ko: '그 밖에 $rest장 건너뜀', de: '$rest weitere übersprungen', fr: '$rest autres ignorées', es: 'Se omitieron $rest más', pt: 'Mais $rest foram ignorados', it: 'Altri $rest saltati')}'
                : shown);
      }
      if (result.frames.isEmpty) return; // cancelled, or nothing usable
      if (result.frames.length < 2) {
        showNotice(
            context,
            tr(
              zh: '叠加至少需要 2 张同一场景的照片。',
              en: 'Stacking needs at least two photos of the same scene.', zht: '疊加至少需要 2 張同一場景的照片。', ja: '重ねるには同じ場面の写真が 2 枚以上必要です。', ko: '합성하려면 같은 장면의 사진이 2장 이상 필요합니다.', de: 'Zum Stapeln braucht es mindestens zwei Fotos derselben Szene.', fr: 'Il faut au moins deux photos de la même scène pour empiler.', es: 'Para apilar se necesitan al menos dos fotos de la misma escena.', pt: 'Para empilhar são necessárias pelo menos duas fotos da mesma cena.', it: 'Per impilare servono almeno due foto della stessa scena.',
            ));
        return;
      }
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => FramesScreen(
          store: widget.store,
          frames: result.frames,
          scratchDir: result.scratchDir,
        ),
      ));
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final store = widget.store;
    Widget step(String n, String title, String body) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 26, child: Text(n, style: display(20, FontWeight.w600, color: c.accent, tabular: true))),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: sys(15, FontWeight.w600, color: c.ink)),
                Text(body, style: sys(13, FontWeight.w400, height: 19, color: c.muted)),
              ]),
            ),
          ]),
        );
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        // Read inside the builder: recordLast() notifies, and the outer build
        // does not rerun for it.
        final kept = store.last;
        // A missing file (cleared storage) shows the illustration, labelled
        // as one, never a drawing captioned as the user's stack.
        final last = kept != null && File(kept.imagePath).existsSync() ? kept : null;
        return Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                children: [
                  Row(children: [
                    Expanded(child: Text('AstroPile', style: display(26, FontWeight.w600, color: c.ink))),
                    IconButton(
                      tooltip: tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store))),
                      icon: Icon(Icons.more_horiz, color: c.muted),
                    ),
                  ]),
                  const SizedBox(height: 18),
                  Text(tr(zh: '一片星空，少一点噪点。', en: 'One sky. Less noise.', zht: '一片星空，少一點雜訊。', ja: '同じ星空、少ないノイズ。', ko: '같은 밤하늘, 더 적은 노이즈.', de: 'Ein Himmel. Weniger Rauschen.', fr: 'Un ciel. Moins de bruit.', es: 'Un cielo. Menos ruido.', pt: 'Um céu. Menos ruído.', it: 'Un cielo. Meno rumore.'), style: display(44, FontWeight.w600, height: 48, color: c.ink)),
                  const SizedBox(height: 8),
                  Text(tr(zh: '找星点 → 对齐 → 叠加，全在这台手机上。', en: 'Find stars → Align → Stack, on this device', zht: '找星點 → 對齊 → 疊加，全在這支手機上。', ja: '星を検出 → 位置合わせ → 合成、すべて端末内で', ko: '별 찾기 → 정렬 → 합성, 모두 이 기기에서', de: 'Sterne finden → ausrichten → stapeln, auf diesem Gerät', fr: 'Étoiles → alignement → empilement, sur l’appareil', es: 'Estrellas → alinear → apilar, en este dispositivo', pt: 'Estrelas → alinhar → empilhar, neste aparelho', it: 'Stelle → allinea → impila, su questo dispositivo'), style: sys(13, FontWeight.w400, color: c.muted)),
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(DsRadius.card),
                    child: SizedBox(
                      height: 210,
                      child: Stack(fit: StackFit.expand, children: [
                        const DecoratedBox(decoration: BoxDecoration(color: Color(0xFF1B2023))),
                        if (last != null)
                          Image.file(
                            File(last.imagePath),
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                            errorBuilder: (_, _, _) => const StarField(seed: 7, density: 1.1),
                          )
                        else
                          const StarField(seed: 7, density: 1.1),
                        Positioned(
                          right: 10,
                          top: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: const Color(0x99232729), borderRadius: BorderRadius.circular(DsRadius.control)),
                            child: Text(last != null ? tr(zh: '最近一次叠加', en: 'Latest stack', zht: '最近一次疊加', ja: '最新の合成', ko: '최근 합성', de: 'Letzter Stapel', fr: 'Dernière pile', es: 'Última pila', pt: 'Última pilha', it: 'Ultima pila') : tr(zh: '示意图', en: 'Illustration', zht: '示意圖', ja: 'イメージ図', ko: '예시 그림', de: 'Illustration', fr: 'Illustration', es: 'Ilustración', pt: 'Ilustração', it: 'Illustrazione'), style: sys(10, FontWeight.w500, color: const Color(0xFFB4C0C3))),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            color: const Color(0xCC232729),
                            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(
                                last != null
                                    ? tr(zh: '叠加 ${last.used} 张 · 丢弃 ${last.dropped} 张', en: '${last.used} stacked · ${last.dropped} dropped', zht: '疊加 ${last.used} 張 · 丟棄 ${last.dropped} 張', ja: '${last.used} 枚合成 · ${last.dropped} 枚除外', ko: '${last.used}장 합성 · ${last.dropped}장 제외', de: '${last.used} gestapelt · ${last.dropped} verworfen', fr: '${last.used} empilées · ${last.dropped} écartées', es: '${last.used} apiladas · ${last.dropped} descartadas', pt: '${last.used} empilhadas · ${last.dropped} descartadas', it: '${last.used} impilate · ${last.dropped} scartate')
                                    : store.stackedCount == 0
                                    ? tr(zh: '你的第一张叠加图会在这里', en: 'Your first stack appears here', zht: '你的第一張疊加圖會出現在這裡', ja: '最初の合成画像がここに表示されます', ko: '첫 합성 사진이 여기에 표시됩니다', de: 'Dein erster Stapel erscheint hier', fr: 'Votre première pile apparaîtra ici', es: 'Aquí aparecerá tu primera pila', pt: 'Sua primeira pilha aparece aqui', it: 'Qui apparirà la tua prima pila')
                                    : tr(zh: '已完成 ${store.stackedCount} 次叠加', en: '${store.stackedCount} ${store.stackedCount == 1 ? 'stack' : 'stacks'} made on this phone', zht: '已完成 ${store.stackedCount} 次疊加', ja: 'この端末で ${store.stackedCount} 回合成', ko: '이 휴대폰에서 ${store.stackedCount}번 합성', de: '${store.stackedCount} Stapel auf diesem Telefon', fr: '${store.stackedCount} ${store.stackedCount == 1 ? 'pile créée' : 'piles créées'} sur ce téléphone', es: '${store.stackedCount} ${store.stackedCount == 1 ? 'pila hecha' : 'pilas hechas'} en este teléfono', pt: '${store.stackedCount} ${store.stackedCount == 1 ? 'pilha feita' : 'pilhas feitas'} neste celular', it: '${store.stackedCount} ${store.stackedCount == 1 ? 'pila creata' : 'pile create'} su questo telefono'),
                                style: sys(14, FontWeight.w500, color: Colors.white),
                              ),
                              Text(
                                last != null
                                    ? '${stackModeLabel(last.mode)} · ${last.width} × ${last.height}'
                                    : tr(zh: '同一片天空的 2–${store.frameLimit} 张照片', en: '2–${store.frameLimit} photos of the same sky', zht: '同一片天空的 2–${store.frameLimit} 張照片', ja: '同じ空の写真 2〜${store.frameLimit} 枚', ko: '같은 하늘의 사진 2–${store.frameLimit}장', de: '2–${store.frameLimit} Fotos desselben Himmels', fr: '2 à ${store.frameLimit} photos du même ciel', es: '2–${store.frameLimit} fotos del mismo cielo', pt: '2–${store.frameLimit} fotos do mesmo céu', it: '2–${store.frameLimit} foto dello stesso cielo'),
                                style: sys(11, FontWeight.w400, color: const Color(0xFFB4C0C3)),
                              ),
                            ]),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  if (last != null && last.frames.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    ResidualBars(reports: last.reports, total: last.frames.length, height: 48),
                  ],
                  const SizedBox(height: 24),
                  Text(tr(zh: '每一张都有交代。', en: 'Every frame accounted for.', zht: '每一張都有交代。', ja: '1 枚ずつ、結果を説明。', ko: '모든 프레임을 설명합니다.', de: 'Jedes Bild wird erklärt.', fr: 'Chaque image a son explication.', es: 'Cada fotograma, explicado.', pt: 'Cada quadro, explicado.', it: 'Ogni fotogramma ha la sua spiegazione.'), style: display(24, FontWeight.w600, color: c.ink)),
                  const SizedBox(height: 12),
                  step('1', tr(zh: '找星点', en: 'Finds the stars', zht: '找星點', ja: '星を見つける', ko: '별 찾기', de: 'Findet die Sterne', fr: 'Trouve les étoiles', es: 'Encuentra las estrellas', pt: 'Encontra as estrelas', it: 'Trova le stelle'), tr(zh: '在每一张照片上量出星点位置，亚像素精度。', en: 'Measures every star on every frame, to sub-pixel precision.', zht: '在每一張照片上量出星點位置，達到次像素精度。', ja: 'すべてのフレームで星の位置をサブピクセル精度で測ります。', ko: '모든 프레임에서 별 위치를 서브픽셀 정밀도로 측정합니다.', de: 'Misst jeden Stern in jedem Bild auf Subpixel genau.', fr: 'Mesure chaque étoile sur chaque image, au sous-pixel près.', es: 'Mide cada estrella en cada fotograma con precisión subpíxel.', pt: 'Mede cada estrela em cada quadro com precisão de subpixel.', it: 'Misura ogni stella in ogni fotogramma con precisione subpixel.')),
                  step('2', tr(zh: '对齐', en: 'Lines them up', zht: '對齊', ja: '位置を合わせる', ko: '정렬', de: 'Richtet sie aus', fr: 'Les aligne', es: 'Las alinea', pt: 'Alinha', it: 'Le allinea'), tr(zh: '按星阵形状对到参考帧，并告诉你每张对得多准。', en: 'Matches star patterns to the reference and reports how well each fit.', zht: '依星群形狀對到參考幀，並告訴你每張對得多準。', ja: '星の並びで基準に合わせ、どれだけ正確に合ったかを示します。', ko: '별 배열로 기준에 맞추고 각 프레임이 얼마나 잘 맞았는지 알려 줍니다.', de: 'Gleicht Sternmuster mit der Referenz ab und zeigt, wie gut jedes passt.', fr: 'Fait correspondre les motifs d’étoiles à la référence et indique la précision de chacune.', es: 'Empareja patrones de estrellas con la referencia e indica cuánto encaja cada una.', pt: 'Casa padrões de estrelas com a referência e mostra quão bem cada um encaixou.', it: 'Confronta gli schemi di stelle con il riferimento e mostra quanto combacia ciascuno.')),
                  step('3', tr(zh: '叠加', en: 'Stacks them', zht: '疊加', ja: '重ねる', ko: '합성', de: 'Stapelt sie', fr: 'Les empile', es: 'Las apila', pt: 'Empilha', it: 'Le impila'), tr(zh: '逐像素合并：噪点被平均掉，暗处的细节留下。', en: 'Combines pixel by pixel: the noise averages away, faint detail stays.', zht: '逐像素合併：雜訊被平均掉，暗處的細節留下來。', ja: '画素ごとに合成。ノイズは平均で消え、淡い部分が残ります。', ko: '픽셀마다 합쳐 노이즈는 평균으로 사라지고 희미한 디테일은 남습니다.', de: 'Kombiniert Pixel für Pixel: Rauschen mittelt sich weg, feine Details bleiben.', fr: 'Combine pixel par pixel : le bruit se moyenne, les détails faibles restent.', es: 'Combina píxel a píxel: el ruido se promedia y los detalles tenues quedan.', pt: 'Combina pixel a pixel: o ruído se cancela e os detalhes sutis ficam.', it: 'Combina pixel per pixel: il rumore si media e i dettagli deboli restano.')),
                  const SizedBox(height: 4),
                  Text(
                    store.pro
                        ? tr(zh: '一次最多叠 $kProFrameLimit 张。逐帧报告一直可看。', en: 'Stack up to $kProFrameLimit frames. The per-frame report is always available.', zht: '一次最多疊 $kProFrameLimit 張。逐幀報告一直可看。', ja: '最大 $kProFrameLimit 枚まで重ねられます。フレームごとのレポートはいつでも見られます。', ko: '최대 $kProFrameLimit장 합성. 프레임별 보고서는 항상 볼 수 있습니다.', de: 'Bis zu $kProFrameLimit Bilder stapeln. Der Bildbericht ist immer verfügbar.', fr: 'Jusqu’à $kProFrameLimit images. Le rapport image par image est toujours disponible.', es: 'Apila hasta $kProFrameLimit fotogramas. El informe por fotograma siempre está disponible.', pt: 'Empilhe até $kProFrameLimit quadros. O relatório por quadro está sempre disponível.', it: 'Impila fino a $kProFrameLimit fotogrammi. Il rapporto per fotogramma è sempre disponibile.')
                        : tr(zh: '免费版一次叠 $kFreeFrameLimit 张。逐帧报告一直可看。', en: 'Stack up to $kFreeFrameLimit frames free. The per-frame report is always available.', zht: '免費版一次疊 $kFreeFrameLimit 張。逐幀報告一直可看。', ja: '無料で $kFreeFrameLimit 枚まで重ねられます。フレームごとのレポートはいつでも見られます。', ko: '무료로 $kFreeFrameLimit장까지 합성. 프레임별 보고서는 항상 볼 수 있습니다.', de: 'Kostenlos bis zu $kFreeFrameLimit Bilder. Der Bildbericht ist immer verfügbar.', fr: 'Jusqu’à $kFreeFrameLimit images gratuitement. Le rapport image par image est toujours disponible.', es: 'Gratis hasta $kFreeFrameLimit fotogramas. El informe por fotograma siempre está disponible.', pt: 'Grátis até $kFreeFrameLimit quadros. O relatório por quadro está sempre disponível.', it: 'Gratis fino a $kFreeFrameLimit fotogrammi. Il rapporto per fotogramma è sempre disponibile.'),
                    style: sys(13, FontWeight.w400, color: c.muted),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: DsButton(
                label: _picking ? tr(zh: '正在读取…', en: 'Reading…', zht: '正在讀取…', ja: '読み込み中…', ko: '불러오는 중…', de: 'Wird gelesen …', fr: 'Lecture…', es: 'Leyendo…', pt: 'Lendo…', it: 'Lettura…') : tr(zh: '选择照片开始叠加', en: 'Pick photos to stack', zht: '選擇照片開始疊加', ja: '写真を選んで重ねる', ko: '사진을 골라 합성', de: 'Fotos zum Stapeln wählen', fr: 'Choisir les photos à empiler', es: 'Elegir fotos para apilar', pt: 'Escolher fotos para empilhar', it: 'Scegli le foto da impilare'),
                icon: Icons.image_outlined,
                onPressed: _picking ? null : _pick,
              ),
            ),
            DsLink(
              label: tr(zh: '用相机连拍一组', en: 'Shoot a camera burst', zht: '用相機連拍一組', ja: 'カメラで連写する', ko: '카메라로 연사 촬영', de: 'Mit der Kamera eine Serie aufnehmen', fr: 'Prendre une rafale', es: 'Hacer una ráfaga con la cámara', pt: 'Fazer uma sequência com a câmera', it: 'Scatta una raffica con la fotocamera'),
              icon: Icons.photo_camera_outlined,
              onPressed: _picking
                  ? null
                  : () async {
                      final r = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => CaptureScreen(store: store)));
                      if (r == 'pick' && mounted) _pick();
                    },
            ),
            const SizedBox(height: 6),
          ]),
        ),
      );
      },
    );
  }
}

/// Settings in the required order: Pro → Language → Privacy → app controls
/// (scratch files, credits) → Rate → Restore → About.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store});
  final AstroStore store;

  Future<void> _pickLanguage(BuildContext context, String? current) async {
    final c = DsColors.of(context);
    const system = '_system';
    final chosen = await dsSheet<String>(
      context,
      title: tr(zh: '语言', en: 'Language', zht: '語言', ja: '言語', ko: '언어', de: 'Sprache', fr: 'Langue', es: 'Idioma', pt: 'Idioma', it: 'Lingua'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
        for (final code in <String?>[null, ...AppLanguage.choices])
          DsRow(
            title: AppLanguage.label(code),
            onTap: () => Navigator.pop(ctx, code ?? system),
            trailing: code == current ? Icon(Icons.check, color: c.accent) : null,
          ),
      ]),
    );
    if (chosen == null) return;
    await AppLanguage.set(chosen == system ? null : chosen);
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget icon(IconData i) => Icon(i, color: c.ink, size: 24);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni')),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            children: [
              _ProCard(store: store),
              const SizedBox(height: 6),
              ValueListenableBuilder<String?>(
                valueListenable: AppLanguage.override,
                builder: (context, code, _) => DsRow(
                  title: tr(zh: '语言', en: 'Language', zht: '語言', ja: '言語', ko: '언어', de: 'Sprache', fr: 'Langue', es: 'Idioma', pt: 'Idioma', it: 'Lingua'),
                  subtitle: AppLanguage.label(code),
                  trailing: icon(Icons.language),
                  onTap: () => _pickLanguage(context, code),
                ),
              ),
              DsRow(
                title: tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'),
                subtitle: tr(zh: '数据只留在这台手机上', en: 'Your data stays on this device', zht: '資料只留在這支手機上', ja: 'データはこの端末にだけ残ります', ko: '데이터는 이 기기에만 남습니다', de: 'Deine Daten bleiben auf diesem Gerät', fr: 'Vos données restent sur cet appareil', es: 'Tus datos se quedan en este dispositivo', pt: 'Seus dados ficam neste aparelho', it: 'I tuoi dati restano su questo dispositivo'),
                trailing: icon(Icons.lock_outline),
                onTap: () => openTextPage(context, tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'), Branding.privacyPolicy),
              ),
              const _ClearScratchRow(),
              DsRow(
                title: tr(zh: '开源致谢', en: 'Open-source credits', zht: '開源致謝', ja: 'オープンソースのクレジット', ko: '오픈소스 크레딧', de: 'Open-Source-Danksagung', fr: 'Crédits open source', es: 'Créditos de código abierto', pt: 'Créditos de código aberto', it: 'Riconoscimenti open source'),
                subtitle: tr(zh: '对齐与叠加参考的项目', en: 'Alignment and stacking references', zht: '對齊與疊加參考的專案', ja: '位置合わせと合成の参考プロジェクト', ko: '정렬·합성 참고 프로젝트', de: 'Vorbilder für Ausrichtung und Stapeln', fr: 'Références d’alignement et d’empilement', es: 'Referencias de alineado y apilado', pt: 'Referências de alinhamento e empilhamento', it: 'Riferimenti per allineamento e impilamento'),
                trailing: icon(Icons.chevron_right),
                onTap: () => showLicensePage(context: context, applicationName: 'AstroPile', applicationVersion: Branding.version),
              ),
              DsRow(
                title: tr(zh: '给我们评分', en: 'Rate this app', zht: '為我們評分', ja: 'このアプリを評価', ko: '앱 평가하기', de: 'App bewerten', fr: 'Noter l’app', es: 'Valorar la app', pt: 'Avaliar o app', it: 'Valuta l’app'),
                trailing: icon(Icons.star_outline),
                // Opens the App Store review page; no reward, no fake stars.
                onTap: () => InAppReview.instance.openStoreListing(appStoreId: Branding.appStoreId),
              ),
              DsRow(
                title: tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'),
                subtitle: store.pro ? tr(zh: 'Pro 已解锁', en: 'Pro is unlocked', zht: 'Pro 已解鎖', ja: 'Pro は解除済み', ko: 'Pro 해제됨', de: 'Pro ist freigeschaltet', fr: 'Pro est débloqué', es: 'Pro está desbloqueado', pt: 'Pro desbloqueado', it: 'Pro è sbloccato') : null,
                trailing: icon(Icons.restore),
                onTap: () => PurchaseService.instance.restore(),
              ),
              DsRow(
                title: tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über die App', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Informazioni'),
                subtitle: tr(zh: '${Branding.appName} · 版本 ${Branding.version}', en: '${Branding.appName} · Version ${Branding.version}', zht: '${Branding.appName} · 版本 ${Branding.version}', ja: '${Branding.appName} · バージョン ${Branding.version}', ko: '${Branding.appName} · 버전 ${Branding.version}', de: '${Branding.appName} · Version ${Branding.version}', fr: '${Branding.appName} · version ${Branding.version}', es: '${Branding.appName} · versión ${Branding.version}', pt: '${Branding.appName} · versão ${Branding.version}', it: '${Branding.appName} · versione ${Branding.version}'),
                trailing: icon(Icons.info_outline),
                onTap: () => openTextPage(context, tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über die App', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Informazioni'), Branding.aboutText),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProCard extends StatelessWidget {
  const _ProCard({required this.store});
  final AstroStore store;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(DsRadius.card),
        border: Border.all(color: c.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('AstroPile Pro', style: display(22, FontWeight.w600, color: c.ink)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
            child: store.pro
                ? Text(tr(zh: '已解锁', en: 'Unlocked', zht: '已解鎖', ja: '解除済み', ko: '해제됨', de: 'Freigeschaltet', fr: 'Débloqué', es: 'Desbloqueado', pt: 'Desbloqueado', it: 'Sbloccato'), style: sys(14, FontWeight.w700, color: c.accent))
                : ProPriceText(fallback: kProFallbackPrice, style: sys(14, FontWeight.w700, color: c.accent, tabular: true)),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          store.pro
              ? tr(zh: '$kProFrameLimit 张、进阶叠加和校准。谢谢支持。', en: '$kProFrameLimit frames, advanced stacking and calibration. Thank you.', zht: '$kProFrameLimit 張、進階疊加與校正。感謝支持。', ja: '$kProFrameLimit 枚、高度な合成と補正。ありがとうございます。', ko: '$kProFrameLimit장, 고급 합성과 보정. 감사합니다.', de: '$kProFrameLimit Bilder, erweitertes Stapeln und Kalibrierung. Danke!', fr: '$kProFrameLimit images, empilement avancé et calibrage. Merci.', es: '$kProFrameLimit fotogramas, apilado avanzado y calibración. Gracias.', pt: '$kProFrameLimit quadros, empilhamento avançado e calibração. Obrigado.', it: '$kProFrameLimit fotogrammi, impilamento avanzato e calibrazione. Grazie.')
              : tr(zh: '$kProFrameLimit 张、进阶叠加和校准。', en: '$kProFrameLimit frames, advanced stacking and calibration.', zht: '$kProFrameLimit 張、進階疊加與校正。', ja: '$kProFrameLimit 枚、高度な合成と補正。', ko: '$kProFrameLimit장, 고급 합성과 보정.', de: '$kProFrameLimit Bilder, erweitertes Stapeln und Kalibrierung.', fr: '$kProFrameLimit images, empilement avancé et calibrage.', es: '$kProFrameLimit fotogramas, apilado avanzado y calibración.', pt: '$kProFrameLimit quadros, empilhamento avançado e calibração.', it: '$kProFrameLimit fotogrammi, impilamento avanzato e calibrazione.'),
          style: sys(16, FontWeight.w400, height: 22, color: c.muted),
        ),
        if (!store.pro) ...[
          const SizedBox(height: 4),
          Transform.translate(
            offset: const Offset(-6, 0),
            child: DsLink(
              label: tr(zh: '了解 Pro', en: 'Explore Pro', zht: '了解 Pro', ja: 'Pro について', ko: 'Pro 알아보기', de: 'Pro ansehen', fr: 'Découvrir Pro', es: 'Ver Pro', pt: 'Conhecer o Pro', it: 'Scopri Pro'),
              trailingIcon: Icons.chevron_right,
              onPressed: () => showProSheet(context),
            ),
          ),
        ] else
          const SizedBox(height: 6),
      ]),
    );
  }
}

/// Shows how much scratch space is sitting there before offering to clear it.
class _ClearScratchRow extends StatefulWidget {
  const _ClearScratchRow();

  @override
  State<_ClearScratchRow> createState() => _ClearScratchRowState();
}

class _ClearScratchRowState extends State<_ClearScratchRow> {
  int? _bytes;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  Future<void> _measure() async {
    final b = await WorkDirs.usedBytes();
    if (mounted) setState(() => _bytes = b);
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final b = _bytes;
    return DsRow(
      title: tr(zh: '清理临时文件', en: 'Clear temporary files', zht: '清理暫存檔案', ja: '一時ファイルを削除', ko: '임시 파일 지우기', de: 'Temporäre Dateien löschen', fr: 'Effacer les fichiers temporaires', es: 'Borrar archivos temporales', pt: 'Apagar arquivos temporários', it: 'Cancella file temporanei'),
      subtitle: b == null
          ? tr(zh: '正在统计…', en: 'Measuring…', zht: '正在統計…', ja: '計算中…', ko: '계산 중…', de: 'Wird gemessen …', fr: 'Calcul…', es: 'Calculando…', pt: 'Calculando…', it: 'Calcolo…')
          : tr(zh: '${formatBytes(b)} · 原片永远不会被删', en: '${formatBytes(b)} · originals are never deleted', zht: '${formatBytes(b)} · 原片永遠不會被刪', ja: '${formatBytes(b)} · 元の写真は削除しません', ko: '${formatBytes(b)} · 원본은 지우지 않습니다', de: '${formatBytes(b)} · Originale bleiben unberührt', fr: '${formatBytes(b)} · les originaux ne sont jamais supprimés', es: '${formatBytes(b)} · los originales nunca se borran', pt: '${formatBytes(b)} · os originais nunca são apagados', it: '${formatBytes(b)} · gli originali non vengono mai eliminati'),
      trailing: Icon(Icons.chevron_right, color: c.ink),
      onTap: b == null || b == 0
          ? null
          : () async {
              await WorkDirs.clearAll();
              if (!context.mounted) return;
              dsToast(context, tr(zh: '已清理', en: 'Cleared', zht: '已清理', ja: '削除しました', ko: '지웠습니다', de: 'Gelöscht', fr: 'Effacé', es: 'Borrado', pt: 'Apagado', it: 'Cancellato'));
              await _measure();
            },
    );
  }
}

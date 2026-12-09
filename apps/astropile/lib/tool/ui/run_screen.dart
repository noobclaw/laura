import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/review_prompt.dart';
import '../engine/pipeline.dart';
import '../engine/stack.dart';
import '../models.dart';
import '../store.dart';
import 'result_screen.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'widgets.dart';

/// Runs the stack and shows it happening.
///
/// Two things are on screen at once on purpose: the ring, which answers "how
/// long", and the growing list of per-frame verdicts, which answers "is this
/// going to be any good". The second one is the product.
class RunScreen extends StatefulWidget {
  const RunScreen({
    super.key,
    required this.store,
    required this.frames,
    required this.referenceIndex,
    required this.settings,
    this.darkFrames = const [],
    this.flatFrames = const [],
  });

  final AstroStore store;
  final List<SourceFrame> frames;
  final int referenceIndex;
  final StackSettings settings;

  /// Optional calibration sets, already checked against the light frames'
  /// pixel size on the frames screen.
  final List<SourceFrame> darkFrames;
  final List<SourceFrame> flatFrames;

  @override
  State<RunScreen> createState() => _RunScreenState();
}

class _RunScreenState extends State<RunScreen> {
  final StackRunner _runner = StackRunner();
  bool _handedOff = false;

  /// The verdict list is an [AnimatedList]: rows slide in as the isolate
  /// hands them back, rather than the whole list re-rendering. [_shown] is
  /// how many rows the list has been told about.
  final GlobalKey<AnimatedListState> _listKey = GlobalKey<AnimatedListState>();
  int _shown = 0;

  @override
  void initState() {
    super.initState();
    _runner.addListener(_syncList);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _syncList() {
    final n = _runner.reports.length;
    final list = _listKey.currentState;
    if (list == null) {
      _shown = n;
      return;
    }
    while (_shown < n) {
      list.insertItem(_shown, duration: animMs(context, 320));
      _shown++;
    }
  }

  @override
  void dispose() {
    _runner.removeListener(_syncList);
    _runner.cancel();
    // The result screen takes ownership of the scratch files; if we never
    // got there, they are ours to delete.
    if (!_handedOff) _runner.disposeRun();
    _runner.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final outcome = await _runner.run(
      frames: widget.frames,
      referenceIndex: widget.referenceIndex,
      settings: widget.settings,
      darkFrames: widget.darkFrames,
      flatFrames: widget.flatFrames,
    );
    if (!mounted || outcome == null) return;
    widget.store.addStacked();
    // G8b-7: a finished stack is this app's core action (PLAN.md 评价弹窗).
    unawaited(ReviewPrompt.noteCoreAction());
    // From here the result screen owns the scratch directory and deletes it.
    _handedOff = true;
    await Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => ResultScreen(store: widget.store, outcome: outcome),
    ));
  }

  String get _phaseLabel {
    if (_runner.isStopping) {
      // The frame already in flight has to finish; say so instead of letting
      // the button look unresponsive for the seconds that takes.
      return tr(
        zh: '正在停止 —— 当前这一张处理完就停',
        en: 'Stopping — it finishes the frame it is on first', zht: '正在停止——處理完目前這一張就停', ja: '停止中 — 処理中の 1 枚を終えてから止まります', ko: '중지하는 중 — 지금 처리 중인 프레임을 마친 뒤 멈춥니다', de: 'Wird gestoppt – das aktuelle Bild wird noch fertig', fr: 'Arrêt – l’image en cours se termine d’abord', es: 'Deteniendo: primero termina el fotograma actual', pt: 'Parando – termina primeiro o quadro atual', it: 'Arresto: prima finisce il fotogramma corrente',
      );
    }
    switch (_runner.phase) {
      case RunPhase.preparing:
        return tr(zh: '正在读取参考帧', en: 'Reading the reference frame', zht: '正在讀取參考幀', ja: '基準フレームを読み込み中', ko: '기준 프레임 읽는 중', de: 'Referenzbild wird gelesen', fr: 'Lecture de la référence', es: 'Leyendo la referencia', pt: 'Lendo a referência', it: 'Lettura del riferimento');
      case RunPhase.calibrating:
        return tr(
          zh: '正在合成校准帧 ${_runner.current}/${_runner.total}',
          en: 'Building the calibration masters ${_runner.current}/${_runner.total}', zht: '正在合成校正幀 ${_runner.current}/${_runner.total}', ja: '補正マスターを作成中 ${_runner.current}/${_runner.total}', ko: '보정 마스터 만드는 중 ${_runner.current}/${_runner.total}', de: 'Kalibrier-Master ${_runner.current}/${_runner.total}', fr: 'Création des maîtres ${_runner.current}/${_runner.total}', es: 'Creando maestros ${_runner.current}/${_runner.total}', pt: 'Criando mestres ${_runner.current}/${_runner.total}', it: 'Creazione master ${_runner.current}/${_runner.total}',
        );
      case RunPhase.aligning:
        return widget.settings.mode.isTrails
            ? tr(
                zh: '正在读取 ${_runner.current}/${_runner.total} 张',
                en: 'Reading ${_runner.current} of ${_runner.total}', zht: '正在讀取 ${_runner.current}/${_runner.total} 張', ja: '読み込み中 ${_runner.current}/${_runner.total}', ko: '읽는 중 ${_runner.current}/${_runner.total}', de: 'Lese ${_runner.current} von ${_runner.total}', fr: 'Lecture ${_runner.current} sur ${_runner.total}', es: 'Leyendo ${_runner.current} de ${_runner.total}', pt: 'Lendo ${_runner.current} de ${_runner.total}', it: 'Lettura ${_runner.current} di ${_runner.total}',
              )
            : tr(
                zh: '正在对齐 ${_runner.current}/${_runner.total} 张',
                en: 'Aligning ${_runner.current} of ${_runner.total}', zht: '正在對齊 ${_runner.current}/${_runner.total} 張', ja: '位置合わせ中 ${_runner.current}/${_runner.total}', ko: '정렬 중 ${_runner.current}/${_runner.total}', de: 'Ausrichten ${_runner.current} von ${_runner.total}', fr: 'Alignement ${_runner.current} sur ${_runner.total}', es: 'Alineando ${_runner.current} de ${_runner.total}', pt: 'Alinhando ${_runner.current} de ${_runner.total}', it: 'Allineamento ${_runner.current} di ${_runner.total}',
              );
      case RunPhase.stacking:
        return tr(
          zh: '正在合成 ${_runner.current}/${_runner.total} 条',
          en: 'Combining band ${_runner.current} of ${_runner.total}', zht: '正在合成 ${_runner.current}/${_runner.total} 條', ja: '合成中 ${_runner.current}/${_runner.total} 帯', ko: '합성 중 ${_runner.current}/${_runner.total} 구간', de: 'Kombiniere Streifen ${_runner.current} von ${_runner.total}', fr: 'Combinaison bande ${_runner.current} sur ${_runner.total}', es: 'Combinando franja ${_runner.current} de ${_runner.total}', pt: 'Combinando faixa ${_runner.current} de ${_runner.total}', it: 'Combinazione fascia ${_runner.current} di ${_runner.total}',
        );
      case RunPhase.finishing:
        return tr(zh: '正在收尾', en: 'Finishing up', zht: '正在收尾', ja: '仕上げ中', ko: '마무리 중', de: 'Abschluss', fr: 'Finalisation', es: 'Terminando', pt: 'Finalizando', it: 'Rifinitura');
      case RunPhase.cancelled:
        return tr(zh: '已停止', en: 'Stopped', zht: '已停止', ja: '停止しました', ko: '중지됨', de: 'Gestoppt', fr: 'Arrêté', es: 'Detenido', pt: 'Parado', it: 'Fermato');
      case RunPhase.failed:
        return tr(zh: '叠加没有完成', en: 'The stack did not finish', zht: '疊加沒有完成', ja: '合成は完了しませんでした', ko: '합성을 마치지 못했습니다', de: 'Der Stapel wurde nicht fertig', fr: 'L’empilement n’a pas abouti', es: 'La pila no se completó', pt: 'A pilha não foi concluída', it: 'L’impilamento non è terminato');
      case RunPhase.done:
      case RunPhase.idle:
        return tr(zh: '完成', en: 'Done', zht: '完成', ja: '完了', ko: '완료', de: 'Fertig', fr: 'Terminé', es: 'Listo', pt: 'Pronto', it: 'Fatto');
    }
  }

  int get _stage => switch (_runner.phase) {
        RunPhase.idle || RunPhase.preparing || RunPhase.calibrating => 1,
        RunPhase.aligning => widget.settings.mode.isTrails ? 1 : 2,
        _ => 3,
      };

  String get _stageTag => switch (_runner.phase) {
        RunPhase.idle || RunPhase.preparing => tr(zh: '准备中', en: 'Preparing', zht: '準備中', ja: '準備中', ko: '준비 중', de: 'Vorbereitung', fr: 'Préparation', es: 'Preparando', pt: 'Preparando', it: 'Preparazione'),
        RunPhase.calibrating => tr(zh: '校准中', en: 'Calibrating', zht: '校正中', ja: '補正中', ko: '보정 중', de: 'Kalibrierung', fr: 'Calibrage', es: 'Calibrando', pt: 'Calibrando', it: 'Calibrazione'),
        RunPhase.aligning => widget.settings.mode.isTrails ? tr(zh: '读取中', en: 'Reading', zht: '讀取中', ja: '読み込み中', ko: '읽는 중', de: 'Lesen', fr: 'Lecture', es: 'Leyendo', pt: 'Lendo', it: 'Lettura') : tr(zh: '对齐中', en: 'Aligning', zht: '對齊中', ja: '位置合わせ中', ko: '정렬 중', de: 'Ausrichten', fr: 'Alignement', es: 'Alineando', pt: 'Alinhando', it: 'Allineamento'),
        RunPhase.stacking || RunPhase.finishing => tr(zh: '合成中', en: 'Combining', zht: '合成中', ja: '合成中', ko: '합성 중', de: 'Kombinieren', fr: 'Combinaison', es: 'Combinando', pt: 'Combinando', it: 'Combinazione'),
        RunPhase.cancelled => tr(zh: '已停止', en: 'Stopped', zht: '已停止', ja: '停止しました', ko: '중지됨', de: 'Gestoppt', fr: 'Arrêté', es: 'Detenido', pt: 'Parado', it: 'Fermato'),
        RunPhase.failed => tr(zh: '未完成', en: 'Not finished', zht: '未完成', ja: '未完了', ko: '미완료', de: 'Nicht fertig', fr: 'Inachevé', es: 'Sin terminar', pt: 'Não concluído', it: 'Non terminato'),
        RunPhase.done => tr(zh: '完成', en: 'Done', zht: '完成', ja: '完了', ko: '완료', de: 'Fertig', fr: 'Terminé', es: 'Listo', pt: 'Pronto', it: 'Fatto'),
      };

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return ListenableBuilder(
      listenable: _runner,
      builder: (context, _) {
        final running = _runner.isRunning;
        final n = widget.frames.length;
        final reports = _runner.reports;
        final dropped = reports.where((r) => !r.ok).toList();
        final aligning = _runner.phase == RunPhase.aligning;
        final current = aligning ? _runner.current.clamp(1, n) : reports.length.clamp(0, n);
        final shownFrame = widget.frames[(current - 1).clamp(0, n - 1)];
        final ref = widget.frames[widget.referenceIndex.clamp(0, n - 1)];
        final f = _runner.overallFraction.clamp(0.0, 1.0);
        return PopScope(
          canPop: !running,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && running) _runner.cancel();
          },
          child: Scaffold(
            backgroundColor: c.bg,
            appBar: DsTopBar(
              title: tr(zh: '正在本机叠加', en: 'Stacking on this device', zht: '正在本機疊加', ja: 'この端末で合成中', ko: '이 기기에서 합성 중', de: 'Stapeln auf diesem Gerät', fr: 'Empilement sur l’appareil', es: 'Apilando en este dispositivo', pt: 'Empilhando neste aparelho', it: 'Impilamento sul dispositivo'),
              onBack: running ? _runner.cancel : null,
            ),
            body: SafeArea(
              top: false,
              child: Column(children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    children: [
                      Row(children: [
                        DsTag(_stageTag),
                        const Spacer(),
                        Text(tr(zh: '第 $_stage / 3 步', en: 'Stage $_stage of 3', zht: '第 $_stage / 3 步', ja: 'ステップ $_stage / 3', ko: '$_stage / 3단계', de: 'Schritt $_stage von 3', fr: 'Étape $_stage sur 3', es: 'Paso $_stage de 3', pt: 'Etapa $_stage de 3', it: 'Fase $_stage di 3'), style: sys(12, FontWeight.w400, color: c.muted)),
                      ]),
                      const SizedBox(height: 14),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          aligning ? tr(zh: '第 $current / $n 张', en: 'Frame $current of $n', zht: '第 $current / $n 張', ja: '$current / $n 枚目', ko: '$current / $n번째', de: 'Bild $current von $n', fr: 'Image $current sur $n', es: 'Fotograma $current de $n', pt: 'Quadro $current de $n', it: 'Fotogramma $current di $n') : _phaseLabel,
                          style: display(36, FontWeight.w600, color: c.ink, tabular: true),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        aligning && !widget.settings.mode.isTrails
                            ? tr(zh: '用参考帧 ${ref.name} 匹配星点', en: 'Matching stars against reference ${ref.name}', zht: '用參考幀 ${ref.name} 比對星點', ja: '基準 ${ref.name} と星を照合中', ko: '기준 ${ref.name}과 별 대조 중', de: 'Sterne werden mit Referenz ${ref.name} abgeglichen', fr: 'Appariement des étoiles avec la référence ${ref.name}', es: 'Comparando estrellas con la referencia ${ref.name}', pt: 'Comparando estrelas com a referência ${ref.name}', it: 'Confronto delle stelle con il riferimento ${ref.name}')
                            : _phaseLabel,
                        style: sys(13, FontWeight.w400, color: c.muted),
                      ),
                      const SizedBox(height: 16),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(DsRadius.card),
                        child: AspectRatio(
                          aspectRatio: 4 / 3,
                          child: ColoredBox(
                            color: const Color(0xFF1B2023),
                            child: Image.file(
                              File(shownFrame.path),
                              fit: BoxFit.cover,
                              cacheWidth: (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context)).round(),
                              gaplessPlayback: true,
                              errorBuilder: (_, _, _) => const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      TweenAnimationBuilder<double>(
                        tween: Tween(end: f),
                        duration: animMs(context, 280),
                        builder: (context, v, _) => ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(value: v, minHeight: 4, color: c.accent, backgroundColor: c.line),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(
                          child: Text(
                            tr(zh: '已处理 ${reports.length} · 丢弃 ${dropped.length}', en: '${reports.length} processed · ${dropped.length} rejected', zht: '已處理 ${reports.length} · 丟棄 ${dropped.length}', ja: '処理 ${reports.length} · 除外 ${dropped.length}', ko: '처리 ${reports.length} · 제외 ${dropped.length}', de: '${reports.length} verarbeitet · ${dropped.length} verworfen', fr: '${reports.length} traitées · ${dropped.length} écartées', es: '${reports.length} procesados · ${dropped.length} descartados', pt: '${reports.length} processados · ${dropped.length} descartados', it: '${reports.length} elaborati · ${dropped.length} scartati'),
                            style: sys(12, FontWeight.w400, color: c.muted, tabular: true),
                          ),
                        ),
                        Text('${(f * 100).round()}%', style: sys(12, FontWeight.w400, color: c.muted, tabular: true)),
                      ]),
                      const SizedBox(height: 20),
                      ResidualBars(reports: reports, total: n),
                      if (_runner.phase == RunPhase.failed && _runner.failure != null) ...[
                        const SizedBox(height: 16),
                        DsNote(icon: Icons.error_outline, text: runFailureText(_runner.failure!, _runner.failureDetail)),
                      ],
                      // A failed run has no report to open, so every dropped
                      // frame and its reason is listed here instead.
                      if (dropped.isNotEmpty && _runner.phase == RunPhase.failed) ...[
                        const SizedBox(height: 16),
                        DsNote(
                          text: [
                            for (final d in dropped) '${d.name}: ${alignFailureText(d.failure!)}',
                          ].join('\n'),
                        ),
                      ] else if (dropped.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        DsNote(
                          text: tr(
                            zh: '${dropped.first.name}:${alignFailureText(dropped.first.failure!)}。其余帧继续处理;报告会解释每一张的结果。',
                            en: '${dropped.first.name}: ${alignFailureText(dropped.first.failure!)}. The other frames continue; the report explains each result.', zht: '${dropped.first.name}:${alignFailureText(dropped.first.failure!)}。其餘幀繼續處理；報告會說明每一張的結果。', ja: '${dropped.first.name}:${alignFailureText(dropped.first.failure!)}。ほかのフレームは処理を続け、結果はレポートで 1 枚ずつ説明します。', ko: '${dropped.first.name}: ${alignFailureText(dropped.first.failure!)}. 나머지 프레임은 계속 처리하며, 보고서가 각 결과를 설명합니다.', de: '${dropped.first.name}: ${alignFailureText(dropped.first.failure!)}. Die anderen Bilder laufen weiter; der Bericht erklärt jedes Ergebnis.', fr: '${dropped.first.name} : ${alignFailureText(dropped.first.failure!)}. Les autres images continuent ; le rapport explique chaque résultat.', es: '${dropped.first.name}: ${alignFailureText(dropped.first.failure!)}. Los demás fotogramas continúan; el informe explica cada resultado.', pt: '${dropped.first.name}: ${alignFailureText(dropped.first.failure!)}. Os outros quadros continuam; o relatório explica cada resultado.', it: '${dropped.first.name}: ${alignFailureText(dropped.first.failure!)}. Gli altri fotogrammi proseguono; il rapporto spiega ogni esito.',
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Text(
                        tr(
                          zh: '接下来:合成已对齐的像素,然后导出。\n处理期间请保持本页在前台。原图不会被改动。',
                          en: 'Next: combine aligned pixels, then export.\nKeep the app open. Original photos are unchanged.', zht: '接下來：合成已對齊的像素，然後匯出。\n處理期間請讓本頁保持在前景。原圖不會被改動。', ja: '次に、合わせた画素を合成して書き出します。\nアプリを開いたままにしてください。元の写真は変更しません。', ko: '다음: 정렬된 픽셀을 합성한 뒤 내보냅니다.\n앱을 열어 두세요. 원본 사진은 바뀌지 않습니다.', de: 'Danach: ausgerichtete Pixel kombinieren und exportieren.\nApp geöffnet lassen. Die Originalfotos bleiben unverändert.', fr: 'Ensuite : combiner les pixels alignés, puis exporter.\nGardez l’app ouverte. Les photos d’origine ne sont pas modifiées.', es: 'Después: combinar los píxeles alineados y exportar.\nMantén la app abierta. Las fotos originales no cambian.', pt: 'Em seguida: combinar os pixels alinhados e exportar.\nMantenha o app aberto. As fotos originais não mudam.', it: 'Poi: combinare i pixel allineati ed esportare.\nTieni l’app aperta. Le foto originali non cambiano.',
                        ),
                        style: sys(11, FontWeight.w400, height: 17, color: c.muted),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                  child: running
                      ? DsButton(
                          label: _runner.isStopping ? tr(zh: '正在停止…', en: 'Stopping…', zht: '正在停止…', ja: '停止中…', ko: '중지하는 중…', de: 'Wird gestoppt …', fr: 'Arrêt…', es: 'Deteniendo…', pt: 'Parando…', it: 'Arresto…') : tr(zh: '停止叠加', en: 'Stop stacking', zht: '停止疊加', ja: '合成を停止', ko: '합성 중지', de: 'Stapeln stoppen', fr: 'Arrêter', es: 'Detener', pt: 'Parar', it: 'Ferma'),
                          icon: Icons.stop_outlined,
                          secondary: true,
                          onPressed: _runner.isStopping ? null : _runner.cancel,
                        )
                      : DsButton(label: tr(zh: '返回', en: 'Back', zht: '返回', ja: '戻る', ko: '돌아가기', de: 'Zurück', fr: 'Retour', es: 'Volver', pt: 'Voltar', it: 'Indietro'), onPressed: () => Navigator.of(context).pop()),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

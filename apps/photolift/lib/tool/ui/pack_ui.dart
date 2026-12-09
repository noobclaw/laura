import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../packs.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';

/// Makes sure [f] is installed before a feature uses it. When it is not,
/// asks first ("one-time download of N MB — download now?"); only a tap on
/// Download starts it, the sheet shows real progress and a Cancel button that
/// stops it at once. Returns true when the pack is ready.
Future<bool> ensurePack(BuildContext context, PackFeature f) async {
  final m = PackManager.instance;
  await m.init();
  if (!m.supported) return false;
  if (m.installed(f)) return true;
  if (!context.mounted) return false;
  final spec = m.spec(f);
  final size = formatMB(spec?.bytes ?? 0);
  final c = DsColors.of(context);
  final go = await dsSheet<bool>(
    context,
    title: tr(zh: '下载${f.title}?', en: 'Download the ${f.title.toLowerCase()}?', zht: '下載${f.title}？', ja: '${f.title}をダウンロードしますか？', es: '¿Descargar el ${f.title.toLowerCase()}?', pt: 'Baixar o ${f.title.toLowerCase()}?', de: '${f.title} laden?', fr: 'Télécharger le ${f.title.toLowerCase()} ?', ko: '${f.title}을(를) 다운로드할까요?', it: 'Scaricare il ${f.title.toLowerCase()}?'),
    builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(f.blurb, style: sys(15, FontWeight.w400, height: 21, color: c.ink)),
      const SizedBox(height: 12),
      DsNote(
        icon: Icons.download_outlined,
        text: tr(
          zh: '只需下载一次,$size,建议连接 Wi-Fi。之后离线也能用。只下载模型,你的照片不会上传。',
          en: 'One-time download of $size — Wi-Fi recommended. After that it works offline. Only the model comes down; your photos are never uploaded.',
          zht: '只需下載一次，$size，建議連接 Wi-Fi。之後離線也能用。只下載模型，你的照片不會上傳。',
          ja: '一度だけのダウンロード（$size、Wi-Fi 推奨）。その後はオフラインで使えます。ダウンロードするのはモデルだけで、写真がアップロードされることはありません。',
          es: 'Descarga única de $size (mejor con Wi-Fi). Después funciona sin conexión. Solo se descarga el modelo; tus fotos nunca se suben.',
          pt: 'Download único de $size (de preferência no Wi-Fi). Depois funciona offline. Só o modelo é baixado; suas fotos nunca são enviadas.',
          de: 'Einmaliger Download, $size – WLAN empfohlen. Danach funktioniert es offline. Nur das Modell wird geladen, deine Fotos werden nie hochgeladen.',
          fr: 'Téléchargement unique de $size (Wi-Fi conseillé). Ensuite tout fonctionne hors ligne. Seul le modèle est téléchargé ; vos photos ne sont jamais envoyées.', ko: '한 번만 다운로드하면 됩니다($size, Wi-Fi 권장). 이후에는 오프라인으로 작동합니다. 모델만 내려받으며 사진은 업로드되지 않습니다.', it: 'Download unico di $size (meglio con Wi-Fi). Poi funziona offline. Si scarica solo il modello; le tue foto non vengono mai caricate.',
        ),
      ),
      const SizedBox(height: 20),
      DsButton(
        label: tr(zh: '下载 · $size', en: 'Download · $size', zht: '下載 · $size', ja: 'ダウンロード · $size', es: 'Descargar · $size', pt: 'Baixar · $size', de: 'Laden · $size', fr: 'Télécharger · $size', ko: '다운로드 · $size', it: 'Scarica · $size'),
        icon: Icons.download,
        onPressed: () => Navigator.pop(ctx, true),
      ),
      const SizedBox(height: 10),
      DsButton(
        label: tr(zh: '以后再说', en: 'Not now', zht: '以後再說', ja: '今はしない', es: 'Ahora no', pt: 'Agora não', de: 'Nicht jetzt', fr: 'Plus tard', ko: '나중에', it: 'Non ora'),
        secondary: true,
        onPressed: () => Navigator.pop(ctx, false),
      ),
    ]),
  );
  if (go != true || !context.mounted) return false;
  return _runDownload(context, f);
}

Future<bool> _runDownload(BuildContext context, PackFeature f) async {
  final m = PackManager.instance;
  Object? failure;
  var cancelled = false;
  final job = m.download(f).catchError((Object e) {
    if (e is PackCancelled) {
      cancelled = true;
    } else {
      failure = e;
    }
  });
  await showModalBottomSheet<void>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: DsColors.of(context).paper,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(DsRadius.sheet))),
    builder: (ctx) => PopScope(canPop: false, child: _DownloadSheet(feature: f, job: job)),
  );
  await job;
  if (!context.mounted) return m.installed(f);
  if (cancelled) {
    dsToast(context, tr(zh: '已取消下载', en: 'Download cancelled', zht: '已取消下載', ja: 'ダウンロードをキャンセルしました', es: 'Descarga cancelada', pt: 'Download cancelado', de: 'Download abgebrochen', fr: 'Téléchargement annulé', ko: '다운로드를 취소했습니다', it: 'Download annullato'));
    return false;
  }
  if (failure != null) {
    final retry = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(zh: '下载失败', en: 'Download failed', zht: '下載失敗', ja: 'ダウンロードに失敗しました', es: 'La descarga falló', pt: 'O download falhou', de: 'Download fehlgeschlagen', fr: 'Échec du téléchargement', ko: '다운로드 실패', it: 'Download non riuscito')),
        content: Text(describePackError(failure!)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr(zh: '好', en: 'OK', zht: '好', ja: 'OK', es: 'OK', pt: 'OK', de: 'OK', fr: 'OK', ko: '확인', it: 'OK'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr(zh: '重试', en: 'Retry', zht: '重試', ja: '再試行', es: 'Reintentar', pt: 'Tentar de novo', de: 'Erneut versuchen', fr: 'Réessayer', ko: '다시 시도', it: 'Riprova'))),
        ],
      ),
    );
    if (retry == true && context.mounted) return _runDownload(context, f);
    return false;
  }
  return m.installed(f);
}

class _DownloadSheet extends StatefulWidget {
  const _DownloadSheet({required this.feature, required this.job});
  final PackFeature feature;
  final Future<void> job;

  @override
  State<_DownloadSheet> createState() => _DownloadSheetState();
}

class _DownloadSheetState extends State<_DownloadSheet> {
  @override
  void initState() {
    super.initState();
    // Close exactly once, whatever the outcome.
    widget.job.whenComplete(() {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final feature = widget.feature;
    final c = DsColors.of(context);
    final m = PackManager.instance;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + MediaQuery.of(context).viewPadding.bottom),
      child: ListenableBuilder(
        listenable: m,
        builder: (context, _) {
          final s = m.state(feature);
          final verifying = s.phase == PackPhase.verifying;
          return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(feature.title, style: DsText.section(c)),
            const SizedBox(height: 6),
            Semantics(
              liveRegion: true,
              child: Text(
                verifying
                    ? tr(zh: '正在校验文件…', en: 'Checking the files…', zht: '正在校驗檔案…', ja: 'ファイルを確認中…', es: 'Comprobando los archivos…', pt: 'Verificando os arquivos…', de: 'Dateien werden geprüft …', fr: 'Vérification des fichiers…', ko: '파일 확인 중…', it: 'Verifica dei file…')
                    : '${formatMB(s.received)} / ${formatMB(s.total)}',
                style: sys(14, FontWeight.w400, color: c.muted, tabular: true),
              ),
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: verifying ? null : s.fraction,
                minHeight: 4,
                color: c.accent,
                backgroundColor: c.soft,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              tr(zh: '可以随时取消,已下载的部分会被清除。', en: 'You can cancel at any time; the partial download is removed.', zht: '可以隨時取消，已下載的部分會被清除。', ja: 'いつでもキャンセルできます。途中までのデータは削除されます。', es: 'Puedes cancelar en cualquier momento; lo descargado se elimina.', pt: 'Você pode cancelar a qualquer momento; o que já baixou é apagado.', de: 'Du kannst jederzeit abbrechen; der Teil-Download wird entfernt.', fr: 'Vous pouvez annuler à tout moment ; le téléchargement partiel est supprimé.', ko: '언제든 취소할 수 있으며, 받은 부분은 삭제됩니다.', it: 'Puoi annullare in qualsiasi momento; la parte scaricata viene eliminata.'),
              style: sys(12, FontWeight.w400, height: 17, color: c.muted),
            ),
            const SizedBox(height: 20),
            DsButton(
              label: tr(zh: '取消下载', en: 'Cancel download', zht: '取消下載', ja: 'ダウンロードをキャンセル', es: 'Cancelar descarga', pt: 'Cancelar download', de: 'Download abbrechen', fr: 'Annuler le téléchargement', ko: '다운로드 취소', it: 'Annulla download'),
              icon: Icons.close,
              secondary: true,
              onPressed: m.cancel,
            ),
          ]);
        },
      ),
    );
  }
}

/// Settings section: each pack with its state, size and a delete / download
/// action, so the space can be given back.
class PackSettingsRows extends StatelessWidget {
  const PackSettingsRows({super.key});

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final m = PackManager.instance;
    return ListenableBuilder(
      listenable: m,
      builder: (context, _) {
        if (!m.supported) return const SizedBox.shrink();
        return Column(children: [
          for (final f in PackFeature.values)
            DsRow(
              title: f.title,
              subtitle: m.installed(f)
                  ? tr(zh: '已下载 · ${formatMB(m.spec(f)?.bytes ?? 0)} · 点按删除', en: 'Downloaded · ${formatMB(m.spec(f)?.bytes ?? 0)} · tap to remove', zht: '已下載 · ${formatMB(m.spec(f)?.bytes ?? 0)} · 點按刪除', ja: 'ダウンロード済み · ${formatMB(m.spec(f)?.bytes ?? 0)} · タップで削除', es: 'Descargado · ${formatMB(m.spec(f)?.bytes ?? 0)} · toca para quitar', pt: 'Baixado · ${formatMB(m.spec(f)?.bytes ?? 0)} · toque para remover', de: 'Geladen · ${formatMB(m.spec(f)?.bytes ?? 0)} · tippen zum Entfernen', fr: 'Téléchargé · ${formatMB(m.spec(f)?.bytes ?? 0)} · touchez pour supprimer', ko: '다운로드됨 · ${formatMB(m.spec(f)?.bytes ?? 0)} · 탭하여 삭제', it: 'Scaricato · ${formatMB(m.spec(f)?.bytes ?? 0)} · tocca per rimuovere')
                  : tr(zh: '未下载 · ${formatMB(m.spec(f)?.bytes ?? 0)}', en: 'Not downloaded · ${formatMB(m.spec(f)?.bytes ?? 0)}', zht: '未下載 · ${formatMB(m.spec(f)?.bytes ?? 0)}', ja: '未ダウンロード · ${formatMB(m.spec(f)?.bytes ?? 0)}', es: 'Sin descargar · ${formatMB(m.spec(f)?.bytes ?? 0)}', pt: 'Não baixado · ${formatMB(m.spec(f)?.bytes ?? 0)}', de: 'Nicht geladen · ${formatMB(m.spec(f)?.bytes ?? 0)}', fr: 'Non téléchargé · ${formatMB(m.spec(f)?.bytes ?? 0)}', ko: '다운로드 안 됨 · ${formatMB(m.spec(f)?.bytes ?? 0)}', it: 'Non scaricato · ${formatMB(m.spec(f)?.bytes ?? 0)}'),
              trailing: Icon(m.installed(f) ? Icons.delete_outline : Icons.download_outlined, color: c.ink, size: 22),
              onTap: m.active != null
                  ? null
                  : m.installed(f)
                      ? () async {
                          final ok = await dsSheet<bool>(
                            context,
                            title: tr(zh: '删除${f.title}?', en: 'Remove the ${f.title.toLowerCase()}?', zht: '刪除${f.title}？', ja: '${f.title}を削除しますか？', es: '¿Quitar el ${f.title.toLowerCase()}?', pt: 'Remover o ${f.title.toLowerCase()}?', de: '${f.title} entfernen?', fr: 'Supprimer le ${f.title.toLowerCase()} ?', ko: '${f.title}을(를) 삭제할까요?', it: 'Rimuovere il ${f.title.toLowerCase()}?'),
                            builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              Text(
                                tr(zh: '释放 ${formatMB(m.spec(f)?.bytes ?? 0)}。以后要用时可以再下载。', en: 'Frees ${formatMB(m.spec(f)?.bytes ?? 0)}. You can download it again when you need it.', zht: '釋放 ${formatMB(m.spec(f)?.bytes ?? 0)}。以後要用時可以再下載。', ja: '${formatMB(m.spec(f)?.bytes ?? 0)} が空きます。必要になったら再ダウンロードできます。', es: 'Libera ${formatMB(m.spec(f)?.bytes ?? 0)}. Puedes volver a descargarlo cuando lo necesites.', pt: 'Libera ${formatMB(m.spec(f)?.bytes ?? 0)}. Você pode baixar de novo quando precisar.', de: 'Gibt ${formatMB(m.spec(f)?.bytes ?? 0)} frei. Du kannst es bei Bedarf erneut laden.', fr: 'Libère ${formatMB(m.spec(f)?.bytes ?? 0)}. Vous pourrez le retélécharger au besoin.', ko: '${formatMB(m.spec(f)?.bytes ?? 0)}가 확보됩니다. 필요할 때 다시 다운로드할 수 있습니다.', it: 'Libera ${formatMB(m.spec(f)?.bytes ?? 0)}. Potrai riscaricarlo quando serve.'),
                                style: sys(15, FontWeight.w400, height: 21, color: c.muted),
                              ),
                              const SizedBox(height: 20),
                              DsButton(label: tr(zh: '删除', en: 'Remove', zht: '刪除', ja: '削除', es: 'Quitar', pt: 'Remover', de: 'Entfernen', fr: 'Supprimer', ko: '삭제', it: 'Rimuovi'), danger: true, secondary: true, onPressed: () => Navigator.pop(ctx, true)),
                              const SizedBox(height: 10),
                              DsButton(label: tr(zh: '取消', en: 'Cancel', zht: '取消', ja: 'キャンセル', es: 'Cancelar', pt: 'Cancelar', de: 'Abbrechen', fr: 'Annuler', ko: '취소', it: 'Annulla'), onPressed: () => Navigator.pop(ctx, false)),
                            ]),
                          );
                          if (ok == true) await m.remove(f);
                        }
                      : () => ensurePack(context, f),
            ),
        ]);
      },
    );
  }
}

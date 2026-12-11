import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../dictation.dart';
import '../dictation_controller.dart';
import '../dictation_engine.dart';
import '../dictation_language.dart';
import '../note.dart';
import '../whisper_engine.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import '../ui_common.dart';
import 'home_screen.dart' show engineShort;
import 'paywall_screen.dart';
import 'prefs_screen.dart';

/// Settings in the required order: Pro → Language → Privacy → app controls
/// (how it works, export, engine, dictation language) → Rate → Restore →
/// About.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store, required this.controller});
  final NoteStore store;
  final DictationController controller;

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

  /// Free export: the three newest notes, after saying so; Pro: all of them.
  Future<void> _export(BuildContext context) async {
    if (store.notes.isEmpty) {
      dsToast(context, tr(zh: '还没有笔记可以导出', en: 'No notes to export yet', zht: '還沒有筆記可以匯出', ja: '書き出すメモがまだありません', ko: '내보낼 메모가 아직 없어요', de: 'Noch keine Notizen zum Exportieren', fr: 'Aucune note à exporter pour l’instant', es: 'Aún no hay notas para exportar', pt: 'Ainda não há notas para exportar', it: 'Ancora nessuna nota da esportare'), long: true);
      return;
    }
    if (!store.pro && store.notes.length > 3) {
      final c = DsColors.of(context);
      final go = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr(zh: '免费版导出最近 3 条', en: 'Free export: 3 newest notes', zht: '免費版匯出最近 3 則', ja: '無料版：最新 3 件を書き出し', ko: '무료 버전: 최근 메모 3개 내보내기', de: 'Gratis-Export: die 3 neuesten', fr: 'Export gratuit : les 3 plus récentes', es: 'Exportación gratis: las 3 más recientes', pt: 'Exportação grátis: as 3 mais recentes', it: 'Esportazione gratuita: le 3 più recenti')),
          content: Text(tr(
            zh: '免费版一次导出最近 3 条笔记，Pro 一次导出全部 ${store.notes.length} 条。',
            en: 'The free plan exports the 3 newest notes. Pro exports all ${store.notes.length} at once.',
            zht: '免費版一次匯出最近 3 則筆記，Pro 一次匯出全部 ${store.notes.length} 則。',
            ja: '無料版では最新 3 件を書き出します。Pro なら ${store.notes.length} 件すべてを一度に書き出せます。',
            ko: '무료 버전은 최근 메모 3개를 내보냅니다. Pro는 ${store.notes.length}개 전체를 한 번에 내보냅니다.',
            de: 'Die Gratisversion exportiert die 3 neuesten Notizen. Pro exportiert alle ${store.notes.length} auf einmal.',
            fr: 'La version gratuite exporte les 3 notes les plus récentes. Pro exporte les ${store.notes.length} d’un coup.',
            es: 'El plan gratuito exporta las 3 notas más recientes. Pro exporta las ${store.notes.length} a la vez.',
            pt: 'O plano gratuito exporta as 3 notas mais recentes. O Pro exporta todas as ${store.notes.length} de uma vez.',
            it: 'Il piano gratuito esporta le 3 note più recenti. Pro le esporta tutte e ${store.notes.length} in una volta.',
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr(zh: '取消', en: 'Cancel', zht: '取消', ja: 'キャンセル', ko: '취소', de: 'Abbrechen', fr: 'Annuler', es: 'Cancelar', pt: 'Cancelar', it: 'Annulla'), style: sys(16, FontWeight.w500, color: c.muted))),
            TextButton(onPressed: () => Navigator.pop(ctx, 'pro'), child: Text(tr(zh: '了解 Pro', en: 'See Pro', zht: '了解 Pro', ja: 'Pro を見る', ko: 'Pro 보기', de: 'Pro ansehen', fr: 'Voir Pro', es: 'Ver Pro', pt: 'Ver Pro', it: 'Vedi Pro'))),
            TextButton(onPressed: () => Navigator.pop(ctx, 'three'), child: Text(tr(zh: '导出 3 条', en: 'Export 3', zht: '匯出 3 則', ja: '3 件を書き出す', ko: '3개 내보내기', de: '3 exportieren', fr: 'Exporter 3', es: 'Exportar 3', pt: 'Exportar 3', it: 'Esporta 3'))),
          ],
        ),
      );
      if (!context.mounted || go == null) return;
      if (go == 'pro') {
        await showPaywall(context);
        return;
      }
    }
    final notes = store.pro ? store.notes : store.notes.take(3).toList();
    final all = notes.map((n) => '## ${n.title}\n${formatFullStamp(n.createdAt)}\n\n${n.text}').join('\n\n---\n\n');
    if (!context.mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(ShareParams(
      text: all,
      sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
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
          listenable: Listenable.merge([store, controller, DictationEnginePref.current, DictationLanguage.override]),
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
                subtitle: tr(zh: '数据只留在这台手机上', en: 'Your data stays on this device', zht: '資料只留在這台裝置上', ja: 'データはこの端末の中だけ', ko: '데이터는 이 기기에만 저장', de: 'Deine Daten bleiben auf dem Gerät', fr: 'Vos données restent sur l’appareil', es: 'Tus datos se quedan en el dispositivo', pt: 'Seus dados ficam no aparelho', it: 'I tuoi dati restano sul dispositivo'),
                trailing: icon(Icons.lock_outline),
                onTap: () => openPrivacyPolicy(context),
              ),
              DsRow(
                title: tr(zh: '离线听写是怎么做到的', en: 'How offline dictation works', zht: '離線聽寫是怎麼做到的', ja: 'オフライン音声入力のしくみ', ko: '오프라인 받아쓰기는 어떻게 될까요', de: 'So funktioniert das Offline-Diktat', fr: 'Comment marche la dictée hors ligne', es: 'Cómo funciona el dictado sin conexión', pt: 'Como funciona o ditado offline', it: 'Come funziona la dettatura offline'),
                subtitle: tr(zh: '录音从不上传', en: 'Audio is never uploaded', zht: '錄音從不上傳', ja: '音声はアップロードされません', ko: '음성은 절대 업로드되지 않아요', de: 'Audio wird nie hochgeladen', fr: 'L’audio n’est jamais envoyé', es: 'El audio nunca se sube', pt: 'O áudio nunca é enviado', it: 'L’audio non viene mai caricato'),
                trailing: icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HowItWorksScreen())),
              ),
              DsRow(
                title: tr(zh: '导出全部笔记', en: 'Export all notes', zht: '匯出全部筆記', ja: 'すべてのメモを書き出す', ko: '모든 메모 내보내기', de: 'Alle Notizen exportieren', fr: 'Exporter toutes les notes', es: 'Exportar todas las notas', pt: 'Exportar todas as notas', it: 'Esporta tutte le note'),
                subtitle: tr(zh: '${store.notes.length} 条笔记 · 文本导出', en: '${store.notes.length} ${store.notes.length == 1 ? 'note' : 'notes'} · text export', zht: '${store.notes.length} 則筆記 · 文字匯出', ja: '${store.notes.length} 件のメモ · テキストで書き出し', ko: '메모 ${store.notes.length}개 · 텍스트 내보내기', de: '${store.notes.length} ${store.notes.length == 1 ? 'Notiz' : 'Notizen'} · Textexport', fr: '${store.notes.length} ${store.notes.length == 1 ? 'note' : 'notes'} · export texte', es: '${store.notes.length} ${store.notes.length == 1 ? 'nota' : 'notas'} · exportación de texto', pt: '${store.notes.length} ${store.notes.length == 1 ? 'nota' : 'notas'} · exportação de texto', it: '${store.notes.length} ${store.notes.length == 1 ? 'nota' : 'note'} · esportazione di testo'),
                trailing: icon(Icons.chevron_right),
                onTap: () => _export(context),
              ),
              DsRow(
                title: tr(zh: '转写引擎', en: 'Transcription engine', zht: '轉寫引擎', ja: '文字起こしエンジン', ko: '변환 엔진', de: 'Transkriptions-Engine', fr: 'Moteur de transcription', es: 'Motor de transcripción', pt: 'Motor de transcrição', it: 'Motore di trascrizione'),
                subtitle: _engineStatus(),
                trailing: icon(Icons.chevron_right),
                onTap: () => openPrefs(context, controller),
              ),
              DsRow(
                title: tr(zh: '听写语言', en: 'Dictation language', zht: '聽寫語言', ja: '音声入力の言語', ko: '받아쓰기 언어', de: 'Diktiersprache', fr: 'Langue de dictée', es: 'Idioma del dictado', pt: 'Idioma do ditado', it: 'Lingua di dettatura'),
                subtitle: DictationLanguage.currentLabel(),
                trailing: icon(Icons.chevron_right),
                onTap: () => openPrefs(context, controller),
              ),
              DsRow(
                title: tr(zh: '给我们评分', en: 'Rate this app', zht: '為我們評分', ja: 'このアプリを評価', ko: '앱 평가하기', de: 'App bewerten', fr: 'Noter l’app', es: 'Valorar la app', pt: 'Avaliar o app', it: 'Valuta l’app'),
                trailing: icon(Icons.star_outline),
                // Opens the App Store review page; no reward, no fake stars.
                onTap: () => InAppReview.instance.openStoreListing(appStoreId: Branding.appStoreId),
              ),
              DsRow(
                title: tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'),
                subtitle: store.pro ? tr(zh: 'Pro 已解锁', en: 'Pro is unlocked', zht: 'Pro 已解鎖', ja: 'Pro は解除済み', ko: 'Pro 잠금 해제됨', de: 'Pro ist freigeschaltet', fr: 'Pro est débloqué', es: 'Pro está desbloqueado', pt: 'Pro desbloqueado', it: 'Pro è sbloccato') : null,
                trailing: icon(Icons.restore),
                onTap: () => PurchaseService.instance.restore(),
              ),
              DsRow(
                title: tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Informazioni'),
                subtitle: tr(zh: '${Branding.appName} · 版本 ${Branding.version}', en: '${Branding.appName} · Version ${Branding.version}', zht: '${Branding.appName} · 版本 ${Branding.version}', ja: '${Branding.appName} · バージョン ${Branding.version}', ko: '${Branding.appName} · 버전 ${Branding.version}', de: '${Branding.appName} · Version ${Branding.version}', fr: '${Branding.appName} · Version ${Branding.version}', es: '${Branding.appName} · Versión ${Branding.version}', pt: '${Branding.appName} · Versão ${Branding.version}', it: '${Branding.appName} · Versione ${Branding.version}'),
                trailing: icon(Icons.info_outline),
                onTap: () => openTextPage(context, tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Informazioni'), Branding.aboutText),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The engine plus whether it can run right now, so the promise in the
  /// store listing is checkable from inside the app.
  String _engineStatus() {
    final e = DictationEnginePref.current.value;
    if (e == DictationEngine.whisper) {
      return tr(zh: '${engineShort(e)} · 内置 ${WhisperEngine.modelSizeMb} MB 模型', en: '${engineShort(e)} · bundled ${WhisperEngine.modelSizeMb} MB model', zht: '${engineShort(e)} · 內建 ${WhisperEngine.modelSizeMb} MB 模型', ja: '${engineShort(e)} · 内蔵 ${WhisperEngine.modelSizeMb} MB モデル', ko: '${engineShort(e)} · 내장 ${WhisperEngine.modelSizeMb}MB 모델', de: '${engineShort(e)} · ${WhisperEngine.modelSizeMb}-MB-Modell enthalten', fr: '${engineShort(e)} · modèle de ${WhisperEngine.modelSizeMb} Mo inclus', es: '${engineShort(e)} · modelo de ${WhisperEngine.modelSizeMb} MB incluido', pt: '${engineShort(e)} · modelo de ${WhisperEngine.modelSizeMb} MB incluído', it: '${engineShort(e)} · modello da ${WhisperEngine.modelSizeMb} MB incluso');
    }
    final caps = controller.capabilities;
    final state = caps == null
        ? tr(zh: '检测中', en: 'checking', zht: '檢查中', ja: '確認中', ko: '확인 중', de: 'wird geprüft', fr: 'vérification', es: 'comprobando', pt: 'verificando', it: 'verifica in corso')
        : caps.ready
            ? tr(zh: '可用', en: 'ready', zht: '可用', ja: '利用可能', ko: '사용 가능', de: 'bereit', fr: 'prêt', es: 'listo', pt: 'pronto', it: 'pronto')
            : tr(zh: '当前语言未就绪', en: 'not ready for this language', zht: '目前語言未就緒', ja: 'この言語は未対応', ko: '이 언어는 준비 안 됨', de: 'für diese Sprache nicht bereit', fr: 'pas prêt pour cette langue', es: 'no disponible en este idioma', pt: 'não pronto para este idioma', it: 'non pronto per questa lingua');
    return tr(zh: '系统设备端 · $state', en: 'System on-device · $state', zht: '系統裝置端 · $state', ja: 'システム（端末内） · $state', ko: '시스템 온디바이스 · $state', de: 'System auf dem Gerät · $state', fr: 'Système sur l’appareil · $state', es: 'Sistema en el dispositivo · $state', pt: 'Sistema no aparelho · $state', it: 'Sistema sul dispositivo · $state');
  }
}

class _ProCard extends StatelessWidget {
  const _ProCard({required this.store});
  final NoteStore store;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 14),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(DsRadius.card),
        border: Border.all(color: c.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('EchoJot Pro', style: display(30, FontWeight.w500, color: c.ink))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
            child: store.pro
                ? Text(tr(zh: '已解锁', en: 'Unlocked', zht: '已解鎖', ja: '解除済み', ko: '해제됨', de: 'Freigeschaltet', fr: 'Débloqué', es: 'Desbloqueado', pt: 'Desbloqueado', it: 'Sbloccato'), style: sys(14, FontWeight.w700, color: c.accent))
                : ProPriceText(fallback: r'$4.99', style: sys(14, FontWeight.w700, color: c.accent, tabular: true)),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          store.pro
              ? tr(zh: '笔记不限数量，可以整本导出。谢谢支持。', en: 'Unlimited notes and full export. Thank you.', zht: '筆記不限數量，可以整本匯出。謝謝支持。', ja: 'メモは無制限、まとめて書き出せます。ありがとうございます。', ko: '메모 무제한, 전체 내보내기 가능. 감사합니다.', de: 'Unbegrenzte Notizen und kompletter Export. Danke!', fr: 'Notes illimitées et export complet. Merci.', es: 'Notas ilimitadas y exportación completa. Gracias.', pt: 'Notas ilimitadas e exportação completa. Obrigado.', it: 'Note illimitate ed esportazione completa. Grazie.')
              : tr(zh: '笔记不限数量，所有文字一次导出。', en: 'Unlimited notes and export all your writing.', zht: '筆記不限數量，所有文字一次匯出。', ja: 'メモは無制限、すべての文章をまとめて書き出し。', ko: '메모 무제한, 모든 글을 한 번에 내보내기.', de: 'Unbegrenzte Notizen und Export aller Texte.', fr: 'Notes illimitées et export de tous vos textes.', es: 'Notas ilimitadas y exporta todo lo que escribes.', pt: 'Notas ilimitadas e exporte tudo o que escreveu.', it: 'Note illimitate ed esporta tutti i tuoi testi.'),
          style: sys(16, FontWeight.w400, height: 22, color: c.muted),
        ),
        if (!store.pro)
          Transform.translate(
            offset: const Offset(-6, 0),
            child: DsLink(label: tr(zh: '了解 Pro', en: 'Explore Pro', zht: '了解 Pro', ja: 'Pro を見る', ko: 'Pro 알아보기', de: 'Pro ansehen', fr: 'Découvrir Pro', es: 'Ver Pro', pt: 'Conhecer o Pro', it: 'Scopri Pro'), trailingIcon: Icons.chevron_right, onPressed: () => showPaywall(context)),
          )
        else
          const SizedBox(height: 8),
      ]),
    );
  }
}

/// The page that backs the privacy claim.
class HowItWorksScreen extends StatelessWidget {
  const HowItWorksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sections = <(IconData, String, String)>[
      (
        Icons.phone_android,
        tr(zh: '转写在你的手机上完成', en: 'Transcribed on your phone', zht: '在你的手機上轉寫', ja: 'この端末で文字起こし', ko: '휴대폰에서 바로 변환', de: 'Transkribiert auf deinem Telefon', fr: 'Transcrit sur votre téléphone', es: 'Transcrito en tu teléfono', pt: 'Transcrito no seu celular', it: 'Trascritto sul tuo telefono'),
        // Platform-split on purpose: naming the other platform inside the
        // app is an App Store rejection (guideline 2.3.10).
        DictationService.needsSpeechPermission
            ? tr(
                zh: '两种引擎，都只在本机运行：「设备端」把声音交给 iOS 内置的设备端语音识别，'
                    '边说边出字；「Whisper 离线」用随应用打包的 Whisper 语音模型'
                    '（约 ${WhisperEngine.modelSizeMb} MB，安装时已包含，不会下载），'
                    '在你停止后转写。听写从不联网——声音和文字都不出这台手机（只有购买与评分会用到 App Store）。',
                en: 'Two engines, both running only on this phone: "On-device" hands your speech to iOS\'s built-in on-device '
                    'recognition and types as you speak; "Whisper offline" uses a '
                    'Whisper speech model bundled inside the app (~'
                    '${WhisperEngine.modelSizeMb} MB, included at install, never '
                    'downloaded) and transcribes after you stop. Dictation never '
                    'goes online — neither audio nor text leaves this device '
                    '(only purchases and the rating link use the App Store).',
                zht: '兩種引擎，都只在本機運行：「裝置端」把聲音交給 iOS 內建的裝置端語音辨識，邊說邊出字；「Whisper 離線」用 App 內附的 Whisper 語音模型（約 ${WhisperEngine.modelSizeMb} MB，安裝時已包含，不會下載），在你停止後轉寫。聽寫從不連網——聲音和文字都不會離開這支手機（只有購買與評分會用到 App Store）。',
                ja: '2 つのエンジンはどちらもこの端末内だけで動きます。「オンデバイス」は iOS 内蔵のオンデバイス音声認識で、話しながら文字にします。「Whisper オフライン」はアプリ内蔵の Whisper 音声モデル（約 ${WhisperEngine.modelSizeMb} MB、インストール時に同梱、ダウンロードなし）で、停止後に文字起こしします。音声入力が通信することはなく、音声も文字も端末の外に出ません（App Store を使うのは購入と評価だけです）。',
                ko: '두 엔진 모두 이 휴대폰에서만 실행됩니다. ‘온디바이스’는 iOS 내장 온디바이스 음성 인식으로 말하는 동안 텍스트를 입력하고, ‘Whisper 오프라인’은 앱에 포함된 Whisper 음성 모델(약 ${WhisperEngine.modelSizeMb}MB, 설치 시 포함, 다운로드 없음)로 멈춘 뒤 변환합니다. 받아쓰기는 온라인에 연결하지 않으며 음성도 텍스트도 기기 밖으로 나가지 않습니다(App Store는 구매와 평가에만 사용).',
                de: 'Zwei Engines, beide nur auf diesem Telefon: „Auf dem Gerät“ übergibt deine Sprache der integrierten On-Device-Erkennung von iOS und schreibt beim Sprechen mit; „Whisper offline“ nutzt ein in der App enthaltenes Whisper-Sprachmodell (~${WhisperEngine.modelSizeMb} MB, bei der Installation enthalten, nie heruntergeladen) und transkribiert nach dem Stoppen. Das Diktat geht nie online – weder Audio noch Text verlassen das Gerät (nur Käufe und der Bewertungslink nutzen den App Store).',
                fr: 'Deux moteurs, tous deux uniquement sur ce téléphone : « Sur l’appareil » confie votre voix à la reconnaissance intégrée d’iOS et écrit pendant que vous parlez ; « Whisper hors ligne » utilise un modèle vocal Whisper fourni avec l’app (~${WhisperEngine.modelSizeMb} Mo, inclus à l’installation, jamais téléchargé) et transcrit après l’arrêt. La dictée ne se connecte jamais — ni l’audio ni le texte ne quittent l’appareil (seuls les achats et le lien de notation utilisent l’App Store).',
                es: 'Dos motores, ambos solo en este teléfono: «En el dispositivo» entrega tu voz al reconocimiento integrado de iOS y escribe mientras hablas; «Whisper sin conexión» usa un modelo de voz Whisper incluido en la app (~${WhisperEngine.modelSizeMb} MB, incluido al instalar, nunca se descarga) y transcribe al detenerte. El dictado nunca se conecta: ni el audio ni el texto salen del dispositivo (solo las compras y el enlace de valoración usan el App Store).',
                pt: 'Dois motores, ambos só neste celular: “No aparelho” entrega sua fala ao reconhecimento integrado do iOS e digita enquanto você fala; “Whisper offline” usa um modelo de voz Whisper incluído no app (~${WhisperEngine.modelSizeMb} MB, incluído na instalação, nunca baixado) e transcreve depois que você para. O ditado nunca fica online — nem o áudio nem o texto saem do aparelho (só as compras e o link de avaliação usam a App Store).',
                it: 'Due motori, entrambi solo su questo telefono: «Sul dispositivo» affida la tua voce al riconoscimento integrato di iOS e scrive mentre parli; «Whisper offline» usa un modello vocale Whisper incluso nell’app (~${WhisperEngine.modelSizeMb} MB, incluso all’installazione, mai scaricato) e trascrive dopo che ti fermi. La dettatura non va mai online: né l’audio né il testo lasciano il dispositivo (solo gli acquisti e il link per valutare usano l’App Store).',
              )
            : tr(
                zh: '两种引擎，都只在本机运行：「设备端」把声音交给系统内置的「设备端语音识别」'
                    '（Android 12 及以上提供），边说边出字；「Whisper 离线」用随应用打包的 '
                    'Whisper 语音模型（约 ${WhisperEngine.modelSizeMb} MB，安装时已包含，'
                    '不会下载），在你停止后转写。应用没有网络权限——声音和文字都不出这台手机。',
                en: 'Two engines, both running only on this phone: "On-device" hands your speech to the system\'s built-in '
                    'on-device recognition (Android 12+) and types as you speak; '
                    '"Whisper offline" uses a Whisper speech model bundled inside '
                    'the app (~${WhisperEngine.modelSizeMb} MB, included at '
                    'install, never downloaded) and transcribes after you stop. '
                    'The app holds no network permission — neither audio nor text '
                    'leaves this device.',
                zht: '兩種引擎，都只在本機運行：「裝置端」把聲音交給系統內建的「裝置端語音辨識」（Android 12 以上提供），邊說邊出字；「Whisper 離線」用 App 內附的 Whisper 語音模型（約 ${WhisperEngine.modelSizeMb} MB，安裝時已包含，不會下載），在你停止後轉寫。App 沒有網路權限——聲音和文字都不會離開這支手機。',
                ja: '2 つのエンジンはどちらもこの端末内だけで動きます。「オンデバイス」はシステム内蔵のオンデバイス音声認識（Android 12 以降）で、話しながら文字にします。「Whisper オフライン」はアプリ内蔵の Whisper 音声モデル（約 ${WhisperEngine.modelSizeMb} MB、インストール時に同梱、ダウンロードなし）で、停止後に文字起こしします。アプリにはネットワーク権限がなく、音声も文字も端末の外に出ません。',
                ko: '두 엔진 모두 이 휴대폰에서만 실행됩니다. ‘온디바이스’는 시스템 내장 온디바이스 음성 인식(Android 12 이상)으로 말하는 동안 텍스트를 입력하고, ‘Whisper 오프라인’은 앱에 포함된 Whisper 음성 모델(약 ${WhisperEngine.modelSizeMb}MB, 설치 시 포함, 다운로드 없음)로 멈춘 뒤 변환합니다. 앱에는 네트워크 권한이 없어 음성도 텍스트도 기기 밖으로 나가지 않습니다.',
                de: 'Zwei Engines, beide nur auf diesem Telefon: „Auf dem Gerät“ übergibt deine Sprache der integrierten On-Device-Spracherkennung des Systems (ab Android 12) und schreibt beim Sprechen mit; „Whisper offline“ nutzt ein in der App enthaltenes Whisper-Sprachmodell (~${WhisperEngine.modelSizeMb} MB, bei der Installation enthalten, nie heruntergeladen) und transkribiert nach dem Stoppen. Die App hat keine Netzwerkberechtigung – weder Audio noch Text verlassen das Gerät.',
                fr: 'Deux moteurs, tous deux uniquement sur ce téléphone : « Sur l’appareil » confie votre voix à la reconnaissance vocale intégrée du système (Android 12+) et écrit pendant que vous parlez ; « Whisper hors ligne » utilise un modèle vocal Whisper fourni avec l’app (~${WhisperEngine.modelSizeMb} Mo, inclus à l’installation, jamais téléchargé) et transcrit après l’arrêt. L’app n’a aucune autorisation réseau — ni l’audio ni le texte ne quittent l’appareil.',
                es: 'Dos motores, ambos solo en este teléfono: «En el dispositivo» entrega tu voz al reconocimiento integrado del sistema (Android 12+) y escribe mientras hablas; «Whisper sin conexión» usa un modelo de voz Whisper incluido en la app (~${WhisperEngine.modelSizeMb} MB, incluido al instalar, nunca se descarga) y transcribe al detenerte. La app no tiene permiso de red: ni el audio ni el texto salen del dispositivo.',
                pt: 'Dois motores, ambos só neste celular: “No aparelho” entrega sua fala ao reconhecimento integrado do sistema (Android 12+) e digita enquanto você fala; “Whisper offline” usa um modelo de voz Whisper incluído no app (~${WhisperEngine.modelSizeMb} MB, incluído na instalação, nunca baixado) e transcreve depois que você para. O app não tem permissão de rede — nem o áudio nem o texto saem do aparelho.',
                it: 'Due motori, entrambi solo su questo telefono: «Sul dispositivo» affida la tua voce al riconoscimento integrato del sistema (Android 12+) e scrive mentre parli; «Whisper offline» usa un modello vocale Whisper incluso nell’app (~${WhisperEngine.modelSizeMb} MB, incluso all’installazione, mai scaricato) e trascrive dopo che ti fermi. L’app non ha permessi di rete: né l’audio né il testo lasciano il dispositivo.',
              ),
      ),
      (
        Icons.mic_off_outlined,
        tr(zh: '录音怎么处理', en: 'What happens to the audio', zht: '錄音怎麼處理', ja: '音声はどう扱われる？', ko: '녹음은 어떻게 처리되나요', de: 'Was mit dem Audio passiert', fr: 'Ce que devient l’audio', es: 'Qué pasa con el audio', pt: 'O que acontece com o áudio', it: 'Cosa succede all’audio'),
        tr(
          en: "The system recognizer listens live without writing an audio file. Whisper temporarily stores a recording in the app’s private storage. After successful transcription, EchoJot deletes the temporary recording. If processing is interrupted, an unfinished recording may remain on the device so you can recover or delete it.",
          zh: "系统识别只在说话时监听，不写入音频文件。 Whisper 会将录音暂时存放在应用私有目录中。转写成功后，EchoJot 会删除临时录音。处理若被中断，未完成的录音可能保留在设备上，以便你恢复或删除。笔记保存在设备上，直到你删除笔记或卸载应用。",
          zht: "系統辨識只在說話時聆聽，不會寫入音訊檔。 Whisper 會暫時把錄音存放在 App 私有空間。轉寫成功後，EchoJot 會刪除暫存錄音。處理若遭中斷，未完成的錄音可能留在裝置上，讓你復原或刪除。筆記保存在裝置上，直到你刪除筆記或移除 App。",
          ja: "システム認識は話している間に音声を処理し、音声ファイルは作成しません。 Whisper は録音をアプリの専用ストレージに一時保存し、文字起こしに成功すると削除します。処理が中断した場合、復元または削除できるよう、未処理の録音が端末に残ることがあります。メモは削除するかアプリをアンインストールするまで端末に保存されます。",
          ko: "시스템 인식은 말하는 동안에만 듣고 오디오 파일을 기록하지 않습니다. Whisper는 녹음을 앱의 비공개 저장소에 임시로 보관하고 받아쓰기가 완료되면 삭제합니다. 처리가 중단되면 복구하거나 삭제할 수 있도록 미완료 녹음이 기기에 남을 수 있습니다. 메모는 직접 삭제하거나 앱을 제거할 때까지 기기에 보관됩니다.",
          de: "Die Systemerkennung hört live zu und schreibt keine Audiodatei. Whisper speichert Aufnahmen vorübergehend im privaten App-Speicher und löscht sie nach erfolgreicher Transkription. Bei einer Unterbrechung kann eine Aufnahme auf dem Gerät bleiben, damit du sie wiederherstellen oder löschen kannst. Notizen bleiben auf dem Gerät, bis du sie löschst oder die App deinstallierst.",
          fr: "La reconnaissance système écoute en direct sans écrire de fichier audio. Whisper conserve temporairement l’enregistrement dans le stockage privé de l’application, puis le supprime après une transcription réussie. Si le traitement est interrompu, un enregistrement peut rester sur l’appareil afin que vous puissiez le récupérer ou le supprimer. Les notes restent sur l’appareil jusqu’à leur suppression ou à la désinstallation de l’application.",
          es: "El reconocimiento del sistema escucha en directo sin escribir un archivo de audio. Whisper guarda temporalmente la grabación en el espacio privado de la app y la elimina cuando la transcripción termina correctamente. Si el proceso se interrumpe, una grabación puede quedar en el dispositivo para que la recuperes o elimines. Las notas permanecen en el dispositivo hasta que las borres o desinstales la app.",
          pt: "O reconhecimento do sistema escuta ao vivo sem gravar um arquivo de áudio. O Whisper guarda a gravação temporariamente no armazenamento privado do app e a exclui após uma transcrição bem-sucedida. Se o processamento for interrompido, uma gravação pode permanecer no aparelho para você recuperar ou excluir. As notas ficam no dispositivo até você excluí-las ou desinstalar o app.",
          it: "Il riconoscimento di sistema ascolta in diretta senza scrivere un file audio. Whisper conserva temporaneamente la registrazione nello spazio privato dell’app e la rimuove dopo una trascrizione riuscita. Se l’elaborazione si interrompe, una registrazione può rimanere sul dispositivo per consentirti di recuperarla o eliminarla. Le note rimangono sul dispositivo finché non le elimini o disinstalli l’app.",
        ),
      ),
      (
        Icons.auto_fix_high_outlined,
        tr(zh: '标点从哪来', en: 'Where punctuation comes from', zht: '標點從哪來', ja: '句読点はどこから？', ko: '문장 부호는 어디서 오나요', de: 'Woher die Satzzeichen kommen', fr: 'D’où vient la ponctuation', es: 'De dónde sale la puntuación', pt: 'De onde vem a pontuação', it: 'Da dove viene la punteggiatura'),
        tr(
          zh: '系统识别器通常不带标点，应用用本地规则给每句补句号、英文自动首字母大写；'
              'Whisper 自己会断句加标点。听错的地方在笔记页可以直接改。',
          en: 'System recognizers usually return no punctuation, so the app adds '
              'sentence endings locally and capitalises Latin sentences; Whisper '
              'punctuates by itself. Anything misheard can be fixed on the note '
              'screen.',
          zht: '系統辨識器通常不帶標點，App 會用本機規則為每句補上句號、英文句首自動大寫；Whisper 自己會斷句加標點。聽錯的地方在筆記頁可以直接修改。',
          ja: 'システムの認識結果には通常句読点がないため、アプリが端末内で文末を補い、英語の文頭を大文字にします。Whisper は自分で句読点を付けます。聞き間違いはメモ画面で直せます。',
          ko: '시스템 인식기는 보통 문장 부호를 붙이지 않아 앱이 기기에서 문장 끝을 채우고 영어 문장 첫 글자를 대문자로 바꿉니다. Whisper는 스스로 문장 부호를 넣습니다. 잘못 들은 부분은 메모 화면에서 고칠 수 있습니다.',
          de: 'Die Systemerkennung liefert meist keine Satzzeichen, daher setzt die App Satzenden lokal und schreibt lateinische Sätze groß; Whisper setzt Satzzeichen selbst. Falsch Gehörtes lässt sich auf der Notizseite korrigieren.',
          fr: 'La reconnaissance système ne renvoie généralement pas de ponctuation : l’app ajoute les fins de phrase en local et met une majuscule aux phrases en alphabet latin ; Whisper ponctue tout seul. Ce qui a été mal compris se corrige sur l’écran de la note.',
          es: 'El reconocimiento del sistema no suele devolver puntuación, así que la app añade los finales de frase en el dispositivo y pone mayúscula a las frases en alfabeto latino; Whisper puntúa por sí mismo. Lo que se oiga mal se corrige en la pantalla de la nota.',
          pt: 'O reconhecimento do sistema normalmente não devolve pontuação, então o app adiciona os finais de frase localmente e coloca maiúscula nas frases em alfabeto latino; o Whisper pontua sozinho. O que for ouvido errado pode ser corrigido na tela da nota.',
          it: 'Il riconoscimento di sistema di solito non restituisce punteggiatura, quindi l’app aggiunge localmente i punti finali e mette la maiuscola alle frasi in alfabeto latino; Whisper punteggia da solo. Ciò che è stato frainteso si corregge nella schermata della nota.',
        ),
      ),
      (
        Icons.shield_outlined,
        tr(zh: '不可用时会明说，不偷偷联网', en: 'Honest when unavailable', zht: '無法使用時會明說，不偷偷連網', ja: '使えないときは正直に伝えます', ko: '안 될 때는 솔직하게', de: 'Ehrlich, wenn es nicht geht', fr: 'Honnête quand ce n’est pas possible', es: 'Honesto cuando no está disponible', pt: 'Honesto quando não está disponível', it: 'Onesto quando non è disponibile'),
        DictationService.needsSpeechPermission
            ? tr(
                zh: '如果 iOS 的离线听写没开启、或当前语言没有离线识别，应用会告诉你怎么处理，'
                    '并提供「改用 Whisper 离线」——绝不会为了「能用」改成联网识别。'
                    '系统识别的语种取决于 iOS 提供了哪些离线语言；Whisper 自带近百种语言。',
                en: 'If offline dictation is switched off, or the current language '
                    'has no offline recognition, the app tells you what to do and '
                    'offers "Use Whisper offline" — it never switches to online '
                    'recognition just to appear to work. The system engine\'s '
                    'languages are the offline ones iOS provides; Whisper brings '
                    '~100 languages of its own.',
                zht: '如果 iOS 的離線聽寫沒有開啟，或目前語言沒有離線辨識，App 會告訴你怎麼處理，並提供「改用 Whisper 離線」——絕不會為了「能用」改成連網辨識。系統辨識的語言取決於 iOS 提供哪些離線語言；Whisper 內附近百種語言。',
                ja: 'iOS のオフライン音声入力がオフの場合や、現在の言語にオフライン認識がない場合は、対処方法を案内し「Whisper オフラインを使う」を提示します。動いているように見せるためにオンライン認識に切り替えることはありません。システム認識の言語は iOS が提供するオフライン言語に限られ、Whisper は約 100 言語を内蔵しています。',
                ko: 'iOS 오프라인 받아쓰기가 꺼져 있거나 현재 언어에 오프라인 인식이 없으면, 앱이 해결 방법을 알려 주고 ‘Whisper 오프라인 사용’을 제안합니다. 작동하는 것처럼 보이려고 온라인 인식으로 바꾸지 않습니다. 시스템 엔진의 언어는 iOS가 제공하는 오프라인 언어이며, Whisper는 약 100개 언어를 자체 내장합니다.',
                de: 'Ist das Offline-Diktat aus oder hat die aktuelle Sprache keine Offline-Erkennung, sagt dir die App, was zu tun ist, und bietet „Whisper offline nutzen“ an – sie wechselt nie zur Online-Erkennung, nur um zu funktionieren. Die Sprachen der Systemerkennung sind die Offline-Sprachen von iOS; Whisper bringt rund 100 eigene Sprachen mit.',
                fr: 'Si la dictée hors ligne est désactivée ou si la langue actuelle n’a pas de reconnaissance hors ligne, l’app vous dit quoi faire et propose « Utiliser Whisper hors ligne » — elle ne passe jamais à la reconnaissance en ligne juste pour sembler fonctionner. Les langues du moteur système sont les langues hors ligne d’iOS ; Whisper en apporte une centaine.',
                es: 'Si el dictado sin conexión está desactivado o el idioma actual no tiene reconocimiento sin conexión, la app te dice qué hacer y ofrece «Usar Whisper sin conexión»; nunca pasa al reconocimiento en línea solo para parecer que funciona. Los idiomas del motor del sistema son los sin conexión que ofrece iOS; Whisper trae unos 100 propios.',
                pt: 'Se o ditado offline estiver desativado ou o idioma atual não tiver reconhecimento offline, o app diz o que fazer e oferece “Usar o Whisper offline” — ele nunca muda para reconhecimento online só para parecer que funciona. Os idiomas do motor do sistema são os offline do iOS; o Whisper traz cerca de 100 próprios.',
                it: 'Se la dettatura offline è disattivata o la lingua attuale non ha il riconoscimento offline, l’app ti dice cosa fare e propone «Usa Whisper offline»: non passa mai al riconoscimento online solo per sembrare funzionante. Le lingue del motore di sistema sono quelle offline di iOS; Whisper ne porta circa 100 sue.',
              )
            : tr(
                zh: '如果系统里没装设备端语言包，应用会告诉你去哪里下载，并提供「改用 Whisper 离线」'
                    '——绝不会为了「能用」改成联网识别。系统识别的语种取决于系统装了哪些语言包；'
                    'Whisper 自带近百种语言。',
                en: 'If no on-device language pack is installed, the app tells you '
                    'where to get one and offers "Use Whisper offline" — it never '
                    'switches to online recognition just to appear to work. The '
                    'system engine\'s languages depend on the packs your system '
                    'has; Whisper brings ~100 languages of its own.',
                zht: '如果系統沒有安裝裝置端語言包，App 會告訴你去哪裡下載，並提供「改用 Whisper 離線」——絕不會為了「能用」改成連網辨識。系統辨識的語言取決於系統安裝了哪些語言包；Whisper 內附近百種語言。',
                ja: 'オンデバイスの言語パックが入っていない場合は入手先を案内し、「Whisper オフラインを使う」を提示します。動いているように見せるためにオンライン認識に切り替えることはありません。システム認識の言語は入っている言語パック次第で、Whisper は約 100 言語を内蔵しています。',
                ko: '온디바이스 언어 팩이 설치되어 있지 않으면 받을 곳을 알려 주고 ‘Whisper 오프라인 사용’을 제안합니다. 작동하는 것처럼 보이려고 온라인 인식으로 바꾸지 않습니다. 시스템 엔진의 언어는 설치된 언어 팩에 따라 다르며, Whisper는 약 100개 언어를 자체 내장합니다.',
                de: 'Ist kein On-Device-Sprachpaket installiert, sagt dir die App, wo du eines bekommst, und bietet „Whisper offline nutzen“ an – sie wechselt nie zur Online-Erkennung, nur um zu funktionieren. Die Sprachen der Systemerkennung hängen von den installierten Paketen ab; Whisper bringt rund 100 eigene Sprachen mit.',
                fr: 'Si aucun pack de langue n’est installé, l’app vous indique où en obtenir un et propose « Utiliser Whisper hors ligne » — elle ne passe jamais à la reconnaissance en ligne juste pour sembler fonctionner. Les langues du moteur système dépendent des packs installés ; Whisper en apporte une centaine.',
                es: 'Si no hay ningún paquete de idioma instalado, la app te dice dónde conseguirlo y ofrece «Usar Whisper sin conexión»; nunca pasa al reconocimiento en línea solo para parecer que funciona. Los idiomas del motor del sistema dependen de los paquetes instalados; Whisper trae unos 100 propios.',
                pt: 'Se nenhum pacote de idioma estiver instalado, o app diz onde conseguir um e oferece “Usar o Whisper offline” — ele nunca muda para reconhecimento online só para parecer que funciona. Os idiomas do motor do sistema dependem dos pacotes instalados; o Whisper traz cerca de 100 próprios.',
                it: 'Se non è installato alcun pacchetto lingua, l’app ti dice dove ottenerlo e propone «Usa Whisper offline»: non passa mai al riconoscimento online solo per sembrare funzionante. Le lingue del motore di sistema dipendono dai pacchetti installati; Whisper ne porta circa 100 sue.',
              ),
      ),
      (
        Icons.code,
        tr(zh: '开源组件', en: 'Open-source components', zht: '開源元件', ja: 'オープンソース', ko: '오픈소스 구성 요소', de: 'Open-Source-Komponenten', fr: 'Composants open source', es: 'Componentes de código abierto', pt: 'Componentes de código aberto', it: 'Componenti open source'),
        tr(
          zh: 'Whisper 引擎基于 whisper.cpp（MIT 许可）与 OpenAI Whisper 模型权重（MIT）；'
              '音频格式处理使用 FFmpeg（LGPL v3）。这些组件同样只在本机运行。',
          en: 'The Whisper engine is built on whisper.cpp (MIT licence) and the '
              'OpenAI Whisper model weights (MIT); audio format handling uses '
              'FFmpeg (LGPL v3). These components, too, run only on this phone.',
          zht: 'Whisper 引擎基於 whisper.cpp（MIT 授權）與 OpenAI Whisper 模型權重（MIT）；音訊格式處理使用 FFmpeg（LGPL v3）。這些元件同樣只在本機運行。',
          ja: 'Whisper エンジンは whisper.cpp（MIT ライセンス）と OpenAI Whisper のモデル重み（MIT）を使用し、音声形式の処理には FFmpeg（LGPL v3）を使っています。これらもすべて端末内だけで動作します。',
          ko: 'Whisper 엔진은 whisper.cpp(MIT 라이선스)와 OpenAI Whisper 모델 가중치(MIT)를 기반으로 하며, 오디오 형식 처리에는 FFmpeg(LGPL v3)를 사용합니다. 이 구성 요소들도 모두 휴대폰 안에서만 실행됩니다.',
          de: 'Die Whisper-Engine basiert auf whisper.cpp (MIT-Lizenz) und den OpenAI-Whisper-Modellgewichten (MIT); für Audioformate wird FFmpeg (LGPL v3) genutzt. Auch diese Komponenten laufen nur auf diesem Telefon.',
          fr: 'Le moteur Whisper repose sur whisper.cpp (licence MIT) et les poids du modèle OpenAI Whisper (MIT) ; le traitement des formats audio utilise FFmpeg (LGPL v3). Ces composants tournent eux aussi uniquement sur ce téléphone.',
          es: 'El motor Whisper se basa en whisper.cpp (licencia MIT) y en los pesos del modelo OpenAI Whisper (MIT); el manejo de formatos de audio usa FFmpeg (LGPL v3). Estos componentes también funcionan solo en este teléfono.',
          pt: 'O motor Whisper é baseado no whisper.cpp (licença MIT) e nos pesos do modelo OpenAI Whisper (MIT); o tratamento de formatos de áudio usa o FFmpeg (LGPL v3). Esses componentes também rodam só neste celular.',
          it: 'Il motore Whisper si basa su whisper.cpp (licenza MIT) e sui pesi del modello OpenAI Whisper (MIT); la gestione dei formati audio usa FFmpeg (LGPL v3). Anche questi componenti funzionano solo su questo telefono.',
        ),
      ),
    ];

    final c = DsColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '离线听写原理', en: 'How it works', zht: '離線聽寫原理', ja: 'しくみ', ko: '작동 방식', de: 'So funktioniert’s', fr: 'Fonctionnement', es: 'Cómo funciona', pt: 'Como funciona', it: 'Come funziona')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          children: [
            for (final (icon, lead, body) in sections)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 20),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(padding: const EdgeInsets.only(top: 4), child: Icon(icon, size: 22, color: c.accent)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(lead, style: display(22, FontWeight.w500, height: 28, color: c.ink)),
                      const SizedBox(height: 8),
                      Text(body, style: sys(15, FontWeight.w400, height: 22, color: c.ink)),
                    ]),
                  ),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}

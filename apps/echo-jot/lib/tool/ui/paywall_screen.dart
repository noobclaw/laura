import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../note.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'wave.dart';

/// Free tier: this many notes. Reading, copying and exporting existing notes
/// stay available at the limit; nothing is ever discarded.
const int freeNoteLimit = 30;

/// True if the user may start another note; at the limit the paywall says
/// why. A purchase made there lets dictation start straight away.
Future<bool> checkNoteQuota(BuildContext context, NoteStore store) async {
  if (store.pro || store.notes.length < freeNoteLimit) return true;
  await showPaywall(context,
      store: store,
      reason: tr(
        zh: '免费版可保存 $freeNoteLimit 条笔记，你已经用满了。已有的笔记照常阅读、复制，也可以逐条分享。',
        en: 'The free plan keeps $freeNoteLimit notes and yours are full. Existing notes can still be read, copied and shared one by one.',
        zht: '免費版可保存 $freeNoteLimit 則筆記，你已經用滿了。已有的筆記照常閱讀、複製，也可以逐則分享。',
        ja: '無料版で保存できるメモは $freeNoteLimit 件で、すでにいっぱいです。これまでのメモは引き続き読む・コピーする・1 件ずつ共有することができます。',
        ko: '무료 버전은 메모 $freeNoteLimit개까지 저장할 수 있고 이미 가득 찼습니다. 기존 메모는 계속 읽고, 복사하고, 하나씩 공유할 수 있어요.',
        de: 'Die Gratisversion speichert $freeNoteLimit Notizen, und deine sind voll. Vorhandene Notizen kannst du weiter lesen, kopieren und einzeln teilen.',
        fr: 'La version gratuite garde $freeNoteLimit notes et vous les avez toutes utilisées. Vos notes restent lisibles, copiables et partageables une à une.',
        es: 'El plan gratuito guarda $freeNoteLimit notas y ya están todas ocupadas. Puedes seguir leyendo, copiando y compartiendo tus notas una a una.',
        pt: 'O plano gratuito guarda $freeNoteLimit notas e as suas já estão completas. Suas notas continuam disponíveis para ler, copiar e compartilhar uma a uma.',
        it: 'Il piano gratuito conserva $freeNoteLimit note e le tue sono al completo. Puoi ancora leggere, copiare e condividere le note una per una.',
      ));
  return store.pro;
}

/// Full-screen paywall with the store's own localized price ($4.99 only
/// until the store answers). The Pro flag is flipped by PurchaseService's
/// onUnlocked (main.dart), so restores arrive the same way.
Future<void> showPaywall(
  BuildContext context, {
  String? reason,
  NoteStore? store,
}) {
  PurchaseService.instance.ensurePrice();
  return Navigator.of(context).push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => ProUnlockCloser(
      child: PaywallScreen(reason: reason, store: store),
    ),
  ));
}

class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key, this.reason, this.store});
  final String? reason;
  final NoteStore? store;

  @override
  Widget build(BuildContext context) {
    final ps = PurchaseService.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([?store, ps.buying, ps.restoring]),
      builder: (context, _) => _buildPaywall(context, ps),
    );
  }

  Widget _buildPaywall(BuildContext context, PurchaseService ps) {
    final isBuying = ps.buying.value;
    final isRestoring = ps.restoring.value;
    final isPro = store?.pro ?? false;
    final c = DsColors.of(context);
    Widget benefit(String t, String s) => Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 2), child: Icon(Icons.check, size: 22, color: c.ink)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: sys(17, FontWeight.w600, height: 24, color: c.ink)),
                const SizedBox(height: 4),
                Text(s, style: sys(15, FontWeight.w400, height: 21, color: c.muted)),
              ]),
            ),
          ]),
        );
    return Scaffold(
      backgroundColor: c.bg,
      appBar: const DsTopBar(close: true),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SizedBox(height: 18),
                Text(tr(zh: '值得留下的念头', en: 'An idea worth keeping', zht: '值得留下的念頭', ja: '残しておきたい思いつき', ko: '간직할 만한 생각', de: 'Eine Idee, die bleibt', fr: 'Une idée à garder', es: 'Una idea que guardar', pt: 'Uma ideia para guardar', it: 'Un’idea da tenere'), style: display(30, FontWeight.w500, color: c.ink)),
                Container(width: 2, height: 28, margin: const EdgeInsets.only(top: 6), color: c.accent),
                const VoiceLine(levels: [], demo: true, height: 40),
              ]),
            ),
            const SizedBox(height: 40),
            Text(tr(zh: 'EchoJot Pro', en: 'EchoJot Pro', zht: 'EchoJot Pro', ja: 'EchoJot Pro', ko: 'EchoJot Pro', de: 'EchoJot Pro', fr: 'EchoJot Pro', es: 'EchoJot Pro', pt: 'EchoJot Pro', it: 'EchoJot Pro'), style: display(48, FontWeight.w500, height: 54, color: c.ink)),
            const SizedBox(height: 8),
            Text(reason ?? tr(zh: '给你的想法多留些地方。', en: 'More room for the way you think.', zht: '給你的想法多留些空間。', ja: 'あなたの考えに、もっと余白を。', ko: '당신의 생각을 위한 더 넓은 공간.', de: 'Mehr Platz für deine Gedanken.', fr: 'Plus de place pour vos idées.', es: 'Más espacio para tus ideas.', pt: 'Mais espaço para as suas ideias.', it: 'Più spazio per i tuoi pensieri.'),
                style: sys(17, FontWeight.w400, height: 24, color: c.muted)),
            const SizedBox(height: 28),
            benefit(tr(zh: '每个念头都留下', en: 'Keep every spoken thought', zht: '每個念頭都留下', ja: '話した思いつきをすべて残す', ko: '말한 생각을 모두 간직', de: 'Jeden Gedanken behalten', fr: 'Gardez chaque idée dictée', es: 'Guarda cada idea dictada', pt: 'Guarde cada ideia falada', it: 'Tieni ogni pensiero dettato'),
                tr(zh: '笔记不限数量，免费版 $freeNoteLimit 条。', en: 'Unlimited notes instead of the free $freeNoteLimit.', zht: '筆記不限數量，免費版 $freeNoteLimit 則。', ja: 'メモは無制限（無料版は $freeNoteLimit 件）。', ko: '메모 무제한 (무료 버전은 $freeNoteLimit개).', de: 'Unbegrenzt viele Notizen statt $freeNoteLimit gratis.', fr: 'Notes illimitées au lieu de $freeNoteLimit en gratuit.', es: 'Notas ilimitadas en vez de las $freeNoteLimit gratis.', pt: 'Notas ilimitadas em vez das $freeNoteLimit grátis.', it: 'Note illimitate invece delle $freeNoteLimit gratuite.')),
            benefit(tr(zh: '整本导出', en: 'Export your complete notebook', zht: '整本匯出', ja: 'すべてのメモを書き出す', ko: '노트 전체 내보내기', de: 'Das ganze Notizbuch exportieren', fr: 'Exportez tout votre carnet', es: 'Exporta todo tu cuaderno', pt: 'Exporte o caderno inteiro', it: 'Esporta tutto il quaderno'),
                tr(zh: '所有笔记合成一份文本导出。', en: 'All notes together in one text export.', zht: '所有筆記合成一份文字匯出。', ja: 'すべてのメモを 1 つのテキストに。', ko: '모든 메모를 하나의 텍스트로 내보냅니다.', de: 'Alle Notizen in einem Textexport.', fr: 'Toutes vos notes dans un seul export texte.', es: 'Todas las notas en una sola exportación de texto.', pt: 'Todas as notas num único arquivo de texto.', it: 'Tutte le note in un’unica esportazione di testo.')),
            benefit(tr(zh: '两种引擎都离线', en: 'Stay offline with either engine', zht: '兩種引擎都離線', ja: 'どちらのエンジンもオフライン', ko: '두 엔진 모두 오프라인', de: 'Offline mit beiden Engines', fr: 'Hors ligne avec les deux moteurs', es: 'Sin conexión con ambos motores', pt: 'Offline com os dois motores', it: 'Offline con entrambi i motori'),
                tr(zh: '设备端识别和 Whisper 都照常可用。', en: 'On-device and Whisper remain available.', zht: '裝置端辨識和 Whisper 都照常可用。', ja: 'オンデバイスも Whisper も引き続き使えます。', ko: '온디바이스와 Whisper 모두 계속 사용할 수 있어요.', de: 'On-Device und Whisper bleiben verfügbar.', fr: 'Sur l’appareil et Whisper restent disponibles.', es: 'El reconocimiento del dispositivo y Whisper siguen disponibles.', pt: 'No aparelho e Whisper continuam disponíveis.', it: 'Sul dispositivo e Whisper restano disponibili.')),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                flex: 3,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(zh: '一次买断', en: 'One-time purchase', zht: '一次買斷', ja: '買い切り', ko: '한 번 구매', de: 'Einmalkauf', fr: 'Achat unique', es: 'Pago único', pt: 'Compra única', it: 'Acquisto unico'), style: sys(17, FontWeight.w400, color: c.ink)),
                  const SizedBox(height: 2),
                  Text(tr(zh: '不是订阅', en: 'No subscription', zht: '不是訂閱', ja: 'サブスクではありません', ko: '구독 아님', de: 'Kein Abo', fr: 'Sans abonnement', es: 'Sin suscripción', pt: 'Sem assinatura', it: 'Nessun abbonamento'), style: sys(15, FontWeight.w400, color: c.muted)),
                ]),
              ),
              const SizedBox(width: 12),
              Flexible(
                flex: 2,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: ProPriceText(
                    fallback: r'$4.99',
                    style: display(44, FontWeight.w500, color: c.ink, tabular: true),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 26),
            DsButton(
              loading: isBuying,
              label: isPro
                  ? tr(
                      zh: 'Pro 已解锁',
                      en: 'Pro is unlocked',
                      zht: 'Pro 已解鎖',
                      ja: 'Pro は解除済みです',
                      ko: 'Pro가 잠금 해제되었습니다',
                      de: 'Pro ist freigeschaltet',
                      fr: 'Pro est débloqué',
                      es: 'Pro está desbloqueado',
                      pt: 'O Pro está desbloqueado',
                      it: 'Pro è sbloccato',
                    )
                  : tr(zh: '解锁 Pro', en: 'Unlock Pro', zht: '解鎖 Pro', ja: 'Pro を解除', ko: 'Pro 잠금 해제', de: 'Pro freischalten', fr: 'Débloquer Pro', es: 'Desbloquear Pro', pt: 'Desbloquear Pro', it: 'Sblocca Pro'),
              onPressed: isPro || isRestoring ? null : ps.buyPro,
            ),
            const SizedBox(height: 10),
            Center(
              child: DsLink(
                label: tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'),
                color: c.muted,
                onPressed: isBuying || isRestoring ? null : ps.restore,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(alignment: WrapAlignment.center, spacing: 16, children: [
              DsLink(
                  label: tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'),
                  color: c.muted,
                  onPressed: () => openPrivacyPolicy(context)),
              DsLink(
                  label: tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용 약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Condiciones de uso', pt: 'Termos de uso', it: 'Condizioni d’uso'),
                  color: c.muted,
                  onPressed: () => openTextPage(context, tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용 약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Condiciones de uso', pt: 'Termos de uso', it: 'Condizioni d’uso'), termsText())),
            ]),
          ],
        ),
      ),
    );
  }
}

String termsText() {
  if (defaultTargetPlatform != TargetPlatform.iOS &&
      defaultTargetPlatform != TargetPlatform.macOS) {
    const url = 'https://play.google.com/intl/en_us/about/play-terms/';
    return tr(
      zh: '使用本 App 须遵守 Google Play 服务条款。\n$url\n\nPro 为一次性购买。请使用购买时的 Google Play 账号恢复购买。',
      en: 'Use of this app is subject to the Google Play Terms of Service.\n$url\n\nPro is a one-time purchase. Use Restore purchases with the same Google Play account you used to buy Pro.',
      zht: '使用本 App 須遵守 Google Play 服務條款。\n$url\n\nPro 為一次性購買。請使用購買時的 Google Play 帳號恢復購買。',
      ja: '本アプリには Google Play 利用規約が適用されます。\n$url\n\nPro は買い切りです。購入時と同じ Google Play アカウントで「購入を復元」を選んでください。',
      ko: '이 앱에는 Google Play 서비스 약관이 적용됩니다.\n$url\n\nPro는 한 번만 구매하면 됩니다. 구매에 사용한 Google Play 계정으로 구매를 복원하세요.',
      de: 'Für diese App gelten die Nutzungsbedingungen von Google Play.\n$url\n\nPro ist ein Einmalkauf. Stelle den Kauf mit demselben Google-Play-Konto wieder her.',
      fr: 'Les conditions d’utilisation de Google Play s’appliquent à cette application.\n$url\n\nPro est un achat unique. Restaurez-le avec le même compte Google Play.',
      es: 'Esta aplicación está sujeta a las condiciones del servicio de Google Play.\n$url\n\nPro es un pago único. Restaura la compra con la misma cuenta de Google Play.',
      pt: 'Este app está sujeito aos Termos de Serviço do Google Play.\n$url\n\nO Pro é uma compra única. Restaure a compra com a mesma conta do Google Play.',
      it: 'A questa app si applicano i Termini di servizio di Google Play.\n$url\n\nPro è un acquisto unico. Ripristina l’acquisto con lo stesso account Google Play.',
    );
  }
  return tr(
      zh: '本 App 的使用受 Apple 标准最终用户许可协议（EULA）约束：\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro 为一次性购买，不是订阅；在同一 Apple 账号下可随时「恢复购买」。',
      en: 'Use of this app is governed by Apple’s Standard End User License Agreement (EULA):\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro is a one-time purchase, not a subscription. Use Restore purchases on the same Apple account at any time.',
      zht: '本 App 的使用受 Apple 標準終端使用者授權合約（EULA）約束：\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro 為一次性購買，不是訂閱；在同一 Apple 帳號下可隨時「恢復購買」。',
      ja: '本アプリの利用には Apple の標準使用許諾契約（EULA）が適用されます：\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro はサブスクではなく買い切りです。同じ Apple アカウントでいつでも「購入を復元」できます。',
      ko: '이 앱의 사용에는 Apple 표준 최종 사용자 라이선스 계약(EULA)이 적용됩니다:\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro는 구독이 아닌 한 번 구매입니다. 같은 Apple 계정이라면 언제든 ‘구매 복원’을 사용할 수 있습니다.',
      de: 'Für die Nutzung dieser App gilt Apples Standard-Endbenutzer-Lizenzvertrag (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro ist ein Einmalkauf, kein Abo. Mit „Käufe wiederherstellen“ bekommst du es mit demselben Apple-Account jederzeit zurück.',
      fr: 'L’utilisation de cette app est régie par le contrat de licence utilisateur final standard d’Apple (EULA) :\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro est un achat unique, pas un abonnement. Utilisez « Restaurer les achats » avec le même compte Apple à tout moment.',
      es: 'El uso de esta app se rige por el Contrato de Licencia de Usuario Final estándar de Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro es un pago único, no una suscripción. Usa «Restaurar compras» con la misma cuenta de Apple cuando quieras.',
      pt: 'O uso deste app é regido pelo Contrato de Licença de Usuário Final padrão da Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nO Pro é uma compra única, não uma assinatura. Use “Restaurar compras” com a mesma conta Apple a qualquer momento.',
      it: 'L’uso di questa app è regolato dal Contratto di licenza standard per l’utente finale di Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro è un acquisto unico, non un abbonamento. Usa «Ripristina acquisti» con lo stesso account Apple in qualsiasi momento.',
    );
}

void openPrivacyPolicy(BuildContext context) {
  openTextPage(
    context,
    tr(
      zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー',
      ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad',
      pt: 'Privacidade', it: 'Privacy',
    ),
    Branding.privacyPolicy,
    footer: TextButton.icon(
      icon: const Icon(Icons.open_in_new),
      label: Text(tr(
        zh: '在官网查看', en: 'View on the website', zht: '在官網查看', ja: 'ウェブサイトで表示',
        ko: '웹사이트에서 보기', de: 'Auf der Website ansehen', fr: 'Voir sur le site',
        es: 'Ver en el sitio web', pt: 'Ver no site', it: 'Apri sul sito',
      )),
      onPressed: () async {
        var opened = false;
        try {
          opened = await launchUrl(Branding.privacyPolicyUri, mode: LaunchMode.externalApplication);
        } on PlatformException {
          // The offline copy stays available if the browser cannot open.
        }
        if (!opened && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(Branding.privacyPolicyUri.toString())),
          );
        }
      },
    ),
  );
}

void openTextPage(BuildContext context, String title, String body, {Widget? footer}) {
  Navigator.of(context).push(MaterialPageRoute(builder: (ctx) {
    final c = DsColors.of(ctx);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: title),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(body.trim(), style: DsText.body(c).copyWith(height: 1.55)),
              ?footer,
            ],
          ),
        ),
      ),
    );
  }));
}

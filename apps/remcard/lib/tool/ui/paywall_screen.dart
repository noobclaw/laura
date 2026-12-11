import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../store.dart';
import 'rc_tokens.dart';
import 'rc_widgets.dart';

/// Full-screen paywall: what Pro adds, the store's real price (localized by
/// StoreKit; `$4.99` only if the store is unreachable), Unlock, Restore.
Future<void> showPaywall(BuildContext context) {
  PurchaseService.instance.ensurePrice();
  return Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const ProUnlockCloser(child: PaywallScreen())));
}

class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    final ps = PurchaseService.instance;
    Widget benefit(String t, String s) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.check, size: 20, color: c.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: sys(16, FontWeight.w600, color: c.ink)),
                const SizedBox(height: 2),
                Text(s, style: RcText.small(c)),
              ]),
            ),
          ]),
        );
    return Scaffold(
      backgroundColor: c.bg,
      appBar: const RcTopBar(close: true),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([ps.buying, ps.restoring]),
          builder: (context, _) {
            final isBuying = ps.buying.value;
            final isRestoring = ps.restoring.value;
            return ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            // Unnumbered illustration: no invented counts on the paywall.
            Center(
              child: ExcludeSemantics(
                child: SizedBox(
                  width: 190,
                  height: 150,
                  child: Stack(alignment: Alignment.center, children: [
                    for (final (i, a) in const [-.10, .06, 0.0].indexed)
                      Transform.translate(
                        offset: Offset(0, 8.0 * (2 - i)),
                        child: Transform.rotate(
                          angle: a,
                          child: Container(
                            width: 150,
                            height: 104,
                            decoration: BoxDecoration(
                              color: i == 2 ? c.paper : c.soft,
                              borderRadius: BorderRadius.circular(RcRadius.card),
                              border: Border.all(color: c.line),
                            ),
                            // The front card shows a card, not an invented
                            // due count: one word and its reading.
                            child: i == 2
                                ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                    Text('記得', style: nunito(30, FontWeight.w700, color: c.ink)),
                                    const SizedBox(height: 2),
                                    Text(tr(zh: '记住 · 不忘', en: 'remember · keep', zht: '記住 · 不忘', ja: '覚える · 忘れない', ko: '기억하기 · 잊지 않기', de: 'merken · behalten', fr: 'retenir · garder', es: 'recordar · retener', pt: 'lembrar · guardar', it: 'ricordare · tenere'), style: RcText.caption(c)),
                                  ])
                                : null,
                          ),
                        ),
                      ),
                    // Default target retention: a real setting, not a score.
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(color: c.bg, shape: BoxShape.circle),
                        child: Stack(alignment: Alignment.center, children: [
                          SizedBox(
                            width: 44,
                            height: 44,
                            child: CircularProgressIndicator(value: .9, strokeWidth: 4, color: c.accent, backgroundColor: c.line),
                          ),
                          Text('90%', style: sys(12, FontWeight.w700, color: c.ink)),
                        ]),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Center(child: Text(tr(zh: '目标记忆保持率 · FSRS', en: 'Target recall · FSRS', zht: '目標記憶保持率 · FSRS', ja: '目標保持率 · FSRS', ko: '목표 기억률 · FSRS', de: 'Ziel-Behaltensrate · FSRS', fr: 'Rétention visée · FSRS', es: 'Retención objetivo · FSRS', pt: 'Retenção desejada · FSRS', it: 'Ritenzione obiettivo · FSRS'), style: RcText.caption(c))),
            const SizedBox(height: 10),
            Text('Remcard Pro', style: RcText.page(c)),
            const SizedBox(height: 6),
            Text(tr(zh: '每门语言、每个主题、每个想法，都有自己的牌组。', en: 'A deck for every language, topic and idea.', zht: '每種語言、每個主題、每個想法,都有自己的牌組。', ja: '言語ごと、テーマごと、アイデアごとにデッキを。', ko: '언어마다, 주제마다, 아이디어마다 덱 하나씩.', de: 'Ein Stapel für jede Sprache, jedes Thema, jede Idee.', fr: 'Un paquet pour chaque langue, sujet et idée.', es: 'Un mazo para cada idioma, tema e idea.', pt: 'Um baralho para cada idioma, tema e ideia.', it: 'Un mazzo per ogni lingua, argomento e idea.'),
                style: RcText.body(c).copyWith(color: c.muted)),
            const SizedBox(height: 22),
            benefit(tr(zh: '牌组不限数量', en: 'Make room for every subject', zht: '牌組不限數量', ja: 'デッキ数は無制限', ko: '덱 개수 무제한', de: 'Platz für jedes Fach', fr: 'De la place pour chaque sujet', es: 'Espacio para cada materia', pt: 'Espaço para cada assunto', it: 'Spazio per ogni materia'),
                tr(zh: '免费版 ${RemcardStore.freeDeckLimit} 个牌组，Pro 不限。', en: 'Unlimited decks, instead of the free ${RemcardStore.freeDeckLimit}.', zht: '免費版 ${RemcardStore.freeDeckLimit} 個牌組,Pro 不限。', ja: '無料版はデッキ${RemcardStore.freeDeckLimit}個まで。Pro なら無制限。', ko: '무료판은 덱 ${RemcardStore.freeDeckLimit}개, Pro는 무제한.', de: 'Unbegrenzt viele Stapel statt ${RemcardStore.freeDeckLimit} in der Gratisversion.', fr: 'Paquets illimités, au lieu de ${RemcardStore.freeDeckLimit} en version gratuite.', es: 'Mazos ilimitados, en lugar de ${RemcardStore.freeDeckLimit} en la versión gratis.', pt: 'Baralhos ilimitados, em vez de ${RemcardStore.freeDeckLimit} na versão grátis.', it: 'Mazzi illimitati, invece dei ${RemcardStore.freeDeckLimit} della versione gratuita.')),
            benefit(tr(zh: '卡片一张都不限', en: 'Keep all your cards', zht: '卡片張數不限', ja: 'カードは無制限', ko: '카드는 무제한', de: 'Alle Karten behalten', fr: 'Gardez toutes vos cartes', es: 'Conserva todas tus tarjetas', pt: 'Guarde todos os seus cartões', it: 'Tieni tutte le tue carte'),
                tr(zh: '两个版本卡片数量都不限。', en: 'Cards are unlimited, on every plan.', zht: '兩種版本的卡片數量都不限。', ja: 'カードの枚数はどのプランでも無制限です。', ko: '카드 수는 어떤 버전이든 무제한입니다.', de: 'Karten sind in jeder Version unbegrenzt.', fr: 'Les cartes sont illimitées, quelle que soit la version.', es: 'Las tarjetas son ilimitadas en todas las versiones.', pt: 'Os cartões são ilimitados em todas as versões.', it: 'Le carte sono illimitate in ogni versione.')),
            benefit(tr(zh: '一直离线', en: 'Keep learning offline', zht: '一直離線', ja: 'ずっとオフライン', ko: '계속 오프라인', de: 'Offline weiterlernen', fr: 'Apprenez hors ligne', es: 'Aprende sin conexión', pt: 'Estude offline', it: 'Studia offline'),
                tr(zh: '无账号、无订阅、不上传。', en: 'No account, no subscription, no upload.', zht: '無帳號、無訂閱、不上傳。', ja: 'アカウントなし、サブスクなし、アップロードなし。', ko: '계정 없음, 구독 없음, 업로드 없음.', de: 'Kein Konto, kein Abo, kein Upload.', fr: 'Pas de compte, pas d’abonnement, aucun envoi.', es: 'Sin cuenta, sin suscripción, sin subidas.', pt: 'Sem conta, sem assinatura, sem upload.', it: 'Niente account, abbonamento o upload.')),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                flex: 3,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(zh: '一次买断', en: 'One-time purchase', zht: '一次買斷', ja: '買い切り', ko: '한 번 구매', de: 'Einmalkauf', fr: 'Achat unique', es: 'Pago único', pt: 'Compra única', it: 'Acquisto unico'), style: sys(15, FontWeight.w600, color: c.ink)),
                  Text(tr(zh: '不是订阅', en: 'No subscription', zht: '不是訂閱', ja: 'サブスクではありません', ko: '구독 아님', de: 'Kein Abo', fr: 'Sans abonnement', es: 'Sin suscripción', pt: 'Sem assinatura', it: 'Nessun abbonamento'), style: RcText.small(c)),
                ]),
              ),
              const SizedBox(width: 12),
              Flexible(
                flex: 2,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: ProPriceText(fallback: r'$4.99', style: nunito(34, FontWeight.w700, color: c.ink, tabular: true)),
                ),
              ),
            ]),
            const SizedBox(height: 18),
            RcButton(
              label: tr(zh: '解锁 Pro', en: 'Unlock Pro', zht: '解鎖 Pro', ja: 'Pro を解除', ko: 'Pro 잠금 해제', de: 'Pro freischalten', fr: 'Débloquer Pro', es: 'Desbloquear Pro', pt: 'Desbloquear Pro', it: 'Sblocca Pro'),
              loading: isBuying,
              onPressed: isRestoring
                  ? null
                  : () {
                      ps.buyPro();
                    },
            ),
            const SizedBox(height: 6),
            Center(
              child: Opacity(
                opacity: isRestoring ? 0.55 : 1,
                child: RcLink(
                  label: tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'),
                  color: c.muted,
                  onPressed: (isBuying || isRestoring)
                      ? null
                      : () {
                          ps.restore();
                        },
                ),
              ),
            ),
            Wrap(alignment: WrapAlignment.center, spacing: 12, children: [
              RcLink(label: tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'), color: c.muted,
                  onPressed: () => openTextPage(context, tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'), Branding.privacyPolicy)),
              RcLink(label: tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Términos de uso', pt: 'Termos de uso', it: 'Termini d’uso'), color: c.muted,
                  onPressed: () => openTextPage(context, tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Términos de uso', pt: 'Termos de uso', it: 'Termini d’uso'), termsText())),
            ]),
          ],
        );
          },
        ),
      ),
    );
  }
}

bool get _isApplePlatform =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.macOS;

String termsText() => _isApplePlatform
    ? tr(
        zh: '本 App 的使用受 Apple 标准最终用户许可协议（EULA）约束：\n'
            'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
            'Pro 为一次性购买，不是订阅；在同一 Apple 账号下可随时「恢复购买」。',
        en: 'Use of this app is governed by Apple’s Standard End User License Agreement (EULA):\n'
            'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
            'Pro is a one-time purchase, not a subscription. Use Restore purchases on the same Apple account at any time.',
        zht: '本 App 的使用受 Apple 標準終端使用者授權合約(EULA)約束:\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro 為一次性購買,不是訂閱;在同一個 Apple 帳號下可隨時「恢復購買」。',
        ja: '本アプリの利用には Apple の標準使用許諾契約(EULA)が適用されます:\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro は買い切りで、サブスクリプションではありません。同じ Apple アカウントならいつでも「購入を復元」できます。',
        ko: '이 앱의 사용에는 Apple 표준 최종 사용자 사용권 계약(EULA)이 적용됩니다:\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro는 구독이 아닌 한 번 구매입니다. 같은 Apple 계정에서 언제든 ‘구매 복원’을 사용할 수 있습니다.',
        de: 'Für die Nutzung dieser App gilt Apples Standard-Endbenutzer-Lizenzvertrag (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro ist ein Einmalkauf, kein Abo. Mit „Käufe wiederherstellen“ bekommst du es auf derselben Apple-ID jederzeit zurück.',
        fr: 'L’utilisation de cette app est régie par le contrat de licence standard d’Apple (EULA) :\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro est un achat unique, pas un abonnement. Utilisez « Restaurer les achats » avec le même compte Apple à tout moment.',
        es: 'El uso de esta app se rige por el Contrato de licencia estándar de Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro es un pago único, no una suscripción. Usa «Restaurar compras» con la misma cuenta de Apple cuando quieras.',
        pt: 'O uso deste app é regido pelo Contrato de Licença padrão da Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nO Pro é uma compra única, não uma assinatura. Use “Restaurar compras” com a mesma conta Apple a qualquer momento.',
        it: 'L’uso di questa app è regolato dal Contratto di licenza standard di Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro è un acquisto unico, non un abbonamento. Usa «Ripristina acquisti» con lo stesso account Apple quando vuoi.',
      )
    : tr(
        zh: '本 App 及其应用内购买受 Google Play 服务条款约束：\n'
            'https://play.google.com/intl/en_us/about/play-terms/\n\n'
            'Pro 为一次性买断，不是订阅；换机或重装后，在同一 Google Play 账号下可随时「恢复购买」。',
        en: 'Use of this app and its in-app purchase is governed by the Google Play Terms of Service:\n'
            'https://play.google.com/intl/en_us/about/play-terms/\n\n'
            'Pro is a one-time purchase, not a subscription. Use Restore purchases on the same Google Play account at any time.',
        zht: '本 App 及其應用程式內購買受 Google Play 服務條款約束:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro 為一次性買斷,不是訂閱;換機或重裝後,在同一個 Google Play 帳號下可隨時「恢復購買」。',
        ja: '本アプリおよびアプリ内購入には Google Play 利用規約が適用されます:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro は買い切りで、サブスクリプションではありません。同じ Google Play アカウントならいつでも「購入を復元」できます。',
        ko: '이 앱 및 인앱 구매에는 Google Play 서비스 약관이 적용됩니다:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro는 구독이 아닌 한 번 구매입니다. 같은 Google Play 계정에서 언제든 ‘구매 복원’을 사용할 수 있습니다.',
        de: 'Für die Nutzung dieser App und den In-App-Kauf gelten die Google Play-Nutzungsbedingungen:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro ist ein Einmalkauf, kein Abo. Mit „Käufe wiederherstellen“ bekommst du es mit demselben Google-Play-Konto jederzeit zurück.',
        fr: 'L’utilisation de cette app et son achat intégré sont régis par les Conditions d’utilisation de Google Play :\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro est un achat unique, pas un abonnement. Utilisez « Restaurer les achats » avec le même compte Google Play à tout moment.',
        es: 'El uso de esta app y su compra integrada se rige por las Condiciones del Servicio de Google Play:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro es un pago único, no una suscripción. Usa «Restaurar compras» con la misma cuenta de Google Play cuando quieras.',
        pt: 'O uso deste app e sua compra no app são regidos pelos Termos de Serviço do Google Play:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nO Pro é uma compra única, não uma assinatura. Use “Restaurar compras” com a mesma conta do Google Play a qualquer momento.',
        it: 'L’uso di questa app e l’acquisto in-app sono regolati dai Termini di servizio di Google Play:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro è un acquisto unico, non un abbonamento. Usa «Ripristina acquisti» con lo stesso account Google Play quando vuoi.',
      );

void openTextPage(BuildContext context, String title, String body) {
  Navigator.of(context).push(MaterialPageRoute(builder: (ctx) {
    final c = RcColors.of(ctx);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: RcTopBar(title: title),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: SelectableText(body, style: RcText.body(c).copyWith(height: 1.55)),
        ),
      ),
    );
  }));
}

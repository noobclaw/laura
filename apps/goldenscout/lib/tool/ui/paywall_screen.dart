import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../astro.dart';
import '../location_store.dart';
import 'almanac.dart';
import 'dial.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';

/// Full-screen paywall with the store's own localized price ($3.99 only until
/// the store answers). The Pro flag is flipped by PurchaseService's
/// onUnlocked (main.dart), so a restore arrives the same way.
Future<void> showPaywall(BuildContext context, LocationStore store, {String? reason}) {
  PurchaseService.instance.ensurePrice();
  return Navigator.of(context).push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => ProUnlockCloser(child: PaywallScreen(store: store, reason: reason)),
  ));
}

class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key, required this.store, this.reason});
  final LocationStore store;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final ps = PurchaseService.instance;
    final a = Almanac.of(store);
    Widget benefit(String t, String s) => Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 2), child: Icon(Icons.check, size: 22, color: c.ink)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: sys(16, FontWeight.w600, height: 22, color: c.ink)),
                const SizedBox(height: 4),
                Text(s, style: sys(13, FontWeight.w400, height: 19, color: c.muted)),
              ]),
            ),
          ]),
        );
    final now = DateTime.now();
    // A real dial: the current place, or Golden Gate when none is set yet.
    final day = a?.day ?? computeDayLight(DateTime(now.year, now.month, now.day), 37.8064, -122.4747);
    final sun = a?.sun ?? sunPosition(now.toUtc(), 37.8064, -122.4747);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: const DsTopBar(close: true),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([store, ps.buying, ps.restoring]),
          builder: (context, _) {
            final pro = store.pro;
            final isBuying = ps.buying.value;
            final isRestoring = ps.restoring.value;
            return ListView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              children: [
                Center(child: LightDial(day: day, atMinute: a?.minute ?? now.hour * 60 + now.minute, sunAz: sun.azimuth, sunAlt: sun.altitude, size: 170)),
                const SizedBox(height: 26),
                Text('GoldenScout Pro', style: display(32, FontWeight.w600, color: c.ink)),
                const SizedBox(height: 8),
                Text(reason ?? tr(zh: '到现场之前，先知道光线。', en: 'Know the light before you arrive.', zht: '到現場之前，先知道光線。', ja: '現地に着く前に、光を知る。', ko: '도착하기 전에 빛을 알아두세요.', de: 'Kenne das Licht, bevor du ankommst.', fr: 'Connaissez la lumière avant d’arriver.', es: 'Conoce la luz antes de llegar.', pt: 'Conheça a luz antes de chegar.', it: 'Conosci la luce prima di arrivare.'), style: sys(16, FontWeight.w400, height: 23, color: c.muted)),
                const SizedBox(height: 26),
                benefit(tr(zh: '规划任意日期', en: 'Plan any date', zht: '規劃任何日期', ja: '好きな日を計画', ko: '어느 날짜든 계획', de: 'Jedes Datum planen', fr: 'Planifier n’importe quelle date', es: 'Planifica cualquier fecha', pt: 'Planeje qualquer data', it: 'Pianifica qualsiasi data'), tr(zh: '明天的光线，或几个月后的拍摄。', en: 'See tomorrow’s light or a shoot months away.', zht: '明天的光線，或幾個月後的拍攝。', ja: '明日の光も、数か月先の撮影も。', ko: '내일의 빛도, 몇 달 뒤 촬영도.', de: 'Das Licht von morgen oder ein Shooting in Monaten.', fr: 'La lumière de demain ou une séance dans plusieurs mois.', es: 'La luz de mañana o una sesión dentro de meses.', pt: 'A luz de amanhã ou uma sessão daqui a meses.', it: 'La luce di domani o uno scatto tra mesi.')),
                benefit(tr(zh: '保存每一个机位', en: 'Save every shooting spot', zht: '儲存每一個機位', ja: 'すべてのスポットを保存', ko: '모든 촬영지 저장', de: 'Jeden Spot speichern', fr: 'Enregistrer tous vos spots', es: 'Guarda todos tus lugares', pt: 'Salve todos os locais', it: 'Salva ogni punto'), tr(zh: '不止免费版的一个机位。', en: 'Keep more than the free single saved spot.', zht: '不只免費版的一個機位。', ja: '無料版の 1 か所を超えて保存できます。', ko: '무료 버전의 1곳 이상 저장할 수 있습니다.', de: 'Mehr als der eine kostenlose Spot.', fr: 'Plus que l’unique spot gratuit.', es: 'Más que el único lugar gratuito.', pt: 'Mais do que o único local grátis.', it: 'Più dell’unico punto gratuito.')),
                benefit(tr(zh: '了解月亮', en: 'Know the Moon', zht: '了解月亮', ja: '月を知る', ko: '달 알아보기', de: 'Den Mond kennen', fr: 'Connaître la lune', es: 'Conoce la luna', pt: 'Conheça a lua', it: 'Conosci la luna'), tr(zh: '完整月相、月升月落和方向。', en: 'Unlock full phase, rise and set details.', zht: '完整月相、月升月落和方向。', ja: '月齢、月の出・月の入り、方角まで。', ko: '위상, 월출·월몰, 방향까지 모두.', de: 'Phase, Auf- und Untergang samt Richtung.', fr: 'Phase, lever, coucher et direction.', es: 'Fase, salida, puesta y dirección.', pt: 'Fase, nascer, ocaso e direção.', it: 'Fase, sorgere, tramonto e direzione.')),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    flex: 3,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr(zh: '一次买断', en: 'One-time purchase', zht: '一次買斷', ja: '買い切り', ko: '한 번 구매', de: 'Einmalkauf', fr: 'Achat unique', es: 'Compra única', pt: 'Compra única', it: 'Acquisto unico'), style: sys(16, FontWeight.w400, color: c.ink)),
                      const SizedBox(height: 2),
                      Text(tr(zh: '不是订阅', en: 'No subscription', zht: '不是訂閱', ja: 'サブスクではありません', ko: '구독 아님', de: 'Kein Abo', fr: 'Sans abonnement', es: 'Sin suscripción', pt: 'Sem assinatura', it: 'Nessun abbonamento'), style: sys(13, FontWeight.w400, color: c.muted)),
                    ]),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    flex: 2,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: ProPriceText(fallback: r'$3.99', style: display(38, FontWeight.w600, color: c.ink, tabular: true)),
                    ),
                  ),
                ]),
                const SizedBox(height: 24),
                DsButton(
                  label: pro
                      ? tr(zh: 'Pro 已解锁', en: 'Pro is unlocked', zht: 'Pro 已解鎖', ja: 'Pro は解除済みです', ko: 'Pro 잠금 해제됨', de: 'Pro ist freigeschaltet', fr: 'Pro est débloqué', es: 'Pro está desbloqueado', pt: 'Pro desbloqueado', it: 'Pro è sbloccato')
                      : tr(zh: '解锁 Pro', en: 'Unlock Pro', zht: '解鎖 Pro', ja: 'Pro を解除', ko: 'Pro 잠금 해제', de: 'Pro freischalten', fr: 'Débloquer Pro', es: 'Desbloquear Pro', pt: 'Desbloquear Pro', it: 'Sblocca Pro'),
                  loading: isBuying,
                  onPressed: (pro || isRestoring)
                      ? null
                      : () {
                          ps.buyPro();
                        },
                ),
                const SizedBox(height: 10),
                Center(
                  child: Opacity(
                    opacity: isRestoring ? 0.55 : 1,
                    child: DsLink(
                      label: tr(zh: '恢复购买', en: 'Restore purchases', zht: '回復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'),
                      color: c.muted,
                      onPressed: (isBuying || isRestoring)
                          ? null
                          : () {
                              ps.restore();
                            },
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(alignment: WrapAlignment.center, spacing: 16, children: [
                  DsLink(
                      label: tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'),
                      color: c.muted,
                      onPressed: () => openPrivacyPolicy(context)),
                  DsLink(
                      label: tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용 약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Condiciones de uso', pt: 'Termos de uso', it: 'Termini d’uso'),
                      color: c.muted,
                      onPressed: () => openTextPage(context, tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용 약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Condiciones de uso', pt: 'Termos de uso', it: 'Termini d’uso'), termsText())),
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
        zht: '本 App 的使用受 Apple 標準終端使用者授權合約（EULA）約束：\n'
            'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
            'Pro 為一次性購買，不是訂閱；在同一個 Apple 帳號下可隨時「回復購買」。',
        ja: '本 App の利用には Apple の標準使用許諾契約（EULA）が適用されます:\n'
            'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
            'Pro は買い切りで、サブスクではありません。同じ Apple アカウントならいつでも「購入を復元」できます。',
        ko: '이 앱의 사용에는 Apple 표준 최종 사용자 사용권 계약(EULA)이 적용됩니다:\n'
            'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
            'Pro는 구독이 아닌 한 번 구매입니다. 같은 Apple 계정에서 언제든 ‘구매 복원’을 사용할 수 있습니다.',
        de: 'Für die Nutzung dieser App gilt Apples Standard-Endbenutzer-Lizenzvertrag (EULA):\n'
            'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
            'Pro ist ein Einmalkauf, kein Abo. „Käufe wiederherstellen“ funktioniert jederzeit mit derselben Apple-ID.',
        fr: 'L’utilisation de cette app est régie par le contrat de licence standard d’Apple (EULA) :\n'
            'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
            'Pro est un achat unique, pas un abonnement. « Restaurer les achats » fonctionne à tout moment avec le même compte Apple.',
        es: 'El uso de esta app se rige por el contrato de licencia estándar de Apple (EULA):\n'
            'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
            'Pro es una compra única, no una suscripción. Usa «Restaurar compras» con la misma cuenta de Apple cuando quieras.',
        pt: 'O uso deste app segue o Contrato de Licença padrão da Apple (EULA):\n'
            'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
            'O Pro é uma compra única, não uma assinatura. Use “Restaurar compras” na mesma conta Apple quando quiser.',
        it: 'L’uso di questa app è regolato dal contratto di licenza standard di Apple (EULA):\n'
            'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
            'Pro è un acquisto unico, non un abbonamento. Usa “Ripristina acquisti” con lo stesso account Apple quando vuoi.',
      )
    : tr(
        zh: '本 App 及其应用内购买受 Google Play 服务条款约束：\n'
            'https://play.google.com/intl/en_us/about/play-terms/\n\n'
            'Pro 为一次性买断，不是订阅；换机或重装后，在同一 Google Play 账号下可随时「恢复购买」。',
        en: 'Use of this app and its in-app purchase is governed by the Google Play Terms of Service:\n'
            'https://play.google.com/intl/en_us/about/play-terms/\n\n'
            'Pro is a one-time purchase, not a subscription. Use Restore purchases on the same Google Play account at any time.',
        zht: '本 App 及其應用程式內購買受 Google Play 服務條款約束：\n'
            'https://play.google.com/intl/en_us/about/play-terms/\n\n'
            'Pro 為一次性買斷，不是訂閱；換機或重裝後，在同一個 Google Play 帳號下可隨時「回復購買」。',
        ja: '本アプリおよびアプリ内購入には Google Play 利用規約が適用されます:\n'
            'https://play.google.com/intl/en_us/about/play-terms/\n\n'
            'Pro は買い切りで、サブスクではありません。同じ Google Play アカウントならいつでも「購入を復元」できます。',
        ko: '이 앱 및 인앱 구매에는 Google Play 서비스 약관이 적용됩니다:\n'
            'https://play.google.com/intl/en_us/about/play-terms/\n\n'
            'Pro는 구독이 아닌 한 번 구매입니다. 같은 Google Play 계정에서 언제든 ‘구매 복원’을 사용할 수 있습니다.',
        de: 'Für die Nutzung dieser App und den In-App-Kauf gelten die Google Play-Nutzungsbedingungen:\n'
            'https://play.google.com/intl/en_us/about/play-terms/\n\n'
            'Pro ist ein Einmalkauf, kein Abo. „Käufe wiederherstellen“ funktioniert jederzeit mit demselben Google-Play-Konto.',
        fr: 'L’utilisation de cette app et son achat intégré sont régis par les Conditions d’utilisation de Google Play :\n'
            'https://play.google.com/intl/en_us/about/play-terms/\n\n'
            'Pro est un achat unique, pas un abonnement. « Restaurer les achats » fonctionne à tout moment avec le même compte Google Play.',
        es: 'El uso de esta app y su compra integrada se rige por las Condiciones del Servicio de Google Play:\n'
            'https://play.google.com/intl/en_us/about/play-terms/\n\n'
            'Pro es una compra única, no una suscripción. Usa «Restaurar compras» con la misma cuenta de Google Play cuando quieras.',
        pt: 'O uso deste app e sua compra no app seguem os Termos de Serviço do Google Play:\n'
            'https://play.google.com/intl/en_us/about/play-terms/\n\n'
            'O Pro é uma compra única, não uma assinatura. Use “Restaurar compras” na mesma conta do Google Play quando quiser.',
        it: 'L’uso di questa app e l’acquisto in-app sono regolati dai Termini di servizio di Google Play:\n'
            'https://play.google.com/intl/en_us/about/play-terms/\n\n'
            'Pro è un acquisto unico, non un abbonamento. Usa “Ripristina acquisti” con lo stesso account Google Play quando vuoi.',
      );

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

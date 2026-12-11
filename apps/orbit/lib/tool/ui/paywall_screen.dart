import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../store.dart';
import 'dome.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';

/// Full-screen paywall with the store's own localized price ($3.99 only until
/// the store answers). The Pro flag is flipped by PurchaseService's
/// onUnlocked (main.dart), so a restore arrives the same way.
Future<void> showPaywall(BuildContext context, OrbitStore store, {String? reason}) {
  PurchaseService.instance.ensurePrice();
  return Navigator.of(context).push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => ProUnlockCloser(child: PaywallScreen(store: store, reason: reason)),
  ));
}

class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key, required this.store, this.reason});
  final OrbitStore store;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final ps = PurchaseService.instance;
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
                if (store.nextPass != null) Center(child: SkyDome(pass: store.nextPass!, size: 180)),
                const SizedBox(height: 26),
                Text('Orbit Pro', style: display(32, FontWeight.w600, color: c.ink)),
                const SizedBox(height: 8),
                Text(reason ?? tr(zh: '这次观测，多看几颗。', en: 'More targets for your observing session.', zht: '這次觀測，多看幾顆。', ja: '観測のたびに、もっと多くの対象を。', ko: '관측할 때 더 많은 대상을.', de: 'Mehr Ziele für deine Beobachtung.', fr: 'Plus de cibles pour vos observations.', es: 'Más objetivos para tu observación.', pt: 'Mais alvos para sua observação.', it: 'Più obiettivi per le tue osservazioni.'), style: sys(16, FontWeight.w400, height: 23, color: c.muted)),
                const SizedBox(height: 26),
                benefit(tr(zh: '完整目录', en: 'Choose the full catalogue', zht: '完整目錄', ja: '全カタログから選ぶ', ko: '전체 목록에서 선택', de: 'Den ganzen Katalog wählen', fr: 'Tout le catalogue', es: 'Todo el catálogo', pt: 'Catálogo completo', it: 'Tutto il catalogo'), tr(zh: '不止免费的八个精选目标。', en: 'Go beyond the eight free featured targets.', zht: '不只免費的八個精選目標。', ja: '無料の注目対象 8 つ以外も。', ko: '무료 추천 대상 8개 그 이상.', de: 'Mehr als die acht kostenlosen Ziele.', fr: 'Au-delà des huit cibles gratuites.', es: 'Más allá de los ocho objetivos gratuitos.', pt: 'Além dos oito alvos gratuitos.', it: 'Oltre gli otto obiettivi gratuiti.')),
                benefit(tr(zh: '看得更远', en: 'Look further ahead', zht: '看得更遠', ja: 'もっと先まで', ko: '더 멀리 내다보기', de: 'Weiter vorausschauen', fr: 'Voir plus loin', es: 'Mira más adelante', pt: 'Veja mais à frente', it: 'Guarda più avanti'), tr(zh: '预报最长 10 天，免费版 2 天。', en: 'Forecasts up to 10 days instead of 2.', zht: '預報最長 10 天，免費版 2 天。', ja: '予報は最長 10 日(無料版は 2 日)。', ko: '예보 최대 10일(무료 2일).', de: 'Vorhersagen bis 10 statt 2 Tage.', fr: 'Prévisions jusqu’à 10 jours au lieu de 2.', es: 'Previsiones de hasta 10 días en vez de 2.', pt: 'Previsões de até 10 dias em vez de 2.', it: 'Previsioni fino a 10 giorni invece di 2.')),
                benefit(tr(zh: '带上最新轨道', en: 'Bring current orbital data', zht: '帶上最新軌道', ja: '最新の軌道データを使う', ko: '최신 궤도 데이터 사용', de: 'Aktuelle Bahndaten nutzen', fr: 'Des orbites à jour', es: 'Datos orbitales al día', pt: 'Dados orbitais atuais', it: 'Dati orbitali aggiornati'), tr(zh: '导入的 TLE 全部进入预报，离线保存。', en: 'Every imported TLE set enters the forecast, kept offline.', zht: '匯入的 TLE 全部加入預報，離線儲存。', ja: '取り込んだ TLE はすべて予報に加わり、オフラインで保存されます。', ko: '가져온 TLE가 모두 예보에 들어가고 오프라인으로 저장됩니다.', de: 'Jeder importierte TLE-Satz fließt in die Vorhersage ein, offline gespeichert.', fr: 'Chaque TLE importé entre dans la prévision, conservé hors ligne.', es: 'Cada TLE importado entra en la previsión y se guarda sin conexión.', pt: 'Cada TLE importado entra na previsão e fica salvo offline.', it: 'Ogni TLE importato entra nella previsione, salvato offline.')),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr(zh: '一次买断', en: 'One-time purchase', zht: '一次買斷', ja: '買い切り', ko: '한 번 구매', de: 'Einmalkauf', fr: 'Achat unique', es: 'Pago único', pt: 'Compra única', it: 'Acquisto unico'), style: sys(16, FontWeight.w400, color: c.ink)),
                      const SizedBox(height: 2),
                      Text(tr(zh: '不是订阅', en: 'No subscription', zht: '不是訂閱', ja: 'サブスクリプションではありません', ko: '구독 아님', de: 'Kein Abo', fr: 'Sans abonnement', es: 'Sin suscripción', pt: 'Sem assinatura', it: 'Nessun abbonamento'), style: sys(13, FontWeight.w400, color: c.muted)),
                    ]),
                  ),
                  ProPriceText(fallback: r'$3.99', style: display(38, FontWeight.w600, color: c.ink, tabular: true)),
                ]),
                const SizedBox(height: 24),
                DsButton(
                  label: pro
                      ? tr(zh: 'Pro 已解锁', en: 'Pro is unlocked', zht: 'Pro 已解鎖', ja: 'Pro は解除済み', ko: 'Pro 해제됨', de: 'Pro ist freigeschaltet', fr: 'Pro est débloqué', es: 'Pro está desbloqueado', pt: 'Pro desbloqueado', it: 'Pro è sbloccato')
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
                const SizedBox(height: 6),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  DsLink(
                      label: tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'),
                      color: c.muted,
                      onPressed: () => openPrivacyPolicy(context)),
                  const SizedBox(width: 16),
                  DsLink(
                      label: tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용 약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Condiciones de uso', pt: 'Termos de uso', it: 'Condizioni d’uso'),
                      color: c.muted,
                      onPressed: () => openTextPage(context, tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용 약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Condiciones de uso', pt: 'Termos de uso', it: 'Condizioni d’uso'), termsText())),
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
        zht: '本 App 的使用受 Apple 標準終端使用者授權合約（EULA）約束：\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro 為一次性購買，不是訂閱；在同一個 Apple 帳號下可隨時「恢復購買」。',
        ja: '本アプリの利用には Apple 標準使用許諾契約(EULA)が適用されます:\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro は買い切りでサブスクリプションではありません。同じ Apple アカウントならいつでも「購入を復元」できます。',
        ko: '이 앱의 사용에는 Apple 표준 최종 사용자 라이선스 계약(EULA)이 적용됩니다:\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro는 한 번 구매이며 구독이 아닙니다. 같은 Apple 계정에서 언제든 ‘구매 복원’할 수 있습니다.',
        de: 'Für die Nutzung dieser App gilt Apples Standard-Endbenutzer-Lizenzvertrag (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro ist ein Einmalkauf, kein Abo. Mit „Käufe wiederherstellen“ holst du ihn auf demselben Apple-Account jederzeit zurück.',
        fr: 'L’utilisation de cette app est régie par le contrat de licence standard d’Apple (EULA) :\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro est un achat unique, pas un abonnement. Utilisez « Restaurer les achats » avec le même compte Apple à tout moment.',
        es: 'El uso de esta app se rige por el Acuerdo de licencia de usuario final estándar de Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro es un pago único, no una suscripción. Usa «Restaurar compras» con la misma cuenta de Apple cuando quieras.',
        pt: 'O uso deste app é regido pelo Contrato de Licença de Usuário Final padrão da Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nO Pro é uma compra única, não uma assinatura. Use “Restaurar compras” com a mesma conta Apple a qualquer momento.',
        it: 'L’uso di questa app è regolato dal Contratto di licenza standard di Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro è un acquisto unico, non un abbonamento. Usa «Ripristina acquisti» con lo stesso account Apple quando vuoi.',
      )
    : tr(
        zh: '本 App 及其应用内购买受 Google Play 服务条款约束：\n'
            'https://play.google.com/intl/en_us/about/play-terms/\n\n'
            'Pro 为一次性买断，不是订阅；换机或重装后，在同一 Google Play 账号下可随时「恢复购买」。',
        en: 'Use of this app and its in-app purchase is governed by the Google Play Terms of Service:\n'
            'https://play.google.com/intl/en_us/about/play-terms/\n\n'
            'Pro is a one-time purchase, not a subscription. Use Restore purchases on the same Google Play account at any time.',
        zht: '本 App 及其應用程式內購買受 Google Play 服務條款約束：\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro 為一次性買斷，不是訂閱；換機或重裝後，在同一個 Google Play 帳號下可隨時「恢復購買」。',
        ja: '本アプリおよびアプリ内購入には Google Play 利用規約が適用されます:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro は買い切りでサブスクリプションではありません。同じ Google Play アカウントならいつでも「購入を復元」できます。',
        ko: '이 앱 및 인앱 구매에는 Google Play 서비스 약관이 적용됩니다:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro는 한 번 구매이며 구독이 아닙니다. 같은 Google Play 계정에서 언제든 ‘구매 복원’할 수 있습니다.',
        de: 'Für die Nutzung dieser App und den In-App-Kauf gelten die Google Play-Nutzungsbedingungen:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro ist ein Einmalkauf, kein Abo. Mit „Käufe wiederherstellen“ holst du ihn mit demselben Google-Play-Konto jederzeit zurück.',
        fr: 'L’utilisation de cette app et son achat intégré sont régis par les Conditions d’utilisation de Google Play :\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro est un achat unique, pas un abonnement. Utilisez « Restaurer les achats » avec le même compte Google Play à tout moment.',
        es: 'El uso de esta app y su compra integrada se rige por las Condiciones del Servicio de Google Play:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro es un pago único, no una suscripción. Usa «Restaurar compras» con la misma cuenta de Google Play cuando quieras.',
        pt: 'O uso deste app e sua compra no app são regidos pelos Termos de Serviço do Google Play:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nO Pro é uma compra única, não uma assinatura. Use “Restaurar compras” com a mesma conta do Google Play a qualquer momento.',
        it: 'L’uso di questa app e l’acquisto in-app sono regolati dai Termini di servizio di Google Play:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro è un acquisto unico, non un abbonamento. Usa «Ripristina acquisti» con lo stesso account Google Play quando vuoi.',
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
              if (footer != null) footer,
            ],
          ),
        ),
      ),
    );
  }));
}

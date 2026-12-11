import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/branding.dart';
import '../core/l10n.dart';
import '../core/purchase.dart';
import 'store.dart';
import 'ui/ds_tokens.dart';
import 'ui/ds_widgets.dart';

/// The one-time Pro paywall, full screen. Every free-tier gate (frame cap,
/// median / kappa-sigma, calibration, settings) opens this with a reason;
/// the store's own localized price shows once it answers. The Pro flag is
/// flipped by PurchaseService's onUnlocked (main.dart).
Future<void> showProSheet(BuildContext context, {String? reason}) {
  PurchaseService.instance.ensurePrice();
  return Navigator.of(context).push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => ProUnlockCloser(child: PaywallScreen(reason: reason)),
  ));
}

/// Residual bars per frame: aligned (teal), dropped (grey, crossed). Real
/// data on the report; an illustration on the paywall.
class FrameBars extends StatelessWidget {
  const FrameBars({super.key, required this.values, required this.dropped, this.height = 56});
  final List<double> values;
  final Set<int> dropped;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final max = values.fold<double>(0.0001, (a, b) => b > a ? b : a);
    return Column(children: [
      SizedBox(
        height: height,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Center(
                child: Container(
                  width: 18,
                  height: (values[i] / max * (height - 6)).clamp(3.0, height),
                  color: dropped.contains(i) ? c.muted : c.accent,
                ),
              ),
            ),
        ]),
      ),
      Container(height: 1, color: c.line),
      const SizedBox(height: 4),
      Row(children: [
        for (var i = 0; i < values.length; i++)
          Expanded(child: Center(child: Text((i + 1).toString().padLeft(2, '0'), style: sys(9, FontWeight.w400, color: c.muted, tabular: true)))),
      ]),
    ]);
  }
}

class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key, this.reason});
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
          listenable: Listenable.merge([ps.buying, ps.restoring]),
          builder: (context, _) {
            final isBuying = ps.buying.value;
            final isRestoring = ps.restoring.value;
            return ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 30),
                  child: Column(children: [
                    const FrameBars(values: [0.2, 0.6, 0.7, 0.62, 0.8, 0.55], dropped: {3}),
                    const SizedBox(height: 6),
                    Row(children: [
                      Expanded(child: Text(tr(zh: '示例 · 对齐 5 张 · 丢弃 1 张', en: 'Example · 5 aligned · 1 dropped', zht: '示例 · 對齊 5 張 · 丟棄 1 張', ja: '例 · 5 枚合わせ · 1 枚除外', ko: '예시 · 5장 정렬 · 1장 제외', de: 'Beispiel · 5 ausgerichtet · 1 verworfen', fr: 'Exemple · 5 alignées · 1 écartée', es: 'Ejemplo · 5 alineadas · 1 descartada', pt: 'Exemplo · 5 alinhadas · 1 descartada', it: 'Esempio · 5 allineate · 1 scartata'), style: sys(10, FontWeight.w400, color: c.muted))),
                      Text(tr(zh: 'RMS 残差 · 像素', en: 'RMS residual · px', zht: 'RMS 殘差 · 像素', ja: 'RMS 残差 · px', ko: 'RMS 잔차 · px', de: 'RMS-Restfehler · px', fr: 'Résidu RMS · px', es: 'Residuo RMS · px', pt: 'Resíduo RMS · px', it: 'Residuo RMS · px'), style: sys(10, FontWeight.w400, color: c.muted)),
                    ]),
                  ]),
                ),
                const SizedBox(height: 34),
                Text('AstroPile Pro', style: display(44, FontWeight.w600, color: c.ink)),
                const SizedBox(height: 6),
                Text(reason ?? tr(zh: '从你已经拍下的照片里，取出更多信号。', en: 'More signal from the photos you already took.', zht: '從你已經拍下的照片裡，取出更多訊號。', ja: '撮った写真から、もっと多くの光を引き出す。', ko: '이미 찍은 사진에서 더 많은 신호를.', de: 'Mehr Signal aus deinen vorhandenen Fotos.', fr: 'Plus de signal à partir de vos photos.', es: 'Más señal de las fotos que ya hiciste.', pt: 'Mais sinal das fotos que você já tirou.', it: 'Più segnale dalle foto che hai già scattato.'),
                    style: sys(16, FontWeight.w400, height: 23, color: c.muted)),
                const SizedBox(height: 26),
                benefit(tr(zh: '最多叠加 $kProFrameLimit 张', en: 'Stack up to $kProFrameLimit frames', zht: '最多疊加 $kProFrameLimit 張', ja: '最大 $kProFrameLimit 枚を重ねる', ko: '최대 $kProFrameLimit장 합성', de: 'Bis zu $kProFrameLimit Bilder stapeln', fr: 'Jusqu’à $kProFrameLimit images', es: 'Apila hasta $kProFrameLimit fotogramas', pt: 'Empilhe até $kProFrameLimit quadros', it: 'Fino a $kProFrameLimit fotogrammi'),
                    tr(zh: '免费版一次叠 $kFreeFrameLimit 张。', en: 'The free tier stacks $kFreeFrameLimit at a time.', zht: '免費版一次疊 $kFreeFrameLimit 張。', ja: '無料版は一度に $kFreeFrameLimit 枚まで。', ko: '무료 버전은 한 번에 $kFreeFrameLimit장.', de: 'Kostenlos sind es $kFreeFrameLimit auf einmal.', fr: 'La version gratuite en empile $kFreeFrameLimit à la fois.', es: 'La versión gratuita apila $kFreeFrameLimit a la vez.', pt: 'A versão grátis empilha $kFreeFrameLimit por vez.', it: 'La versione gratuita ne impila $kFreeFrameLimit alla volta.')),
                benefit(tr(zh: '剔除一闪而过的像素', en: 'Reject transient pixels', zht: '剔除一閃而過的像素', ja: '一瞬だけ写ったものを除去', ko: '잠깐 지나간 픽셀 제거', de: 'Flüchtige Pixel verwerfen', fr: 'Rejeter les pixels passagers', es: 'Descarta píxeles pasajeros', pt: 'Descarte pixels passageiros', it: 'Scarta i pixel di passaggio'), tr(zh: '中值和 κ-σ 叠加，飞机、卫星的轨迹会被去掉。', en: 'Median and kappa-sigma stacking.', zht: '中值與 κ-σ 疊加，飛機、衛星的軌跡會被去掉。', ja: '中央値と κ-σ 合成。飛行機や人工衛星の軌跡が消えます。', ko: '중앙값과 κ-σ 합성으로 비행기·위성 궤적을 지웁니다.', de: 'Median- und Kappa-Sigma-Stapeln entfernen Flugzeuge und Satelliten.', fr: 'Empilement médiane et kappa-sigma : avions et satellites disparaissent.', es: 'Apilado por mediana y kappa-sigma: desaparecen aviones y satélites.', pt: 'Empilhamento por mediana e kappa-sigma: aviões e satélites somem.', it: 'Impilamento mediana e kappa-sigma: aerei e satelliti spariscono.')),
                benefit(tr(zh: '校准传感器', en: 'Calibrate the sensor', zht: '校正感光元件', ja: 'センサーを補正', ko: '센서 보정', de: 'Sensor kalibrieren', fr: 'Calibrer le capteur', es: 'Calibra el sensor', pt: 'Calibre o sensor', it: 'Calibra il sensore'), tr(zh: '可选暗场和平场。星轨模式一直免费。', en: 'Optional dark and flat frames. Star trails remain free.', zht: '可選暗場與平場。星軌模式一直免費。', ja: 'ダーク・フラットフレームを任意で。星の軌跡モードはずっと無料。', ko: '다크·플랫 프레임 선택 가능. 별 궤적 모드는 계속 무료.', de: 'Optionale Dark- und Flat-Bilder. Strichspuren bleiben kostenlos.', fr: 'Darks et flats facultatifs. Les filés d’étoiles restent gratuits.', es: 'Darks y flats opcionales. Las trazas de estrellas siguen gratis.', pt: 'Darks e flats opcionais. Rastros de estrelas continuam grátis.', it: 'Dark e flat facoltativi. Le scie stellari restano gratis.')),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    flex: 3,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr(zh: '一次买断', en: 'One-time purchase', zht: '一次買斷', ja: '買い切り', ko: '한 번 구매', de: 'Einmalkauf', fr: 'Achat unique', es: 'Pago único', pt: 'Compra única', it: 'Acquisto unico'), style: sys(16, FontWeight.w400, color: c.ink)),
                      const SizedBox(height: 2),
                      Text(tr(zh: '不是订阅', en: 'No subscription', zht: '不是訂閱', ja: 'サブスクリプションではありません', ko: '구독 아님', de: 'Kein Abo', fr: 'Sans abonnement', es: 'Sin suscripción', pt: 'Sem assinatura', it: 'Nessun abbonamento'), style: sys(13, FontWeight.w400, color: c.muted)),
                    ]),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    flex: 2,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: ProPriceText(fallback: kProFallbackPrice, style: display(44, FontWeight.w600, color: c.ink, tabular: true)),
                    ),
                  ),
                ]),
                const SizedBox(height: 22),
                DsButton(
                  label: tr(zh: '解锁 Pro', en: 'Unlock Pro', zht: '解鎖 Pro', ja: 'Pro を解除', ko: 'Pro 잠금 해제', de: 'Pro freischalten', fr: 'Débloquer Pro', es: 'Desbloquear Pro', pt: 'Desbloquear Pro', it: 'Sblocca Pro'),
                  loading: isBuying,
                  onPressed: isRestoring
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
                Wrap(alignment: WrapAlignment.center, spacing: 16, children: [
                  DsLink(label: tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'), color: c.muted, onPressed: () => openPrivacyPage(context)),
                  DsLink(label: tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용 약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Condiciones de uso', pt: 'Termos de uso', it: 'Condizioni d’uso'), color: c.muted, onPressed: () => openTextPage(context, tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용 약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Condiciones de uso', pt: 'Termos de uso', it: 'Condizioni d’uso'), termsText())),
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
        ko: '이 앱 및 인앱 구매에는 Google Play 서비스 약관이 적용됩니다:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro는 한 번 구매이며 구독이 아닙니다. 같은 Google Play 계정에서 언제든 ‘구매 복원’을 사용할 수 있습니다.',
        de: 'Für die Nutzung dieser App und den In-App-Kauf gelten die Google Play-Nutzungsbedingungen:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro ist ein Einmalkauf, kein Abo. Mit „Käufe wiederherstellen“ holst du ihn mit demselben Google-Play-Konto jederzeit zurück.',
        fr: 'L’utilisation de cette app et son achat intégré sont régis par les Conditions d’utilisation de Google Play :\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro est un achat unique, pas un abonnement. Utilisez « Restaurer les achats » avec le même compte Google Play à tout moment.',
        es: 'El uso de esta app y su compra integrada se rige por las Condiciones del Servicio de Google Play:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro es un pago único, no una suscripción. Usa «Restaurar compras» con la misma cuenta de Google Play cuando quieras.',
        pt: 'O uso deste app e sua compra no app são regidos pelos Termos de Serviço do Google Play:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nO Pro é uma compra única, não uma assinatura. Use “Restaurar compras” com a mesma conta do Google Play a qualquer momento.',
        it: 'L’uso di questa app e l’acquisto in-app sono regolati dai Termini di servizio di Google Play:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro è un acquisto unico, non un abbonamento. Usa «Ripristina acquisti» con lo stesso account Google Play quando vuoi.',
      );

void openPrivacyPage(BuildContext context) {
  final locale = switch (AppLanguage.effectiveCode) {
    'zh' => 'zh-Hans',
    'zht' => 'zh-Hant',
    'pt' => 'pt-BR',
    final code => code,
  };
  final url = Uri.https('256btc.com', '/privacy/astropile/', {'lang': locale});
  openTextPage(
    context,
    tr(
      zh: '隐私政策',
      en: 'Privacy policy',
      zht: '隱私權政策',
      ja: 'プライバシーポリシー',
      ko: '개인정보 처리방침',
      de: 'Datenschutz',
      fr: 'Confidentialité',
      es: 'Privacidad',
      pt: 'Privacidade',
      it: 'Privacy',
    ),
    Branding.privacyPolicy,
    policyUrl: url,
  );
}

Future<void> _openPolicyOnline(BuildContext context, Uri url) async {
  try {
    if (await launchUrl(url, mode: LaunchMode.inAppBrowserView)) return;
  } on PlatformException {
    // Keep the offline policy available if a browser view cannot open.
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      content: SelectableText(url.toString()),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(MaterialLocalizations.of(dialogContext).closeButtonLabel),
        ),
      ],
    ),
  );
}

void openTextPage(BuildContext context, String title, String body, {Uri? policyUrl}) {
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
              if (policyUrl != null)
                TextButton(
                  key: const ValueKey('privacy-online'),
                  onPressed: () => _openPolicyOnline(ctx, policyUrl),
                  child: Text(tr(
                    zh: '查看官网隐私政策',
                    en: 'Read the policy online',
                    zht: '查看官網隱私政策',
                    ja: 'ウェブでポリシーを読む',
                    ko: '웹에서 개인정보 처리방침 읽기',
                    de: 'Datenschutz online lesen',
                    fr: 'Lire la politique en ligne',
                    es: 'Leer la política en línea',
                    pt: 'Ler a política on-line',
                    it: 'Leggi l’informativa online',
                  )),
                ),
            ],
          ),
        ),
      ),
    );
  }));
}

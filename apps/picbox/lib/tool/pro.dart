import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/branding.dart';
import '../core/l10n.dart';
import '../core/purchase.dart';
import 'store.dart';
import 'ui/ds_tokens.dart';
import 'ui/ds_widgets.dart';
import 'ui/widgets.dart';

/// Written USD base price (PLAN.md); the store's own localised price
/// replaces it as soon as StoreKit / Play answers.
const String kProFallbackPrice = '\$4.99';

/// Every free-tier gate (batch cap, WebP, watermark presets, the settings
/// Pro card) opens this full-screen page before anything is charged. The Pro
/// flag itself is flipped by PurchaseService.onUnlocked (main.dart).
Future<void> showProSheet(BuildContext context, {String? reason}) {
  PurchaseService.instance.ensurePrice();
  return Navigator.of(context).push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => ProUnlockCloser(child: PaywallScreen(reason: reason)),
  ));
}

class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key, this.reason});
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final ps = PurchaseService.instance;
    final store = PicboxStore.current;
    Widget benefit(String t, String s) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 1), child: Icon(Icons.check, size: 20, color: c.ink)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: sys(16, FontWeight.w500, height: 22, color: c.ink)),
                const SizedBox(height: 6),
                Text(s, style: sys(13, FontWeight.w400, height: 19, color: c.muted)),
              ]),
            ),
          ]),
        );
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(
        trailing: IconButton(
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          onPressed: () => Navigator.of(context).maybePop(),
          icon: Icon(Icons.close, color: c.ink),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([?store, ps.buying, ps.restoring]),
          builder: (context, _) {
            final pro = store?.pro ?? false;
            final isBuying = ps.buying.value;
            final isRestoring = ps.restoring.value;
            return ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            if (store != null && store.lastBatch.isNotEmpty) ...[
              const SizedBox(height: 28),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 48),
                child: ByteBars(pairs: store.lastBatch.take(3).toList(), compact: true),
              ),
              const SizedBox(height: 40),
            ] else
              const SizedBox(height: 24),
            Text(tr(zh: 'PicWorks Pro', en: 'PicWorks Pro', zht: 'PicWorks Pro', ja: 'PicWorks Pro', ko: 'PicWorks Pro', de: 'PicWorks Pro', fr: 'PicWorks Pro', es: 'PicWorks Pro', pt: 'PicWorks Pro', it: 'PicWorks Pro'), style: display(32, FontWeight.w700, color: c.ink)),
            const SizedBox(height: 10),
            Text(reason ?? tr(zh: '整批做完,不受张数限制。', en: 'Finish the batch, without the limit.', zht: '整批做完,不受張數限制。', ja: '枚数制限なしで、まとめて最後まで。', ko: '장수 제한 없이 한 번에 끝까지.', de: 'Den ganzen Stapel fertig machen – ohne Limit.', fr: 'Tout le lot, sans limite.', es: 'Termina el lote completo, sin límite.', pt: 'Termine o lote inteiro, sem limite.', it: 'Finisci tutto il lotto, senza limiti.'),
                style: sys(16, FontWeight.w400, height: 23, color: c.muted)),
            const SizedBox(height: 28),
            benefit(tr(zh: '整批处理', en: 'Process the whole batch', zht: '整批處理', ja: 'まとめて全部処理', ko: '전체 일괄 처리', de: 'Ganzen Stapel bearbeiten', fr: 'Traiter tout le lot', es: 'Procesa el lote completo', pt: 'Processe o lote inteiro', it: 'Elabora tutto il lotto'),
                tr(zh: '不再受免费版每次 $kFreeBatchLimit 张的限制。', en: 'Go beyond the free $kFreeBatchLimit-image batch.', zht: '不再受免費版每次 $kFreeBatchLimit 張的限制。', ja: '無料版の1回$kFreeBatchLimit枚の上限がなくなります。', ko: '무료판의 1회 $kFreeBatchLimit장 제한이 없어집니다.', de: 'Mehr als die $kFreeBatchLimit Bilder pro Durchgang der Gratisversion.', fr: 'Au-delà des $kFreeBatchLimit images par lot de la version gratuite.', es: 'Más allá de las $kFreeBatchLimit imágenes por lote de la versión gratis.', pt: 'Além das $kFreeBatchLimit imagens por lote da versão grátis.', it: 'Oltre le $kFreeBatchLimit immagini per lotto della versione gratuita.')),
            benefit(tr(zh: '用上每一种输出', en: 'Use every output option', zht: '用上每一種輸出', ja: 'すべての出力形式', ko: '모든 출력 옵션', de: 'Alle Ausgabeoptionen', fr: 'Toutes les options de sortie', es: 'Todas las opciones de salida', pt: 'Todas as opções de saída', it: 'Tutte le opzioni di output'),
                tr(zh: '转成 WebP,并记住每个工具的设置。', en: 'Convert to WebP, and each tool remembers your settings.', zht: '轉成 WebP,並記住每個工具的設定。', ja: 'WebP に変換でき、各ツールが設定を記憶します。', ko: 'WebP로 변환하고, 도구마다 설정을 기억합니다.', de: 'In WebP konvertieren; jedes Werkzeug merkt sich deine Einstellungen.', fr: 'Conversion en WebP, et chaque outil retient vos réglages.', es: 'Convierte a WebP y cada herramienta recuerda tus ajustes.', pt: 'Converta para WebP e cada ferramenta lembra seus ajustes.', it: 'Converti in WebP e ogni strumento ricorda le tue impostazioni.')),
            benefit(tr(zh: '保存水印样式', en: 'Keep your watermark styles', zht: '保留你的浮水印樣式', ja: '透かしスタイルを保存', ko: '워터마크 스타일 저장', de: 'Wasserzeichen-Stile behalten', fr: 'Gardez vos styles de filigrane', es: 'Guarda tus estilos de marca de agua', pt: 'Guarde seus estilos de marca d’água', it: 'Conserva i tuoi stili di filigrana'),
                tr(zh: '保存并复用你的水印预设。', en: 'Save and reuse your presets.', zht: '儲存並重複使用你的預設。', ja: 'プリセットを保存して何度でも使えます。', ko: '프리셋을 저장해 다시 쓸 수 있습니다.', de: 'Vorlagen speichern und wiederverwenden.', fr: 'Enregistrez et réutilisez vos préréglages.', es: 'Guarda y reutiliza tus preajustes.', pt: 'Salve e reutilize suas predefinições.', it: 'Salva e riusa i tuoi preset.')),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                flex: 3,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(zh: '一次买断', en: 'One-time purchase', zht: '一次買斷', ja: '買い切り', ko: '한 번 구매', de: 'Einmalkauf', fr: 'Achat unique', es: 'Pago único', pt: 'Compra única', it: 'Acquisto unico'), style: sys(16, FontWeight.w400, color: c.ink)),
                  const SizedBox(height: 4),
                  Text(tr(zh: '不是订阅', en: 'No subscription', zht: '不是訂閱', ja: 'サブスクではありません', ko: '구독 아님', de: 'Kein Abo', fr: 'Sans abonnement', es: 'Sin suscripción', pt: 'Sem assinatura', it: 'Nessun abbonamento'), style: sys(13, FontWeight.w400, color: c.muted)),
                ]),
              ),
              const SizedBox(width: 12),
              Flexible(
                flex: 2,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: ProPriceText(fallback: kProFallbackPrice, style: display(38, FontWeight.w700, color: c.ink, tabular: true)),
                ),
              ),
            ]),
            const SizedBox(height: 24),
            DsButton(
              label: pro ? tr(zh: 'Pro 已解锁', en: 'Pro is unlocked', zht: 'Pro 已解鎖', ja: 'Pro は解除済み', ko: 'Pro 잠금 해제됨', de: 'Pro ist freigeschaltet', fr: 'Pro est débloqué', es: 'Pro está desbloqueado', pt: 'Pro desbloqueado', it: 'Pro è sbloccato') : tr(zh: '解锁 Pro', en: 'Unlock Pro', zht: '解鎖 Pro', ja: 'Pro を解除', ko: 'Pro 잠금 해제', de: 'Pro freischalten', fr: 'Débloquer Pro', es: 'Desbloquear Pro', pt: 'Desbloquear Pro', it: 'Sblocca Pro'),
              loading: isBuying,
              onPressed: (pro || isRestoring)
                  ? null
                  : () {
                      ps.buyPro();
                    },
            ),
            const SizedBox(height: 12),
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
            const SizedBox(height: 8),
            Wrap(alignment: WrapAlignment.center, spacing: 16, children: [
              DsLink(label: tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'), color: c.muted, onPressed: () => openPrivacyPolicy(context)),
              DsLink(label: tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Términos de uso', pt: 'Termos de uso', it: 'Termini d’uso'), color: c.muted, onPressed: () => openTextPage(context, tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Términos de uso', pt: 'Termos de uso', it: 'Termini d’uso'), termsText())),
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
        zh: '本 App 的使用受 Apple 标准最终用户许可协议（EULA）约束：\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro 为一次性购买，不是订阅；在同一 Apple 账号下可随时「恢复购买」。',
        en: 'Use of this app is governed by Apple’s Standard End User License Agreement (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro is a one-time purchase, not a subscription. Use Restore purchases on the same Apple account at any time.',
        zht: '本 App 的使用受 Apple 標準終端使用者授權合約(EULA)約束:\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro 為一次性購買,不是訂閱;在同一個 Apple 帳號下可隨時「恢復購買」。',
        ja: '本アプリの利用には Apple の標準使用許諾契約(EULA)が適用されます:\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro は買い切りで、サブスクリプションではありません。同じ Apple アカウントならいつでも「購入を復元」できます。',
        ko: '이 앱의 사용에는 Apple 표준 최종 사용자 사용권 계약(EULA)이 적용됩니다:\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro는 구독이 아닌 한 번 구매입니다. 같은 Apple 계정에서 언제든 \'구매 복원\'을 사용할 수 있습니다.',
        de: 'Für die Nutzung dieser App gilt Apples Standard-Endbenutzer-Lizenzvertrag (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro ist ein Einmalkauf, kein Abo. Mit „Käufe wiederherstellen“ bekommst du es auf derselben Apple-ID jederzeit zurück.',
        fr: 'L’utilisation de cette app est régie par le contrat de licence standard d’Apple (EULA) :\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro est un achat unique, pas un abonnement. Utilisez « Restaurer les achats » avec le même compte Apple à tout moment.',
        es: 'El uso de esta app se rige por el Contrato de licencia estándar de Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro es un pago único, no una suscripción. Usa «Restaurar compras» con la misma cuenta de Apple cuando quieras.',
        pt: 'O uso deste app é regido pelo Contrato de Licença padrão da Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nO Pro é uma compra única, não uma assinatura. Use “Restaurar compras” com a mesma conta Apple a qualquer momento.',
        it: 'L’uso di questa app è regolato dal Contratto di licenza standard di Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro è un acquisto unico, non un abbonamento. Usa «Ripristina acquisti» con lo stesso account Apple quando vuoi.',
      )
    : tr(
        zh: '本 App 及其应用内购买受 Google Play 服务条款约束：\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro 为一次性买断，不是订阅；换机或重装后，在同一 Google Play 账号下可随时「恢复购买」。',
        en: 'Use of this app and its in-app purchase is governed by the Google Play Terms of Service:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro is a one-time purchase, not a subscription. Use Restore purchases on the same Google Play account at any time.',
        zht: '本 App 及其應用程式內購買受 Google Play 服務條款約束：\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro 為一次性買斷,不是訂閱;換機或重裝後,在同一個 Google Play 帳號下可隨時「恢復購買」。',
        ja: '本アプリおよびアプリ内購入には Google Play 利用規約が適用されます:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro は買い切りで、サブスクリプションではありません。同じ Google Play アカウントならいつでも「購入を復元」できます。',
        ko: '이 앱 및 인앱 구매에는 Google Play 서비스 약관이 적용됩니다:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro는 구독이 아닌 한 번 구매입니다. 같은 Google Play 계정에서 언제든 \'구매 복원\'을 사용할 수 있습니다.',
        de: 'Für die Nutzung dieser App und den In-App-Kauf gelten die Google Play-Nutzungsbedingungen:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro ist ein Einmalkauf, kein Abo. Mit „Käufe wiederherstellen“ bekommst du es mit demselben Google-Play-Konto jederzeit zurück.',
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
              ?footer,
            ],
          ),
        ),
      ),
    );
  }));
}

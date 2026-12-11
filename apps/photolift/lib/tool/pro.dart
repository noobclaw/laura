import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';

import '../core/branding.dart';
import '../core/l10n.dart';
import '../core/purchase.dart';
import 'compare_slider.dart';
import 'store.dart';
import 'ui/ds_tokens.dart';
import 'ui/ds_widgets.dart';

/// Opens the full-screen paywall. The price is the store's own localized
/// price ($6.99 only until it answers); PurchaseService.onUnlocked (main)
/// flips Pro, so a restore arrives the same way.
Future<void> showProSheet(BuildContext context, {String? reason, PhotoLiftStore? store}) {
  PurchaseService.instance.ensurePrice();
  return Navigator.of(context).push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => ProUnlockCloser(child: PaywallScreen(reason: reason, store: store)),
  ));
}

class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key, this.reason, this.store});
  final String? reason;
  final PhotoLiftStore? store;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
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
    final s = store;
    final ps = PurchaseService.instance;
    return Scaffold(
      backgroundColor: c.bg,
      // A full-screen sheet: one way out, the close button (not a back
      // chevron as well).
      appBar: const DsTopBar(close: true),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([?s, ps.buying, ps.restoring]),
          builder: (context, _) {
            final last = s == null || s.history.isEmpty ? null : s.history.first;
            final pro = s?.pro ?? false;
            final isBuying = ps.buying.value;
            final isRestoring = ps.restoring.value;
            return ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            if (last != null && File(s!.outputPath(last)).existsSync()) ...[
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: CompareSlider(
                  before: File(s.sourcePath(last)),
                  after: File(s.outputPath(last)),
                  aspectRatio: 2.0,
                  afterLabel: tr(zh: '${last.scale}x 修复', en: '${last.scale}x restored', zht: '${last.scale}x 修復', ja: '${last.scale}x 復元', es: '${last.scale}x restaurada', pt: '${last.scale}x restaurada', de: '${last.scale}x restauriert', fr: '${last.scale}x restaurée', ko: '${last.scale}x 복원', it: '${last.scale}x restaurata'),
                ),
              ),
              const SizedBox(height: 36),
            ] else ...[
              // No result of their own yet: a drawn before/after so the page
              // still shows what the app does (labelled, not a fake photo).
              const SizedBox(height: 12),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 32),
                child: _BeforeAfterIllustration(),
              ),
              const SizedBox(height: 36),
            ],
            Text('PixelLift Pro', style: display(30, FontWeight.w600, color: c.ink)),
            const SizedBox(height: 10),
            Text(
              reason ?? tr(zh: '值得细看的细节，都留下来。', en: 'Keep the details worth a closer look.', zht: '值得細看的細節，都留下來。', ja: 'じっくり見たい細部を残しましょう。', es: 'Conserva los detalles que merecen una mirada.', pt: 'Guarde os detalhes que merecem um olhar atento.', de: 'Behalte die Details, die einen zweiten Blick wert sind.', fr: 'Gardez les détails qui méritent un second regard.', ko: '자세히 볼 만한 디테일을 남기세요.', it: 'Conserva i dettagli che meritano uno sguardo in più.'),
              style: sys(16, FontWeight.w400, height: 23, color: c.muted),
            ),
            const SizedBox(height: 28),
            benefit(
              tr(zh: '以 4 倍尺寸修复', en: 'Restore at 4× size', zht: '以 4 倍尺寸修復', ja: '4倍サイズで復元', es: 'Restaura a 4× de tamaño', pt: 'Restaure em 4× o tamanho', de: 'In 4-facher Größe restaurieren', fr: 'Restaurer en taille 4×', ko: '4배 크기로 복원', it: 'Restaura a dimensione 4×'),
              tr(zh: '更多像素，适合更大的冲印和裁切。', en: 'More pixels for larger prints and crops.', zht: '更多像素，適合更大的沖印和裁切。', ja: '大きなプリントやトリミングに使える画素数。', es: 'Más píxeles para impresiones y recortes grandes.', pt: 'Mais pixels para impressões e cortes maiores.', de: 'Mehr Pixel für größere Abzüge und Ausschnitte.', fr: 'Plus de pixels pour de grands tirages et recadrages.', ko: '더 큰 인화와 크롭을 위한 더 많은 픽셀.', it: 'Più pixel per stampe e ritagli più grandi.'),
            ),
            benefit(
              tr(zh: '不再受每日限制', en: 'Leave the daily limit behind', zht: '不再受每日限制', ja: '1日の上限なし', es: 'Sin límite diario', pt: 'Sem limite diário', de: 'Kein Tageslimit mehr', fr: 'Plus de limite quotidienne', ko: '하루 제한 없이', it: 'Niente più limite giornaliero'),
              tr(zh: '每天修复超过 ${PhotoLiftStore.freeDailyLimit} 张。', en: 'Restore more than ${PhotoLiftStore.freeDailyLimit} photos a day.', zht: '每天修復超過 ${PhotoLiftStore.freeDailyLimit} 張。', ja: '1日 ${PhotoLiftStore.freeDailyLimit} 枚を超えて復元できます。', es: 'Restaura más de ${PhotoLiftStore.freeDailyLimit} fotos al día.', pt: 'Restaure mais de ${PhotoLiftStore.freeDailyLimit} fotos por dia.', de: 'Mehr als ${PhotoLiftStore.freeDailyLimit} Fotos pro Tag restaurieren.', fr: 'Restaurez plus de ${PhotoLiftStore.freeDailyLimit} photos par jour.', ko: '하루 ${PhotoLiftStore.freeDailyLimit}장보다 많이 복원하세요.', it: 'Restaura più di ${PhotoLiftStore.freeDailyLimit} foto al giorno.'),
            ),
            benefit(
              tr(zh: '画面保持干净', en: 'Keep the image clean', zht: '畫面保持乾淨', ja: '画像をきれいなままに', es: 'Imagen sin marca', pt: 'Imagem sem marca', de: 'Bild ohne Zeichen', fr: 'Image sans marque', ko: '깨끗한 이미지', it: 'Immagine pulita'),
              tr(zh: '去掉 PixelLift 角标。', en: 'Remove the PixelLift corner tag.', zht: '去掉 PixelLift 角標。', ja: '隅の PixelLift ロゴを外します。', es: 'Quita la marca PixelLift de la esquina.', pt: 'Remove a marca PixelLift do canto.', de: 'Entfernt das PixelLift-Zeichen in der Ecke.', fr: 'Retire la marque PixelLift du coin.', ko: '모서리의 PixelLift 표시를 없앱니다.', it: 'Rimuove il marchio PixelLift nell’angolo.'),
            ),
            // iOS only: the 8x pass, batch and PNG / HEIC live in the iOS bridge.
            if (Platform.isIOS)
              benefit(
                tr(zh: '8 倍、批量、无损导出', en: '8×, batches and lossless export', zht: '8 倍、批次、無損匯出', ja: '8倍・一括処理・ロスレス書き出し', es: '8×, lotes y exportación sin pérdida', pt: '8×, lotes e exportação sem perdas', de: '8×, Stapel und verlustfreier Export', fr: '8×, lots et export sans perte', ko: '8배, 일괄 처리, 무손실 내보내기', it: '8×, lotti ed esportazione senza perdita'),
                tr(zh: '很小的老照片也能放大 8 倍;一次修复最多 50 张;输出 PNG 或 HEIC。', en: 'Take tiny old photos up to 8×, restore up to 50 at once, save as PNG or HEIC.', zht: '很小的老照片也能放大 8 倍；一次修復最多 50 張；輸出 PNG 或 HEIC。', ja: '小さな昔の写真も 8 倍に。最大 50 枚を一括で復元し、PNG や HEIC で保存できます。', es: 'Lleva fotos antiguas diminutas hasta 8×, restaura hasta 50 a la vez y guarda en PNG o HEIC.', pt: 'Leve fotos antigas minúsculas até 8×, restaure até 50 de uma vez e salve em PNG ou HEIC.', de: 'Winzige alte Fotos bis 8×, bis zu 50 auf einmal, als PNG oder HEIC sichern.', fr: 'Agrandissez les toutes petites photos jusqu’à 8×, restaurez-en 50 d’un coup, enregistrez en PNG ou HEIC.', ko: '아주 작은 옛날 사진도 8배로, 한 번에 최대 50장 복원, PNG나 HEIC로 저장.', it: 'Porta le foto antiche più piccole fino a 8×, restaurane fino a 50 alla volta, salva in PNG o HEIC.'),
              ),
            if (Platform.isIOS)
              benefit(
                tr(zh: '在「照片」里直接修复', en: 'Restore right inside Photos', zht: '在「照片」裡直接修復', ja: '「写真」アプリ内で直接復元', es: 'Restaura dentro de Fotos', pt: 'Restaure dentro do Fotos', de: 'Direkt in Fotos restaurieren', fr: 'Restaurer directement dans Photos', ko: '사진 앱에서 바로 복원', it: 'Restaura direttamente in Foto'),
                tr(zh: '在「照片」的编辑菜单或分享菜单里用 PixelLift,不必先打开 App。', en: 'Use PixelLift from the Photos edit menu or the share sheet, without opening the app first.', zht: '在「照片」的編輯選單或分享選單裡用 PixelLift，不必先打開 App。', ja: '「写真」の編集メニューや共有メニューから、アプリを開かずに使えます。', es: 'Usa PixelLift desde el menú de edición de Fotos o el menú Compartir, sin abrir la app.', pt: 'Use o PixelLift pelo menu de edição do Fotos ou pelo menu Compartilhar, sem abrir o app.', de: 'PixelLift im Bearbeiten-Menü von Fotos oder im Teilen-Menü nutzen, ohne die App zu öffnen.', fr: 'Utilisez PixelLift depuis le menu Modifier de Photos ou le menu Partager, sans ouvrir l’app.', ko: '앱을 먼저 열지 않고 사진 앱의 편집 메뉴나 공유 시트에서 PixelLift를 사용하세요.', it: 'Usa PixelLift dal menu Modifica di Foto o dal foglio di condivisione, senza aprire prima l’app.'),
              ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                flex: 3,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(zh: '一次买断', en: 'One-time purchase', zht: '一次買斷', ja: '買い切り', es: 'Pago único', pt: 'Compra única', de: 'Einmalkauf', fr: 'Achat unique', ko: '한 번 구매', it: 'Acquisto unico'), style: sys(16, FontWeight.w400, color: c.ink)),
                  const SizedBox(height: 4),
                  Text(tr(zh: '不是订阅', en: 'No subscription', zht: '不是訂閱', ja: 'サブスクではありません', es: 'Sin suscripción', pt: 'Sem assinatura', de: 'Kein Abo', fr: 'Sans abonnement', ko: '구독 아님', it: 'Nessun abbonamento'), style: sys(13, FontWeight.w400, color: c.muted)),
                ]),
              ),
              const SizedBox(width: 12),
              Flexible(
                flex: 2,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: ProPriceText(fallback: r'$6.99', style: display(36, FontWeight.w700, color: c.ink, tabular: true)),
                ),
              ),
            ]),
            const SizedBox(height: 24),
            DsButton(
              label: pro
                  ? tr(zh: 'Pro 已解锁', en: 'Pro is unlocked', zht: 'Pro 已解鎖', ja: 'Pro 解除済み', es: 'Pro desbloqueado', pt: 'Pro desbloqueado', de: 'Pro freigeschaltet', fr: 'Pro débloqué', ko: 'Pro 잠금 해제됨', it: 'Pro sbloccato')
                  : tr(zh: '解锁 Pro', en: 'Unlock Pro', zht: '解鎖 Pro', ja: 'Pro を解除', es: 'Desbloquear Pro', pt: 'Desbloquear Pro', de: 'Pro freischalten', fr: 'Débloquer Pro', ko: 'Pro 잠금 해제', it: 'Sblocca Pro'),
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
                  label: tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', es: 'Restaurar compras', pt: 'Restaurar compras', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', ko: '구매 복원', it: 'Ripristina acquisti'),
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
              DsLink(label: privacyTitle(), color: c.muted, onPressed: () => openTextPage(context, privacyTitle(), Branding.privacyPolicy)),
              DsLink(label: termsTitle(), color: c.muted, onPressed: () => openTextPage(context, termsTitle(), termsText())),
            ]),
          ],
        );
          },
        ),
      ),
    );
  }
}

String privacyTitle() => tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', es: 'Política de privacidad', pt: 'Política de privacidade', de: 'Datenschutz', fr: 'Confidentialité', ko: '개인정보 처리방침', it: 'Privacy');
String termsTitle() => tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', es: 'Condiciones de uso', pt: 'Termos de uso', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', ko: '이용 약관', it: 'Condizioni d’uso');

bool get _isApplePlatform =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.macOS;

String termsText() => _isApplePlatform
    ? tr(
        zh: '本 App 的使用受 Apple 标准最终用户许可协议（EULA）约束：\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro 为一次性购买，不是订阅；在同一 Apple 账号下可随时「恢复购买」。',
        en: 'Use of this app is governed by Apple’s Standard End User License Agreement (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro is a one-time purchase, not a subscription. Use Restore purchases on the same Apple account at any time.',
        zht: '本 App 的使用受 Apple 標準終端使用者授權合約（EULA）約束：\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro 為一次性購買，不是訂閱；在同一 Apple 帳號下可隨時「恢復購買」。',
        ja: '本アプリの利用には Apple 標準使用許諾契約（EULA）が適用されます：\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro は買い切りで、サブスクリプションではありません。同じ Apple アカウントでいつでも「購入を復元」できます。',
        es: 'El uso de esta app se rige por el Contrato de licencia estándar de Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro es un pago único, no una suscripción. Usa Restaurar compras con la misma cuenta de Apple cuando quieras.',
        pt: 'O uso deste app é regido pelo Contrato de Licença padrão da Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nO Pro é uma compra única, não uma assinatura. Use Restaurar compras na mesma conta Apple a qualquer momento.',
        de: 'Für die Nutzung dieser App gilt die Standard-Endbenutzer-Lizenzvereinbarung von Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro ist ein Einmalkauf, kein Abo. Mit „Käufe wiederherstellen“ jederzeit auf derselben Apple-ID abrufbar.',
        fr: 'L’utilisation de cette app est régie par le contrat de licence standard d’Apple (EULA) :\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro est un achat unique, pas un abonnement. Utilisez Restaurer les achats sur le même compte Apple à tout moment.',
        ko: '이 앱의 사용에는 Apple 표준 최종 사용자 사용권 계약(EULA)이 적용됩니다:\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro는 구독이 아닌 한 번 구매입니다. 같은 Apple 계정에서 언제든 "구매 복원"을 사용할 수 있습니다.',
        it: 'L’uso di questa app è regolato dal Contratto di licenza standard di Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro è un acquisto unico, non un abbonamento. Usa Ripristina acquisti con lo stesso account Apple in qualsiasi momento.',
      )
    : tr(
        zh: '本 App 及其应用内购买受 Google Play 服务条款约束：\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro 为一次性买断，不是订阅；换机或重装后，在同一 Google Play 账号下可随时「恢复购买」。',
        en: 'Use of this app and its in-app purchase is governed by the Google Play Terms of Service:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro is a one-time purchase, not a subscription. Use Restore purchases on the same Google Play account at any time.',
        zht: '本 App 及其應用程式內購買受 Google Play 服務條款約束：\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro 為一次性買斷，不是訂閱；換機或重裝後，在同一個 Google Play 帳號下可隨時「恢復購買」。',
        ja: '本アプリおよびアプリ内購入には Google Play 利用規約が適用されます：\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro は買い切りで、サブスクリプションではありません。同じ Google Play アカウントでいつでも「購入を復元」できます。',
        es: 'El uso de esta app y su compra integrada se rige por las Condiciones del Servicio de Google Play:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro es un pago único, no una suscripción. Usa Restaurar compras con la misma cuenta de Google Play cuando quieras.',
        pt: 'O uso deste app e sua compra no app são regidos pelos Termos de Serviço do Google Play:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nO Pro é uma compra única, não uma assinatura. Use Restaurar compras na mesma conta do Google Play a qualquer momento.',
        de: 'Für die Nutzung dieser App und den In-App-Kauf gelten die Google Play-Nutzungsbedingungen:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro ist ein Einmalkauf, kein Abo. Mit „Käufe wiederherstellen“ jederzeit auf demselben Google-Play-Konto abrufbar.',
        fr: 'L’utilisation de cette app et son achat intégré sont régis par les Conditions d’utilisation de Google Play :\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro est un achat unique, pas un abonnement. Utilisez Restaurer les achats sur le même compte Google Play à tout moment.',
        ko: '이 앱 및 인앱 구매에는 Google Play 서비스 약관이 적용됩니다:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro는 구독이 아닌 한 번 구매입니다. 같은 Google Play 계정에서 언제든 "구매 복원"을 사용할 수 있습니다.',
        it: 'L’uso di questa app e l’acquisto in-app sono regolati dai Termini di servizio di Google Play:\nhttps://play.google.com/intl/en_us/about/play-terms/\n\nPro è un acquisto unico, non un abbonamento. Usa Ripristina acquisti con lo stesso account Google Play in qualsiasi momento.',
      );

void openTextPage(BuildContext context, String title, String body) {
  Navigator.of(context).push(MaterialPageRoute(builder: (ctx) {
    final c = DsColors.of(ctx);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: title),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: SelectableText(body.trim(), style: DsText.body(c).copyWith(height: 1.55)),
        ),
      ),
    );
  }));
}


class _BeforeAfterIllustration extends StatelessWidget {
  const _BeforeAfterIllustration();

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(DsRadius.card),
      child: AspectRatio(
        aspectRatio: 2.0,
        child: Stack(fit: StackFit.expand, children: [
          const CustomPaint(painter: _BeforeAfterPainter()),
          Positioned(
            right: 8,
            top: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: c.paper.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(DsRadius.control)),
              child: Text(
                tr(zh: '示意图', en: 'Illustration', zht: '示意圖', ja: 'イメージ', es: 'Ilustración', pt: 'Ilustração', de: 'Illustration', fr: 'Illustration', ko: '예시 이미지', it: 'Illustrazione'),
                style: sys(10, FontWeight.w500, color: c.muted),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Left half: a coarse mosaic (the low-resolution original). Right half: the
/// same scene smooth. A thin white divider sits between them.
class _BeforeAfterPainter extends CustomPainter {
  const _BeforeAfterPainter();

  static Color _scene(double x, double y) {
    // Warm sky over a darker hill line, like an old print.
    final hill = 0.62 + 0.10 * math.sin(x * 5.0) * math.cos(x * 2.3);
    if (y > hill) {
      return Color.lerp(const Color(0xFF5B4A3E), const Color(0xFF2F2722), (y - hill) / (1 - hill))!;
    }
    final sun = math.exp(-((x - 0.68) * (x - 0.68) + (y - 0.35) * (y - 0.35)) / 0.01);
    final sky = Color.lerp(const Color(0xFFE9C9A1), const Color(0xFF9DB3C2), y / hill)!;
    return Color.lerp(sky, const Color(0xFFFFF1D6), sun.clamp(0.0, 1.0))!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final half = size.width / 2;
    const cell = 12.0;
    final p = Paint();
    for (var x = 0.0; x < half; x += cell) {
      for (var y = 0.0; y < size.height; y += cell) {
        p.color = _scene((x + cell / 2) / size.width, (y + cell / 2) / size.height);
        canvas.drawRect(Rect.fromLTWH(x, y, math.min(cell, half - x), cell), p);
      }
    }
    const step = 2.0;
    for (var x = half; x < size.width; x += step) {
      for (var y = 0.0; y < size.height; y += step) {
        p.color = _scene(x / size.width, y / size.height);
        canvas.drawRect(Rect.fromLTWH(x, y, step, step), p);
      }
    }
    canvas.drawRect(Rect.fromLTWH(half - 0.75, 0, 1.5, size.height), Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

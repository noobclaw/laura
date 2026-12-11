import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import '../geo_format.dart';
import '../models.dart';
import 'stamp_band.dart';

/// Full-screen paywall with the store's own localized price ($6.99 only until
/// the store answers). The Pro flag is flipped by PurchaseService's
/// onUnlocked (main.dart), so a restore arrives the same way.
Future<void> showPaywall(BuildContext context, FieldStampStore store, {String? reason}) {
  PurchaseService.instance.ensurePrice();
  return Navigator.of(context).push(MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => ProUnlockCloser(child: PaywallScreen(store: store, reason: reason)),
  ));
}

class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key, this.store, this.reason});

  final FieldStampStore? store;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget benefit(String t, String s) => Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 2), child: Icon(Icons.check, size: 22, color: c.ink)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: sys(17, FontWeight.w600, height: 24, color: c.ink)),
                const SizedBox(height: 4),
                Text(s, style: sys(14, FontWeight.w400, height: 20, color: c.muted)),
              ]),
            ),
          ]),
        );
    final ps = PurchaseService.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([?store, ps.buying, ps.restoring]),
      builder: (context, _) {
        final isBuying = ps.buying.value;
        final isRestoring = ps.restoring.value;
        final isPro = store?.pro ?? false;
        return Scaffold(
          backgroundColor: c.bg,
          appBar: const DsTopBar(close: true),
          body: SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              children: [
                Center(
                  child: SizedBox(
                    width: 300,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(DsRadius.control),
                      child: StampBand(
                        data: StampData(
                          project: tr(zh: '河桥 · B 号桥台', en: 'River bridge · Abutment B', zht: '河橋 · B 號橋台', ja: '河川橋 · B 橋台', ko: '강 다리 · B 교대', de: 'Flussbrücke · Widerlager B', fr: 'Pont de la rivière · Culée B', es: 'Puente del río · Estribo B', pt: 'Ponte do rio · Encontro B', it: 'Ponte sul fiume · Spalla B'),
                          accuracy: '±4 m',
                          latitude: formatCoord(37.8064, isLat: true, fmt: CoordFormat.decimal),
                          longitude: formatCoord(-122.4747, isLat: false, fmt: CoordFormat.decimal),
                          altitude: formatAltitudeFine(12.8, AltUnit.meters),
                          heading: 214,
                          time: '2026-12-08 10:32:18 -08:00',
                          tag: null,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 36),
                Text('SiteStamp Pro', style: display(36, FontWeight.w700, color: c.ink)),
                const SizedBox(height: 8),
                Text(reason ?? tr(zh: '从现场到报告，一份完整的记录。', en: 'A complete record, from field to report.', zht: '從現場到報告，一份完整的紀錄。', ja: '現場からレポートまで、ひとつながりの記録。', ko: '현장에서 보고서까지, 완전한 기록.', de: 'Eine lückenlose Dokumentation, von der Baustelle bis zum Bericht.', fr: 'Un relevé complet, du terrain au rapport.', es: 'Un registro completo, de la obra al informe.', pt: 'Um registro completo, da obra ao relatório.', it: 'Una documentazione completa, dal cantiere al report.'),
                    style: sys(17, FontWeight.w400, height: 24, color: c.muted)),
                const SizedBox(height: 28),
                benefit(tr(zh: '导出巡检记录', en: 'Export the inspection record', zht: '匯出巡檢紀錄', ja: '点検記録を書き出す', ko: '점검 기록 내보내기', de: 'Prüfprotokoll exportieren', fr: 'Exporter le relevé d’inspection', es: 'Exporta el registro de inspección', pt: 'Exporte o registro de inspeção', it: 'Esporta i dati di ispezione'),
                    tr(zh: '每个项目都能导出 PDF 报告和 CSV 台账。', en: 'PDF reports and CSV ledgers for each project.', zht: '每個專案都能匯出 PDF 報告和 CSV 台帳。', ja: 'プロジェクトごとに PDF レポートと CSV 台帳。', ko: '프로젝트별 PDF 보고서와 CSV 대장.', de: 'PDF-Berichte und CSV-Listen für jedes Projekt.', fr: 'Rapports PDF et registres CSV pour chaque projet.', es: 'Informes PDF y registros CSV de cada proyecto.', pt: 'Relatórios PDF e registros CSV de cada projeto.', it: 'Report PDF e registri CSV per ogni progetto.')),
                benefit(tr(zh: '每个现场分开归档', en: 'Keep every site separate', zht: '每個現場分開歸檔', ja: '現場ごとに分けて管理', ko: '현장별로 따로 관리', de: 'Jede Baustelle getrennt', fr: 'Chaque chantier à part', es: 'Cada obra por separado', pt: 'Cada obra separada', it: 'Ogni cantiere separato'),
                    tr(zh: '项目不限数量，免费版只有一个。', en: 'Unlimited projects instead of the free one.', zht: '專案不限數量，免費版只有一個。', ja: '無料版は 1 つ、Pro はプロジェクト数無制限。', ko: '무료 버전은 1개, Pro는 프로젝트 무제한.', de: 'Unbegrenzt viele Projekte statt nur einem.', fr: 'Projets illimités au lieu d’un seul.', es: 'Proyectos ilimitados en lugar de uno.', pt: 'Projetos ilimitados em vez de um só.', it: 'Progetti illimitati invece di uno solo.')),
                benefit(tr(zh: '更干净的照片', en: 'A cleaner photograph', zht: '更乾淨的照片', ja: 'すっきりした写真', ko: '더 깔끔한 사진', de: 'Ein saubereres Foto', fr: 'Une photo plus nette', es: 'Una foto más limpia', pt: 'Uma foto mais limpa', it: 'Una foto più pulita'),
                    tr(zh: '去掉 SiteStamp 角标；可用度分秒坐标。证据水印本身一直保留。', en: 'Remove the SiteStamp corner tag and use DMS coordinates. The evidence stamp itself always stays.', zht: '去掉 SiteStamp 角標；可用度分秒座標。證據浮水印本身一直保留。', ja: 'SiteStamp の隅のロゴを消し、度分秒の座標も使えます。記録スタンプ自体は常に残ります。', ko: 'SiteStamp 모서리 표시를 없애고 도분초 좌표를 쓸 수 있습니다. 기록 스탬프는 항상 남습니다.', de: 'SiteStamp-Eckmarke entfernen und Grad/Minuten/Sekunden nutzen. Der Datenstempel selbst bleibt immer.', fr: 'Retirez la mention SiteStamp et utilisez les coordonnées DMS. Le tampon de données reste toujours.', es: 'Quita la marca SiteStamp y usa coordenadas GMS. El sello de datos siempre se mantiene.', pt: 'Remova a marca SiteStamp e use coordenadas GMS. O carimbo de dados sempre fica.', it: 'Rimuovi il marchio SiteStamp e usa le coordinate GMS. Il timbro dei dati resta sempre.')),
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Expanded(
                    flex: 3,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr(zh: '一次买断', en: 'One-time purchase', zht: '一次買斷', ja: '買い切り', ko: '한 번 구매', de: 'Einmalkauf', fr: 'Achat unique', es: 'Compra única', pt: 'Compra única', it: 'Acquisto unico'), style: sys(17, FontWeight.w400, color: c.ink)),
                      const SizedBox(height: 2),
                      Text(tr(zh: '不是订阅', en: 'No subscription', zht: '不是訂閱', ja: 'サブスクではありません', ko: '구독 아님', de: 'Kein Abo', fr: 'Sans abonnement', es: 'Sin suscripción', pt: 'Sem assinatura', it: 'Nessun abbonamento'), style: sys(14, FontWeight.w400, color: c.muted)),
                    ]),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    flex: 2,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: ProPriceText(
                        fallback: r'$6.99',
                        style: display(40, FontWeight.w700, color: c.ink, tabular: true),
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 24),
                DsButton(
                  loading: isBuying,
                  label: isPro
                      ? tr(zh: 'Pro 已解锁', en: 'Pro is unlocked', zht: 'Pro 已解鎖', ja: 'Pro は解除済みです', ko: 'Pro가 잠금 해제되었습니다', de: 'Pro ist freigeschaltet', fr: 'Pro est débloqué', es: 'Pro está desbloqueado', pt: 'O Pro está desbloqueado', it: 'Pro è sbloccato')
                      : tr(zh: '解锁 Pro', en: 'Unlock Pro', zht: '解鎖 Pro', ja: 'Pro を解除', ko: 'Pro 잠금 해제', de: 'Pro freischalten', fr: 'Débloquer Pro', es: 'Desbloquear Pro', pt: 'Desbloquear Pro', it: 'Sblocca Pro'),
                  onPressed: isPro || isBuying || isRestoring ? null : ps.buyPro,
                ),
                const SizedBox(height: 10),
                Center(
                  child: DsLink(
                    label: tr(zh: '恢复购买', en: 'Restore purchases', zht: '回復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'),
                    color: c.muted,
                    onPressed: isBuying || isRestoring ? null : ps.restore,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(alignment: WrapAlignment.center, spacing: 16, children: [
                  DsLink(
                      label: tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'),
                      color: c.muted,
                      onPressed: () => openPrivacyPage(context)),
                  DsLink(
                      label: tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용 약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Condiciones de uso', pt: 'Termos de uso', it: 'Termini d’uso'),
                      color: c.muted,
                      onPressed: () => openTextPage(context, tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용 약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Condiciones de uso', pt: 'Termos de uso', it: 'Termini d’uso'), termsText())),
                ]),
              ],
            ),
          ),
        );
      },
    );
  }
}

String termsText() {
  if (defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS) {
    return _appleTermsText();
  }
  const url = 'https://play.google.com/intl/en_us/about/play-terms/';
  return tr(
    zh: 'Google Play 服务条款\n$url\n\nPro 为一次性购买。可使用同一 Google Play 账号恢复购买。',
    en: 'Google Play Terms of Service\n$url\n\nPro is a one-time purchase. Use Restore purchases with the same Google Play account.',
    zht: 'Google Play 服務條款\n$url\n\nPro 為一次性購買。可使用同一 Google Play 帳號回復購買。',
    ja: 'Google Play 利用規約\n$url\n\nPro は買い切りです。同じ Google Play アカウントで「購入を復元」を選択できます。',
    ko: 'Google Play 서비스 약관\n$url\n\nPro는 한 번 구매하는 상품입니다. 같은 Google Play 계정으로 구매를 복원할 수 있습니다.',
    de: 'Google Play-Nutzungsbedingungen\n$url\n\nPro ist ein Einmalkauf. Verwende „Käufe wiederherstellen“ mit demselben Google Play-Konto.',
    fr: 'Conditions d’utilisation de Google Play\n$url\n\nPro est un achat unique. Utilisez « Restaurer les achats » avec le même compte Google Play.',
    es: 'Términos del Servicio de Google Play\n$url\n\nPro es una compra única. Usa «Restaurar compras» con la misma cuenta de Google Play.',
    pt: 'Termos de Serviço do Google Play\n$url\n\nO Pro é uma compra única. Use “Restaurar compras” com a mesma conta do Google Play.',
    it: 'Termini di servizio di Google Play\n$url\n\nPro è un acquisto unico. Usa “Ripristina acquisti” con lo stesso account Google Play.',
  );
}

String _appleTermsText() => tr(
      zh: '本 App 的使用受 Apple 标准最终用户许可协议（EULA）约束：\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro 为一次性购买，不是订阅；在同一 Apple 账号下可随时「恢复购买」。',
      en: 'Use of this app is governed by Apple’s Standard End User License Agreement (EULA):\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro is a one-time purchase, not a subscription. Use Restore purchases on the same Apple account at any time.', zht: '本 App 的使用受 Apple 標準終端使用者授權合約（EULA）約束：\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro 為一次性購買，不是訂閱；在同一個 Apple 帳號下可隨時「回復購買」。', ja: '本 App の利用には Apple の標準使用許諾契約（EULA）が適用されます:\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro は買い切りで、サブスクではありません。同じ Apple アカウントならいつでも「購入を復元」できます。', ko: '이 앱의 사용에는 Apple 표준 최종 사용자 사용권 계약(EULA)이 적용됩니다:\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro는 구독이 아닌 한 번 구매입니다. 같은 Apple 계정에서 언제든 ‘구매 복원’을 사용할 수 있습니다.', de: 'Für die Nutzung dieser App gilt Apples Standard-Endbenutzer-Lizenzvertrag (EULA):\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro ist ein Einmalkauf, kein Abo. „Käufe wiederherstellen“ funktioniert jederzeit mit derselben Apple-ID.', fr: 'L’utilisation de cette app est régie par le contrat de licence standard d’Apple (EULA) :\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro est un achat unique, pas un abonnement. « Restaurer les achats » fonctionne à tout moment avec le même compte Apple.', es: 'El uso de esta app se rige por el contrato de licencia estándar de Apple (EULA):\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro es una compra única, no una suscripción. Usa «Restaurar compras» con la misma cuenta de Apple cuando quieras.', pt: 'O uso deste app segue o Contrato de Licença padrão da Apple (EULA):\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'O Pro é uma compra única, não uma assinatura. Use “Restaurar compras” na mesma conta Apple quando quiser.', it: 'L’uso di questa app è regolato dal contratto di licenza standard di Apple (EULA):\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro è un acquisto unico, non un abbonamento. Usa “Ripristina acquisti” con lo stesso account Apple quando vuoi.',
    );

void openPrivacyPage(BuildContext context) {
  final locale = switch (AppLanguage.effectiveCode) {
    'zh' => 'zh-Hans',
    'zht' => 'zh-Hant',
    'pt' => 'pt-BR',
    final language => language,
  };
  final website = Uri.https('256btc.com', '/privacy/fieldstamp/', {'lang': locale});
  openTextPage(
    context,
    tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'),
    Branding.privacyPolicy,
    website: website,
  );
}

void openTextPage(BuildContext context, String title, String body, {Uri? website}) {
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
              if (website != null)
                TextButton(
                  key: const ValueKey('privacy-online'),
                  onPressed: () async {
                    final opened = await launchUrl(website, mode: LaunchMode.inAppBrowserView);
                    if (!opened && ctx.mounted) {
                      showDialog<void>(
                        context: ctx,
                        builder: (_) => AlertDialog(content: SelectableText(website.toString())),
                      );
                    }
                  },
                  child: Text(tr(zh: '查看官网隐私政策', en: 'Read the policy online', zht: '查看官網隱私政策', ja: '公式サイトで読む', ko: '공식 웹사이트에서 보기', de: 'Datenschutz online lesen', fr: 'Lire la politique en ligne', es: 'Leer la política en línea', pt: 'Leia a política on-line', it: 'Leggi l’informativa online')),
                ),
            ],
          ),
        ),
      ),
    );
  }));
}

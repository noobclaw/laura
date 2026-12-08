import 'package:flutter/material.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'stamp_band.dart';

/// Full-screen paywall with the store's own localized price ($6.99 only until
/// the store answers). The Pro flag is flipped by PurchaseService's
/// onUnlocked (main.dart), so a restore arrives the same way.
Future<void> showPaywall(BuildContext context, FieldStampStore store, {String? reason}) {
  PurchaseService.instance.ensurePrice();
  return Navigator.of(context).push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => PaywallScreen(reason: reason),
  ));
}

class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key, this.reason});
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
                  child: const StampBand(
                    data: StampData(
                      project: 'River bridge · Abutment B',
                      accuracy: '±4 m',
                      latitude: '37.806400',
                      longitude: '-122.474700',
                      altitude: '12.8 m',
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
            Text(reason ?? tr(zh: '从现场到报告，一份完整的记录。', en: 'A complete record, from field to report.'),
                style: sys(17, FontWeight.w400, height: 24, color: c.muted)),
            const SizedBox(height: 28),
            benefit(tr(zh: '导出巡检记录', en: 'Export the inspection record'),
                tr(zh: '每个项目都能导出 PDF 报告和 CSV 台账。', en: 'PDF reports and CSV ledgers for each project.')),
            benefit(tr(zh: '每个现场分开归档', en: 'Keep every site separate'),
                tr(zh: '项目不限数量，免费版只有一个。', en: 'Unlimited projects instead of the free one.')),
            benefit(tr(zh: '更干净的照片', en: 'A cleaner photograph'),
                tr(zh: '去掉 SiteStamp 角标；可用度分秒坐标。证据水印本身一直保留。', en: 'Remove the SiteStamp corner tag and use DMS coordinates. The evidence stamp itself always stays.')),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(zh: '一次买断', en: 'One-time purchase'), style: sys(17, FontWeight.w400, color: c.ink)),
                  const SizedBox(height: 2),
                  Text(tr(zh: '不是订阅', en: 'No subscription'), style: sys(14, FontWeight.w400, color: c.muted)),
                ]),
              ),
              ProPriceText(fallback: r'$6.99', style: display(40, FontWeight.w700, color: c.ink, tabular: true)),
            ]),
            const SizedBox(height: 24),
            DsButton(
              label: tr(zh: '解锁 Pro', en: 'Unlock Pro'),
              onPressed: () {
                Navigator.of(context).pop();
                PurchaseService.instance.buyPro();
              },
            ),
            const SizedBox(height: 10),
            Center(
              child: DsLink(
                label: tr(zh: '恢复购买', en: 'Restore purchases'),
                color: c.muted,
                onPressed: () {
                  Navigator.of(context).pop();
                  PurchaseService.instance.restore();
                },
              ),
            ),
            const SizedBox(height: 6),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              DsLink(
                  label: tr(zh: '隐私政策', en: 'Privacy policy'),
                  color: c.muted,
                  onPressed: () => openTextPage(context, tr(zh: '隐私政策', en: 'Privacy policy'), Branding.privacyPolicy)),
              const SizedBox(width: 16),
              DsLink(
                  label: tr(zh: '使用条款', en: 'Terms of use'),
                  color: c.muted,
                  onPressed: () => openTextPage(context, tr(zh: '使用条款', en: 'Terms of use'), termsText())),
            ]),
          ],
        ),
      ),
    );
  }
}

String termsText() => tr(
      zh: '本 App 的使用受 Apple 标准最终用户许可协议（EULA）约束：\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro 为一次性购买，不是订阅；在同一 Apple 账号下可随时「恢复购买」。',
      en: 'Use of this app is governed by Apple’s Standard End User License Agreement (EULA):\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro is a one-time purchase, not a subscription. Use Restore purchases on the same Apple account at any time.',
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

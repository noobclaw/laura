import 'package:flutter/material.dart';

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
    builder: (_) => PaywallScreen(store: store, reason: reason),
  ));
}

class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key, required this.store, this.reason});
  final OrbitStore store;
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
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            if (store.nextPass != null) Center(child: SkyDome(pass: store.nextPass!, size: 180)),
            const SizedBox(height: 26),
            Text('Orbit Pro', style: display(32, FontWeight.w600, color: c.ink)),
            const SizedBox(height: 8),
            Text(reason ?? tr(zh: '这次观测，多看几颗。', en: 'More targets for your observing session.'), style: sys(16, FontWeight.w400, height: 23, color: c.muted)),
            const SizedBox(height: 26),
            benefit(tr(zh: '完整目录', en: 'Choose the full catalogue'), tr(zh: '不止免费的八个精选目标。', en: 'Go beyond the eight free featured targets.')),
            benefit(tr(zh: '看得更远', en: 'Look further ahead'), tr(zh: '预报最长 10 天，免费版 2 天。', en: 'Forecasts up to 10 days instead of 2.')),
            benefit(tr(zh: '带上最新轨道', en: 'Bring current orbital data'), tr(zh: '导入的 TLE 全部进入预报，离线保存。', en: 'Every imported TLE set enters the forecast, kept offline.')),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(zh: '一次买断', en: 'One-time purchase'), style: sys(16, FontWeight.w400, color: c.ink)),
                  const SizedBox(height: 2),
                  Text(tr(zh: '不是订阅', en: 'No subscription'), style: sys(13, FontWeight.w400, color: c.muted)),
                ]),
              ),
              ProPriceText(fallback: r'$3.99', style: display(38, FontWeight.w600, color: c.ink, tabular: true)),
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

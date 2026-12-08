import 'package:flutter/material.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'ridge.dart';

/// Full-screen paywall. Price comes from the store ($3.99 only until it
/// answers); the Pro flag is flipped by PurchaseService.onUnlocked in main.
Future<void> showPaywall(BuildContext context, AutoSnoreStore store, {String? reason}) {
  PurchaseService.instance.ensurePrice();
  return Navigator.of(context).push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => PaywallScreen(store: store, reason: reason),
  ));
}

class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key, required this.store, this.reason});
  final AutoSnoreStore store;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget benefit(String t, String s) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 1), child: Icon(Icons.check, size: 21, color: c.ink)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: display(16, FontWeight.w500, height: 22, color: c.ink)),
                const SizedBox(height: 6),
                Text(s, style: sys(13, FontWeight.w400, height: 19, color: c.muted)),
              ]),
            ),
          ]),
        );
    final last = store.sessions.isEmpty ? null : store.sessions.first;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(trailing: IconButton(
        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
        onPressed: () => Navigator.of(context).maybePop(),
        icon: Icon(Icons.close, color: c.ink),
      )),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            if (last != null) ...[
              const SizedBox(height: 28),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: NightRidge(session: last, height: 84, labelSize: 10),
              ),
              const SizedBox(height: 40),
            ] else
              const SizedBox(height: 24),
            Text(tr(zh: '鼾声记录 Pro', en: 'AutoSnore Pro'), style: display(30, FontWeight.w600, color: c.ink)),
            const SizedBox(height: 10),
            Text(reason ?? tr(zh: '把每一晚看得更长远。', en: 'A longer view of your nights.'),
                style: sys(16, FontWeight.w400, height: 23, color: c.muted)),
            const SizedBox(height: 30),
            benefit(tr(zh: '保留不止三晚', en: 'Keep more than three nights'),
                tr(zh: '在本机保存全部历史。', en: 'Unlimited history on your device.')),
            benefit(tr(zh: '看清每晚的变化', en: 'See changes across nights'),
                tr(zh: '按周对比与鼾声指数趋势。', en: 'Weekly comparisons and snore-index trends.')),
            benefit(tr(zh: '导出你的记录', en: 'Export your records'),
                tr(zh: 'CSV 摘要与事件数据,不含任何音频。', en: 'CSV summaries and event data. No audio files.')),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(zh: '一次买断', en: 'One-time purchase'), style: display(16, FontWeight.w400, color: c.ink)),
                  const SizedBox(height: 4),
                  Text(tr(zh: '不是订阅', en: 'No subscription'), style: sys(13, FontWeight.w400, color: c.muted)),
                ]),
              ),
              ProPriceText(fallback: r'$3.99', style: display(40, FontWeight.w700, color: c.ink, tabular: true)),
            ]),
            const SizedBox(height: 26),
            DsButton(
              label: store.pro ? tr(zh: 'Pro 已解锁', en: 'Pro is unlocked') : tr(zh: '解锁 Pro', en: 'Unlock Pro'),
              onPressed: store.pro
                  ? null
                  : () {
                      Navigator.of(context).pop();
                      PurchaseService.instance.buyPro();
                    },
            ),
            const SizedBox(height: 14),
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
            const SizedBox(height: 10),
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
          'Pro 为一次性购买，不是订阅；在同一 Apple 账号下可随时「恢复购买」。\n\n'
          '鼾声评分与 dBFS 为设备相对数值，不是经过校准的声压级，也不是医疗诊断。',
      en: 'Use of this app is governed by Apple’s Standard End User License Agreement (EULA):\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro is a one-time purchase, not a subscription. Use Restore purchases on the same Apple account at any time.\n\n'
          'Snore scores and dBFS values are device-relative, not calibrated sound pressure, and not a medical diagnosis.',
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

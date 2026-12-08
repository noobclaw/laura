import 'package:flutter/material.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../models.dart';
import '../store.dart';
import 'calendar_block.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';

/// Full-screen paywall: what Pro adds, the store's own localized price
/// (`$1.99` only while the store has not answered), Unlock, Restore. The Pro
/// flag itself is flipped by PurchaseService's onUnlocked (main.dart), so a
/// purchase restored on another device arrives the same way.
Future<void> showPaywall(BuildContext context, EventStore store, {String? reason}) {
  PurchaseService.instance.ensurePrice();
  return Navigator.of(context).push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => PaywallScreen(store: store, reason: reason),
  ));
}

class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key, required this.store, this.reason});
  final EventStore store;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final today = dateOnly(DateTime.now());
    final featured = sortedEvents(store.events, today).firstOrNull ??
        CountdownEvent(
          id: 'sample',
          title: tr(zh: '下一个重要日子', en: 'Your next big day'),
          date: today.add(const Duration(days: 23)),
          pinned: true,
        );
    Widget benefit(String t, String s) => Padding(
          padding: const EdgeInsets.only(bottom: 22),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(Icons.check, size: 22, color: c.ink),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: sys(17, FontWeight.w600, height: 24, color: c.ink)),
                const SizedBox(height: 6),
                Text(s, style: sys(15, FontWeight.w400, height: 21, color: c.muted)),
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
            Center(
              child: SizedBox(
                width: 244,
                child: FittedBox(
                  child: SizedBox(
                    width: 392,
                    child: IgnorePointer(child: CalendarBlock(event: featured, today: today)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(tr(zh: '倒数日 Pro', en: 'Daybird Pro'), style: display(48, FontWeight.w400, height: 54, color: c.ink)),
            const SizedBox(height: 8),
            Text(reason ?? tr(zh: '给每一个重要日子都留个位置。', en: 'Make room for the dates that matter.'),
                style: sys(18, FontWeight.w400, height: 25, color: c.muted)),
            const SizedBox(height: 30),
            benefit(tr(zh: '记下每一个重要日子', en: 'Keep every important date'),
                tr(zh: '日子不限数量，免费版可存 ${EventStore.freeLimit} 个。',
                    en: 'Unlimited days. The free plan keeps ${_spell(EventStore.freeLimit)}.')),
            benefit(tr(zh: '八种墨色随便选', en: 'Choose all eight ink colors'),
                tr(zh: '每个日子配它自己的颜色。', en: 'Match each day to its own color.')),
            benefit(tr(zh: '桌面依旧同步', en: 'Keep your home screen in sync'),
                tr(zh: '置顶、每年重复和小组件，一样都不少。', en: 'Pinning, yearly repeats and widgets stay yours.')),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(zh: '一次买断', en: 'One-time purchase'), style: sys(18, FontWeight.w400, color: c.ink)),
                  const SizedBox(height: 2),
                  Text(tr(zh: '不是订阅', en: 'No subscription'), style: sys(15, FontWeight.w400, color: c.muted)),
                ]),
              ),
              ProPriceText(fallback: r'$1.99', style: display(46, FontWeight.w400, color: c.ink)),
            ]),
            const SizedBox(height: 26),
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
            const SizedBox(height: 8),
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

String _spell(int n) => const {3: 'three', 4: 'four', 5: 'five', 6: 'six'}[n] ?? '$n';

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

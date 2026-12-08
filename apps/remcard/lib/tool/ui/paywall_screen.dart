import 'package:flutter/material.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../store.dart';
import 'rc_tokens.dart';
import 'rc_widgets.dart';

/// Full-screen paywall: what Pro adds, the store's real price (localized by
/// StoreKit; `$4.99` only if the store is unreachable), Unlock, Restore.
Future<void> showPaywall(BuildContext context) {
  PurchaseService.instance.ensurePrice();
  return Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const ProUnlockCloser(child: PaywallScreen())));
}

class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    Widget benefit(String t, String s) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.check, size: 20, color: c.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: sys(16, FontWeight.w600, color: c.ink)),
                const SizedBox(height: 2),
                Text(s, style: RcText.small(c)),
              ]),
            ),
          ]),
        );
    return Scaffold(
      backgroundColor: c.bg,
      appBar: const RcTopBar(close: true),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            // Unnumbered illustration: no invented counts on the paywall.
            Center(
              child: ExcludeSemantics(
                child: SizedBox(
                  width: 190,
                  height: 150,
                  child: Stack(alignment: Alignment.center, children: [
                    for (final (i, a) in const [-.10, .06, 0.0].indexed)
                      Transform.translate(
                        offset: Offset(0, 8.0 * (2 - i)),
                        child: Transform.rotate(
                          angle: a,
                          child: Container(
                            width: 150,
                            height: 104,
                            decoration: BoxDecoration(
                              color: i == 2 ? c.paper : c.soft,
                              borderRadius: BorderRadius.circular(RcRadius.card),
                              border: Border.all(color: c.line),
                            ),
                            // The front card shows a card, not an invented
                            // due count: one word and its reading.
                            child: i == 2
                                ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                    Text('記得', style: nunito(30, FontWeight.w700, color: c.ink)),
                                    const SizedBox(height: 2),
                                    Text(tr(zh: '记住 · 不忘', en: 'remember · keep'), style: RcText.caption(c)),
                                  ])
                                : null,
                          ),
                        ),
                      ),
                    // Default target retention: a real setting, not a score.
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(color: c.bg, shape: BoxShape.circle),
                        child: Stack(alignment: Alignment.center, children: [
                          SizedBox(
                            width: 44,
                            height: 44,
                            child: CircularProgressIndicator(value: .9, strokeWidth: 4, color: c.accent, backgroundColor: c.line),
                          ),
                          Text('90%', style: sys(12, FontWeight.w700, color: c.ink)),
                        ]),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Center(child: Text(tr(zh: '目标记忆保持率 · FSRS', en: 'Target recall · FSRS'), style: RcText.caption(c))),
            const SizedBox(height: 10),
            Text('Remcard Pro', style: RcText.page(c)),
            const SizedBox(height: 6),
            Text(tr(zh: '每门语言、每个主题、每个想法，都有自己的牌组。', en: 'A deck for every language, topic and idea.'),
                style: RcText.body(c).copyWith(color: c.muted)),
            const SizedBox(height: 22),
            benefit(tr(zh: '牌组不限数量', en: 'Make room for every subject'),
                tr(zh: '免费版 ${RemcardStore.freeDeckLimit} 个牌组，Pro 不限。', en: 'Unlimited decks, instead of the free ${RemcardStore.freeDeckLimit}.')),
            benefit(tr(zh: '卡片一张都不限', en: 'Keep all your cards'),
                tr(zh: '两个版本卡片数量都不限。', en: 'Cards are unlimited, on every plan.')),
            benefit(tr(zh: '一直离线', en: 'Keep learning offline'),
                tr(zh: '无账号、无订阅、不上传。', en: 'No account, no subscription, no upload.')),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(zh: '一次买断', en: 'One-time purchase'), style: sys(15, FontWeight.w600, color: c.ink)),
                  Text(tr(zh: '不是订阅', en: 'No subscription'), style: RcText.small(c)),
                ]),
              ),
              ProPriceText(fallback: r'$4.99', style: nunito(34, FontWeight.w700, color: c.ink, tabular: true)),
            ]),
            const SizedBox(height: 18),
            RcButton(
              label: tr(zh: '解锁 Pro', en: 'Unlock Pro'),
              onPressed: () {
                PurchaseService.instance.buyPro();
              },
            ),
            const SizedBox(height: 6),
            Center(
              child: RcLink(
                label: tr(zh: '恢复购买', en: 'Restore purchases'),
                color: c.muted,
                onPressed: () {
                  PurchaseService.instance.restore();
                },
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              RcLink(label: tr(zh: '隐私政策', en: 'Privacy policy'), color: c.muted,
                  onPressed: () => openTextPage(context, tr(zh: '隐私政策', en: 'Privacy policy'), Branding.privacyPolicy)),
              RcLink(label: tr(zh: '使用条款', en: 'Terms of use'), color: c.muted,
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
    final c = RcColors.of(ctx);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: RcTopBar(title: title),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: SelectableText(body, style: RcText.body(c).copyWith(height: 1.55)),
        ),
      ),
    );
  }));
}

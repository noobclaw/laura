import 'package:flutter/material.dart';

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
    builder: (_) => PaywallScreen(reason: reason),
  ));
}

class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key, this.reason});
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final store = PicboxStore.current;
    final pro = store?.pro ?? false;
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
        child: ListView(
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
            Text(tr(zh: '图片万能箱 Pro', en: 'PicWorks Pro'), style: display(32, FontWeight.w700, color: c.ink)),
            const SizedBox(height: 10),
            Text(reason ?? tr(zh: '整批做完,不受张数限制。', en: 'Finish the batch, without the limit.'),
                style: sys(16, FontWeight.w400, height: 23, color: c.muted)),
            const SizedBox(height: 28),
            benefit(tr(zh: '整批处理', en: 'Process the whole batch'),
                tr(zh: '不再受免费版每次 $kFreeBatchLimit 张的限制。', en: 'Go beyond the free $kFreeBatchLimit-image batch.')),
            benefit(tr(zh: '用上每一种输出', en: 'Use every output option'),
                tr(zh: 'WebP 导出,并记住每个工具的设置。', en: 'WebP export, and each tool remembers your settings.')),
            benefit(tr(zh: '保存水印样式', en: 'Keep your watermark styles'),
                tr(zh: '保存并复用你的水印预设。', en: 'Save and reuse your presets.')),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(zh: '一次买断', en: 'One-time purchase'), style: sys(16, FontWeight.w400, color: c.ink)),
                  const SizedBox(height: 4),
                  Text(tr(zh: '不是订阅', en: 'No subscription'), style: sys(13, FontWeight.w400, color: c.muted)),
                ]),
              ),
              ProPriceText(fallback: kProFallbackPrice, style: display(38, FontWeight.w700, color: c.ink, tabular: true)),
            ]),
            const SizedBox(height: 24),
            DsButton(
              label: pro ? tr(zh: 'Pro 已解锁', en: 'Pro is unlocked') : tr(zh: '解锁 Pro', en: 'Unlock Pro'),
              onPressed: pro
                  ? null
                  : () {
                      Navigator.of(context).pop();
                      PurchaseService.instance.buyPro();
                    },
            ),
            const SizedBox(height: 12),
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
            Wrap(alignment: WrapAlignment.center, spacing: 16, children: [
              DsLink(label: tr(zh: '隐私政策', en: 'Privacy policy'), color: c.muted, onPressed: () => openTextPage(context, tr(zh: '隐私政策', en: 'Privacy policy'), Branding.privacyPolicy)),
              DsLink(label: tr(zh: '使用条款', en: 'Terms of use'), color: c.muted, onPressed: () => openTextPage(context, tr(zh: '使用条款', en: 'Terms of use'), termsText())),
            ]),
          ],
        ),
      ),
    );
  }
}

String termsText() => tr(
      zh: '本 App 的使用受 Apple 标准最终用户许可协议（EULA）约束：\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro 为一次性购买，不是订阅；在同一 Apple 账号下可随时「恢复购买」。',
      en: 'Use of this app is governed by Apple’s Standard End User License Agreement (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro is a one-time purchase, not a subscription. Use Restore purchases on the same Apple account at any time.',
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

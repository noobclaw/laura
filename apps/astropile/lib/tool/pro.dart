import 'package:flutter/material.dart';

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
  return Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => PaywallScreen(reason: reason)));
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
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: Column(children: [
                const FrameBars(values: [0.2, 0.6, 0.7, 0.62, 0.8, 0.55], dropped: {3}),
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(child: Text(tr(zh: '对齐 5 张 · 丢弃 1 张', en: '5 aligned · 1 dropped'), style: sys(10, FontWeight.w400, color: c.muted))),
                  Text(tr(zh: 'RMS 残差 · 像素', en: 'RMS residual · px'), style: sys(10, FontWeight.w400, color: c.muted)),
                ]),
              ]),
            ),
            const SizedBox(height: 34),
            Text('AstroPile Pro', style: display(44, FontWeight.w600, color: c.ink)),
            const SizedBox(height: 6),
            Text(reason ?? tr(zh: '从你已经拍下的照片里，取出更多信号。', en: 'More signal from the photos you already took.'),
                style: sys(16, FontWeight.w400, height: 23, color: c.muted)),
            const SizedBox(height: 26),
            benefit(tr(zh: '最多叠加 $kProFrameLimit 张', en: 'Stack up to $kProFrameLimit frames'),
                tr(zh: '免费版一次叠 $kFreeFrameLimit 张。', en: 'The free tier stacks $kFreeFrameLimit at a time.')),
            benefit(tr(zh: '剔除一闪而过的像素', en: 'Reject transient pixels'), tr(zh: '中值和 κ-σ 叠加，飞机、卫星的轨迹会被去掉。', en: 'Median and kappa-sigma stacking.')),
            benefit(tr(zh: '校准传感器', en: 'Calibrate the sensor'), tr(zh: '可选暗场和平场。星轨模式一直免费。', en: 'Optional dark and flat frames. Star trails remain free.')),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(zh: '一次买断', en: 'One-time purchase'), style: sys(16, FontWeight.w400, color: c.ink)),
                  const SizedBox(height: 2),
                  Text(tr(zh: '不是订阅', en: 'No subscription'), style: sys(13, FontWeight.w400, color: c.muted)),
                ]),
              ),
              ProPriceText(fallback: kProFallbackPrice, style: display(44, FontWeight.w600, color: c.ink, tabular: true)),
            ]),
            const SizedBox(height: 22),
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
              DsLink(label: tr(zh: '隐私政策', en: 'Privacy policy'), color: c.muted, onPressed: () => openTextPage(context, tr(zh: '隐私政策', en: 'Privacy policy'), Branding.privacyPolicy)),
              const SizedBox(width: 16),
              DsLink(label: tr(zh: '使用条款', en: 'Terms of use'), color: c.muted, onPressed: () => openTextPage(context, tr(zh: '使用条款', en: 'Terms of use'), termsText())),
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
